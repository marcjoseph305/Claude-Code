import SwiftUI

struct SkyView: View {
  @EnvironmentObject private var geo: GeospatialController
  @EnvironmentObject private var messages: MessageStore
  @EnvironmentObject private var groups: GroupStore
  @Binding var lookTarget: SkyMessage?
  let goToGroups: () -> Void

  @State private var composing = false
  @State private var selected: SkyMessage?
  @State private var notice: String?

  /// Messages are anchored this far ahead of the author, so they read in front of you, not overhead.
  static let placementDistanceM = 60.0

  var body: some View {
    ZStack {
      ARContainer(controller: geo).ignoresSafeArea()

      VStack(spacing: 10) {
        HStack {
          statusPill
          Spacer()
          if let pose = geo.pose { headingPill(pose.headingDeg) }
        }
        layerChips
        Spacer()
        if let card = centerCard {
          Text(card)
            .font(.subheadline).multilineTextAlignment(.center)
            .padding(16).frame(maxWidth: 280)
            .background(Theme.glass, in: RoundedRectangle(cornerRadius: 16))
        }
        Spacer()
        if let target = lookTarget, let pose = geo.pose { guide(to: target, pose: pose) }
        composeButton
      }
      .padding(.horizontal, 16)
      .padding(.bottom, 12)
    }
    .onAppear {
      geo.onTapMessage = { id in selected = messages.messages.first { $0.id == id } }
      geo.start()
    }
    .onDisappear { geo.pause() }
    .onReceive(messages.$messages) { geo.setMessages($0) }
    .task {
      // Poll the VPS pose and re-fetch nearby messages as the user moves.
      while !Task.isCancelled {
        if geo.localization == .localized, let pose = geo.pose {
          await messages.refreshIfNeeded(near: pose.coordinate)
        }
        try? await Task.sleep(for: .seconds(3))
      }
    }
    .sheet(isPresented: $composing) {
      ComposeView(
        canPlace: geo.canPlace,
        onPlace: place,
        goToGroups: {
          composing = false
          goToGroups()
        }
      )
      .presentationDetents([.large])
    }
    .sheet(item: $selected) { message in
      MessageDetailView(message: message).presentationDetents([.medium])
    }
    .toast($notice)
  }

  // MARK: Pieces

  private var statusPill: some View {
    let (dot, label): (Color, String) = {
      switch geo.localization {
      case .idle, .localizing: return (Theme.amber, "Localizing…")
      case .blocked: return (.red, "AR unavailable")
      case .localized:
        guard let p = geo.pose else { return (Theme.ok, "VPS locked") }
        return (
          Theme.ok,
          String(format: "VPS locked · ±%.1f m · %.1f°", p.horizontalAccuracyM, p.yawAccuracyDeg)
        )
      }
    }()
    return HStack(spacing: 8) {
      Circle().fill(dot).frame(width: 8, height: 8)
      Text(label).font(.caption.weight(.medium))
    }
    .padding(.horizontal, 12).padding(.vertical, 7)
    .background(Theme.glass, in: Capsule())
    .accessibilityElement(children: .combine)
  }

  private func headingPill(_ heading: Double) -> some View {
    let dirs = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
    let label = "\(dirs[Int((heading / 45).rounded()) % 8]) \(Int(heading.rounded()))°"
    return Text(label).font(Theme.display(12, .semibold))
      .padding(.horizontal, 12).padding(.vertical, 7)
      .background(Theme.glass, in: Capsule())
  }

  private var layerChips: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) {
        Pill(title: "All groups", selected: geo.groupFilter == nil) { geo.groupFilter = nil }
        ForEach(groups.groups) { g in
          Pill(title: g.name, selected: geo.groupFilter == g.id) { geo.groupFilter = g.id }
        }
      }
    }
  }

  private var centerCard: String? {
    switch geo.localization {
    case .blocked(let reason): return reason
    case .idle, .localizing:
      return geo.vpsUnavailableHere
        ? "Visual positioning isn't available here. Messages need Street View coverage to appear."
        : "Localizing with VPS. Point the camera at nearby buildings."
    case .localized: return nil
    }
  }

  private func guide(to target: SkyMessage, pose: GeospatialController.Pose) -> some View {
    let bearing = GeoMath.bearing(from: pose.coordinate, to: target.coordinate)
    let turn = GeoMath.signedDelta(bearing - pose.headingDeg)
    let text =
      abs(turn) < 15 ? "Ahead: \(target.body)" : "Turn \(turn < 0 ? "left" : "right") to find it"
    return HStack(spacing: 10) {
      Image(systemName: "location.north.fill").rotationEffect(.degrees(turn))
        .foregroundStyle(Theme.accent)
      Text(text).font(.subheadline.weight(.semibold)).lineLimit(1)
      Button {
        lookTarget = nil
      } label: {
        Image(systemName: "xmark").font(.caption.weight(.bold))
      }
      .accessibilityLabel("Stop guiding")
    }
    .padding(.horizontal, 14).padding(.vertical, 10)
    .background(Theme.glass, in: Capsule())
  }

  private var composeButton: some View {
    Button {
      composing = true
    } label: {
      Image(systemName: "plus").font(.title2.weight(.bold))
        .frame(width: 60, height: 60)
        .foregroundStyle(Theme.onAccent)
        .background(Theme.accent, in: Circle())
    }
    .accessibilityLabel("New sky message")
  }

  // MARK: Placement

  /// Anchors the draft ~60 m ahead of the camera, at the chosen height above terrain.
  private func place(_ draft: MessageDraft) async -> String? {
    guard geo.canPlace, let pose = geo.pose else {
      return "Hold steady while positioning improves (needs ±3 m)."
    }
    let point = GeoMath.destination(
      from: pose.coordinate, bearingDeg: pose.headingDeg, distanceM: Self.placementDistanceM)
    // Fixed text faces back toward the author, turned by the chosen offset.
    let heading = GeoMath.normalize(pose.headingDeg + 180 + draft.facingOffset)
    do {
      try await messages.post(draft, at: point, headingDeg: heading)
      await messages.refresh(near: pose.coordinate)
      let groupName = groups.group(draft.groupId!)?.name ?? "your group"
      notice = "Anchored for \(groupName) · \(Int(draft.heightM)) m up"
      return nil
    } catch {
      return error.userMessage
    }
  }
}
