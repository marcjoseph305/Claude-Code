import CoreLocation
import Foundation
import simd

/// Spherical-earth helpers. Accurate to well under a metre at the distances we use (< 2 km).
enum GeoMath {
  static let earthRadiusM = 6_371_008.8

  static func radians(_ d: Double) -> Double { d * .pi / 180 }
  static func degrees(_ r: Double) -> Double { r * 180 / .pi }

  /// 0..<360
  static func normalize(_ deg: Double) -> Double {
    let r = deg.truncatingRemainder(dividingBy: 360)
    return r < 0 ? r + 360 : r
  }

  /// -180..<180, e.g. how far to turn from `heading` to face `bearing`.
  static func signedDelta(_ deg: Double) -> Double {
    let n = normalize(deg)
    return n >= 180 ? n - 360 : n
  }

  /// Point reached by travelling `distanceM` from `origin` along compass `bearingDeg`.
  static func destination(
    from origin: CLLocationCoordinate2D, bearingDeg: Double, distanceM: Double
  ) -> CLLocationCoordinate2D {
    let delta = distanceM / earthRadiusM
    let theta = radians(bearingDeg)
    let phi1 = radians(origin.latitude)
    let lambda1 = radians(origin.longitude)
    let phi2 = asin(sin(phi1) * cos(delta) + cos(phi1) * sin(delta) * cos(theta))
    let lambda2 =
      lambda1 + atan2(sin(theta) * sin(delta) * cos(phi1), cos(delta) - sin(phi1) * sin(phi2))
    let lon = (degrees(lambda2) + 540).truncatingRemainder(dividingBy: 360) - 180
    return .init(latitude: degrees(phi2), longitude: lon)
  }

  /// Initial compass bearing from `a` to `b`, 0..<360.
  static func bearing(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> Double {
    let phi1 = radians(a.latitude), phi2 = radians(b.latitude)
    let dLambda = radians(b.longitude - a.longitude)
    let y = sin(dLambda) * cos(phi2)
    let x = cos(phi1) * sin(phi2) - sin(phi1) * cos(phi2) * cos(dLambda)
    return normalize(degrees(atan2(y, x)))
  }

  static func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
    CLLocation(latitude: a.latitude, longitude: a.longitude)
      .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
  }

  // MARK: ARCore East-Up-South frame (x = east, y = up, z = south)

  /// Compass heading the camera looks toward, from ARCore's `eastUpSouthQTarget`.
  /// The camera looks down its local -Z axis.
  static func compassHeading(eastUpSouthQ q: simd_quatf) -> Double {
    let forward = q.act(SIMD3<Float>(0, 0, -1))
    return normalize(degrees(atan2(Double(forward.x), Double(-forward.z))))
  }

  /// Orientation whose local +Z (the readable side of our text) points along compass `headingDeg`.
  static func eastUpSouthQuaternion(facingHeadingDeg headingDeg: Double) -> simd_quatf {
    simd_quatf(angle: Float(radians(180 - headingDeg)), axis: SIMD3<Float>(0, 1, 0))
  }

  /// Heading a +Z-facing object with this EUS orientation faces. Inverse of the above.
  static func facingHeading(eastUpSouthQ q: simd_quatf) -> Double {
    let front = q.act(SIMD3<Float>(0, 0, 1))
    return normalize(degrees(atan2(Double(front.x), Double(-front.z))))
  }
}
