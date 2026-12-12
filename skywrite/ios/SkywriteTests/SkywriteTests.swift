import CoreLocation
import XCTest
import simd

@testable import Skywrite

final class GeoMathTests: XCTestCase {
  let washPark = CLLocationCoordinate2D(latitude: 39.7003, longitude: -104.9690)

  func testDestinationAndBearingRoundTrip() {
    for bearing in stride(from: 0.0, to: 360, by: 30) {
      let p = GeoMath.destination(from: washPark, bearingDeg: bearing, distanceM: 60)
      XCTAssertEqual(GeoMath.distance(washPark, p), 60, accuracy: 0.5)
      XCTAssertEqual(GeoMath.signedDelta(GeoMath.bearing(from: washPark, to: p) - bearing), 0, accuracy: 0.1)
    }
  }

  func testSignedDelta() {
    XCTAssertEqual(GeoMath.signedDelta(350), -10)
    XCTAssertEqual(GeoMath.signedDelta(-370), -10)
    XCTAssertEqual(GeoMath.signedDelta(190), -170)
    XCTAssertEqual(GeoMath.normalize(-30), 330)
  }

  func testFacingQuaternionRoundTrip() {
    for heading in stride(from: 0.0, to: 360, by: 45) {
      let q = GeoMath.eastUpSouthQuaternion(facingHeadingDeg: heading)
      XCTAssertEqual(GeoMath.signedDelta(GeoMath.facingHeading(eastUpSouthQ: q) - heading), 0, accuracy: 0.01)
    }
  }

  func testCompassHeadingFromCameraQuaternion() {
    // Identity camera in EUS looks along -Z = north.
    XCTAssertEqual(GeoMath.compassHeading(eastUpSouthQ: simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)), 0, accuracy: 0.01)
    // Rotating +90° about up turns -Z toward -X = west.
    let west = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(0, 1, 0))
    XCTAssertEqual(GeoMath.compassHeading(eastUpSouthQ: west), 270, accuracy: 0.01)
  }
}

final class UtilityTests: XCTestCase {
  func testInviteLinks() {
    XCTAssertEqual(InviteLink.code(from: URL(string: "skywrite://join/K7Q2MX")!), "K7Q2MX")
    XCTAssertEqual(InviteLink.code(from: URL(string: "https://skywrite.app/j/k7q-2mx")!), "K7Q2MX")
    XCTAssertNil(InviteLink.code(from: URL(string: "skywrite://join/ABC")!))
    XCTAssertEqual(InviteLink.code(from: InviteLink.url(for: "R4P9TZ")), "R4P9TZ")
  }

  func testPhoneNormalisation() {
    XCTAssertEqual(PhoneNumber.e164("(303) 555-0123"), "+13035550123")
    XCTAssertEqual(PhoneNumber.e164("1 303 555 0123"), "+13035550123")
    XCTAssertEqual(PhoneNumber.e164("+33 6 12 34 56 78"), "+33612345678")
    XCTAssertNil(PhoneNumber.e164("555-0123"))
  }

  func testDraftValidation() {
    var d = MessageDraft()
    XCTAssertFalse(d.isValid)
    d.body = "  Pow day  "
    XCTAssertFalse(d.isValid, "needs a group")
    d.groupId = UUID()
    XCTAssertTrue(d.isValid)
    XCTAssertEqual(d.trimmedBody, "Pow day")
    XCTAssertEqual(d.facingMode, .billboard, "always-faces-viewer is the default")
  }
}
