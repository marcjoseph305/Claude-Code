import CoreLocation
import Foundation

enum MessageStyle: String, Codable, CaseIterable, Identifiable {
  case neon, smoke, banner
  var id: String { rawValue }
  var label: String { rawValue.capitalized }
}

enum FacingMode: String, Codable {
  /// Turns to face each viewer every frame. Default.
  case billboard
  /// Faces a fixed compass heading (`headingDeg`).
  case fixed
}

enum Expiry: String, CaseIterable, Identifiable {
  case day = "24h", week = "7d", month = "30d", permanent
  var id: String { rawValue }
  var label: String { self == .permanent ? "Permanent" : rawValue }
}

struct SkyGroup: Identifiable, Hashable, Decodable {
  let id: UUID
  let name: String
  let ownerId: UUID
  let inviteCode: String
  let createdAt: Date
  /// Present when loaded with `group_members(count)`.
  var memberCount: Int?

  /// "K7Q2MX" -> "K7Q-2MX"
  var displayCode: String { String(inviteCode.prefix(3)) + "-" + String(inviteCode.suffix(3)) }
  var inviteURL: URL { InviteLink.url(for: inviteCode) }

  enum CodingKeys: String, CodingKey {
    case id, name
    case ownerId = "owner_id"
    case inviteCode = "invite_code"
    case createdAt = "created_at"
    case groupMembers = "group_members"
  }
  private struct CountRow: Decodable { let count: Int }

  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    id = try c.decode(UUID.self, forKey: .id)
    name = try c.decode(String.self, forKey: .name)
    ownerId = try c.decode(UUID.self, forKey: .ownerId)
    inviteCode = try c.decode(String.self, forKey: .inviteCode)
    createdAt = try c.decode(Date.self, forKey: .createdAt)
    memberCount = try c.decodeIfPresent([CountRow].self, forKey: .groupMembers)?.first?.count
  }
}

/// A row from the `nearby_messages` RPC.
struct SkyMessage: Identifiable, Hashable, Decodable {
  let id: UUID
  let groupId: UUID
  let groupName: String
  let authorId: UUID
  let authorHandle: String
  let body: String
  let style: MessageStyle
  let lat: Double
  let lng: Double
  let heightM: Double
  let facingMode: FacingMode
  let headingDeg: Double?
  let expiresAt: Date?
  let createdAt: Date
  let distanceM: Double

  var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lng) }

  enum CodingKeys: String, CodingKey {
    case id, body, style, lat, lng
    case groupId = "group_id", groupName = "group_name"
    case authorId = "author_id", authorHandle = "author_handle"
    case heightM = "height_m", facingMode = "facing_mode", headingDeg = "heading_deg"
    case expiresAt = "expires_at", createdAt = "created_at", distanceM = "distance_m"
  }
}

/// What the compose screen produces.
struct MessageDraft {
  var body = ""
  var style: MessageStyle = .neon
  var heightM: Double = 40
  var facingMode: FacingMode = .billboard
  /// Only for `.fixed`: degrees the text is turned from facing the author (-90...90, + = right).
  var facingOffset: Double = 0
  var groupId: UUID?
  var expiry: Expiry = .week

  static let maxLength = 60
  var trimmedBody: String { body.trimmingCharacters(in: .whitespacesAndNewlines) }
  var isValid: Bool { !trimmedBody.isEmpty && trimmedBody.count <= Self.maxLength && groupId != nil }
}

enum ReportReason: String, CaseIterable, Identifiable {
  case harassment, hate, sexual, spam, privacy, other
  var id: String { rawValue }
  var label: String {
    switch self {
    case .privacy: return "Shares private info"
    case .sexual: return "Sexual content"
    default: return rawValue.capitalized
    }
  }
}
