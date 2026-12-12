import ARCore
import ARKit
import CoreLocation
import Foundation
import RealityKit
import simd

/// Owns the AR session: ARKit tracking + ARCore Geospatial (VPS) localization,
/// one terrain anchor per nearby message, and per-frame placement of the text entities.
///
/// Rendering is gated on localization accuracy so messages never appear in the wrong place.
final class GeospatialController: NSObject, ObservableObject {
  enum Localization: Equatable {
    case idle
    case blocked(String)  // permission / unsupported / API errors
    case localizing  // waiting for VPS
    case localized  // accurate enough to show messages
  }

  /// Hysteresis: enter "localized" below `enter`, leave above `exit`. Placement needs `place`.
  struct Thresholds {
    var enterHorizontalM = 5.0, enterYawDeg = 5.0
    var exitHorizontalM = 10.0, exitYawDeg = 10.0
    var placeHorizontalM = 3.0, placeYawDeg = 3.0
  }

  struct Pose {
    let coordinate: CLLocationCoordinate2D
    let headingDeg: Double
    let horizontalAccuracyM: Double
    let yawAccuracyDeg: Double
  }

  // Published at most ~5 Hz to keep SwiftUI cheap.
  @Published private(set) var localization: Localization = .idle
  @Published private(set) var pose: Pose?
  @Published private(set) var vpsUnavailableHere = false
  @Published var groupFilter: UUID?

  var thresholds = Thresholds()
  var onTapMessage: ((UUID) -> Void)?

  var canPlace: Bool {
    guard localization == .localized, let pose else { return false }
    return pose.horizontalAccuracyM <= thresholds.placeHorizontalM
      && pose.yawAccuracyDeg <= thresholds.placeYawDeg
  }

  let arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)

  private var garSession: GARSession?
  private var locationManager: CLLocationManager?
  private var isRunning = false
  private let worldRoot = AnchorEntity(world: matrix_identity_float4x4)

  private var messages: [UUID: SkyMessage] = [:]
  private var anchorsByMessage: [UUID: GARAnchor] = [:]
  private var messageByAnchor: [UUID: UUID] = [:]
  private var pending: [UUID: GARFuture] = [:]
  private var entities: [UUID: Entity] = [:]
  private var lastPublish = Date.distantPast

  /// ARCore caps concurrent terrain anchors; keep the nearest ones.
  private let maxAnchors = 40

  override init() {
    super.init()
    arView.session.delegate = self
    arView.scene.addAnchor(worldRoot)
    worldRoot.isEnabled = false
    arView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap)))
  }

  // MARK: Lifecycle (run only while the Sky screen is visible: battery)

  func start() {
    guard !isRunning else { return }
    isRunning = true
    let config = ARWorldTrackingConfiguration()
    config.worldAlignment = .gravity
    config.planeDetection = .horizontal  // helps terrain anchors settle on the ground
    arView.session.run(config)
    if locationManager == nil {
      let lm = CLLocationManager()
      lm.delegate = self  // triggers locationManagerDidChangeAuthorization
      locationManager = lm
    }
    if localization == .idle { localization = .localizing }
  }

  func pause() {
    guard isRunning else { return }
    isRunning = false
    arView.session.pause()
  }

  // MARK: Messages

  /// Diff the visible message set into anchors/entities.
  func setMessages(_ list: [SkyMessage]) {
    let wanted = Dictionary(
      uniqueKeysWithValues: list.sorted { $0.distanceM < $1.distanceM }.prefix(maxAnchors).map {
        ($0.id, $0)
      })
    for id in messages.keys where wanted[id] == nil { removeAnchor(for: id) }
    for (id, m) in wanted {
      if let old = messages[id], old != m { removeAnchor(for: id) }  // edited: rebuild
    }
    messages = wanted
    if localization == .localized { createMissingAnchors() }
  }

  private func createMissingAnchors() {
    guard let garSession else { return }
    for (id, m) in messages where anchorsByMessage[id] == nil && pending[id] == nil {
      let q =
        m.facingMode == .fixed
        ? GeoMath.eastUpSouthQuaternion(facingHeadingDeg: m.headingDeg ?? 0)
        : simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)
      do {
        pending[id] = try garSession.createAnchorOnTerrain(
          coordinate: m.coordinate, altitudeAboveTerrain: m.heightM, eastUpSouthQAnchor: q
        ) { [weak self] anchor, state in
          guard let self else { return }
          self.pending.removeValue(forKey: id)
          guard state == .success, let anchor, self.messages[id] != nil else {
            if let anchor { garSession.remove(anchor) }
            return
          }
          self.anchorsByMessage[id] = anchor
          self.messageByAnchor[anchor.identifier] = id
        }
      } catch {
        // Resource exhausted or not tracking yet; retried on the next sync.
      }
    }
  }

  private func removeAnchor(for id: UUID) {
    pending.removeValue(forKey: id)?.cancel()
    if let anchor = anchorsByMessage.removeValue(forKey: id) {
      messageByAnchor.removeValue(forKey: anchor.identifier)
      garSession?.remove(anchor)
    }
    entities.removeValue(forKey: id)?.removeFromParent()
  }

  // MARK: ARCore setup

  private func setUpGARSession() {
    guard garSession == nil else { return }
    guard let apiKey = AppConfig.arcoreAPIKey else {
      localization = .blocked("Add ARCORE_API_KEY to Config.xcconfig to see the sky. Groups and Nearby work without it.")
      return
    }
    do {
      let session = try GARSession(apiKey: apiKey, bundleIdentifier: nil)
      guard session.isGeospatialModeSupported(.enabled) else {
        localization = .blocked("This iPhone doesn't support ARCore Geospatial.")
        return
      }
      let config = GARSessionConfiguration()
      config.geospatialMode = .enabled
      var error: NSError?
      session.setConfiguration(config, error: &error)
      if let error {
        localization = .blocked("Couldn't start ARCore (\(error.code)).")
        return
      }
      garSession = session
      localization = .localizing
    } catch let error as NSError {
      localization = .blocked("Couldn't start ARCore (\(error.code)).")
    }
  }

  private func updateLocalization(_ frame: GARFrame) {
    guard let earth = frame.earth else { return }
    if earth.earthState != .enabled {
      let reason: String
      switch earth.earthState {
      case .errorNotAuthorized: reason = "ARCore API key rejected. Check the Google Cloud setup."
      case .errorResourceExhausted: reason = "ARCore quota exhausted. Try again later."
      default: reason = "ARCore Geospatial is unavailable right now."
      }
      setLocalization(.blocked(reason))
      return
    }
    guard earth.trackingState == .tracking, let t = earth.cameraGeospatialTransform else {
      setLocalization(.localizing)
      return
    }
    let h = t.horizontalAccuracy, yaw = t.orientationYawAccuracy
    switch localization {
    case .localized:
      if h > thresholds.exitHorizontalM || yaw > thresholds.exitYawDeg {
        setLocalization(.localizing)
      }
    default:
      if h <= thresholds.enterHorizontalM && yaw <= thresholds.enterYawDeg {
        setLocalization(.localized)
        createMissingAnchors()
      }
    }
    if Date().timeIntervalSince(lastPublish) > 0.2 {
      lastPublish = Date()
      pose = Pose(
        coordinate: t.coordinate,
        headingDeg: GeoMath.compassHeading(eastUpSouthQ: t.eastUpSouthQTarget),
        horizontalAccuracyM: h, yawAccuracyDeg: yaw)
    }
  }

  private func setLocalization(_ value: Localization) {
    if localization != value { localization = value }
  }

  // MARK: Tap to open a message

  @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
    let point = gesture.location(in: arView)
    var entity = arView.entity(at: point)
    while let e = entity {
      if e.name.hasPrefix("msg:"), let id = UUID(uuidString: String(e.name.dropFirst(4))) {
        onTapMessage?(id)
        return
      }
      entity = e.parent
    }
  }
}

// MARK: - ARSessionDelegate

extension GeospatialController: ARSessionDelegate {
  func session(_ session: ARSession, didUpdate frame: ARFrame) {
    guard let garSession, let garFrame = try? garSession.update(frame) else { return }
    updateLocalization(garFrame)

    let show = localization == .localized
    worldRoot.isEnabled = show
    guard show else { return }

    let cam = simd_make_float3(frame.camera.transform.columns.3)
    for anchor in garFrame.anchors {
      guard let id = messageByAnchor[anchor.identifier], let message = messages[id] else {
        continue
      }
      let entity: Entity
      if let existing = entities[id] {
        entity = existing
      } else {
        entity = MessageEntityFactory.make(message)
        entity.setParent(worldRoot)
        entities[id] = entity
      }
      entity.isEnabled =
        anchor.trackingState == .tracking && (groupFilter == nil || groupFilter == message.groupId)
      guard entity.isEnabled else { continue }

      let pos = simd_make_float3(anchor.transform.columns.3)
      // Keep apparent size roughly constant: ~0.5 m glyphs at 12 m, scaled with distance.
      let scale = max(1, simd_distance(cam, pos) / 12)
      let rotation: simd_quatf
      switch message.facingMode {
      case .billboard:
        let d = cam - pos
        rotation = simd_quatf(angle: atan2(d.x, d.z), axis: SIMD3<Float>(0, 1, 0))
      case .fixed:
        rotation = simd_quatf(anchor.transform)
      }
      entity.transform = Transform(
        scale: SIMD3<Float>(repeating: scale), rotation: rotation, translation: pos)
    }
  }
}

// MARK: - Location permission (ARCore needs precise location before it can localize)

extension GeospatialController: CLLocationManagerDelegate {
  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    switch manager.authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse:
      guard manager.accuracyAuthorization == .fullAccuracy else {
        localization = .blocked("Turn on Precise Location for Skywrite in Settings.")
        return
      }
      setUpGARSession()
      manager.requestLocation()
    case .notDetermined:
      manager.requestWhenInUseAuthorization()
    default:
      localization = .blocked("Location access is off. Enable it in Settings to see messages.")
    }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard let location = locations.last, let garSession else { return }
    garSession.checkVPSAvailability(coordinate: location.coordinate) { [weak self] availability in
      self?.vpsUnavailableHere = availability != .available
    }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
