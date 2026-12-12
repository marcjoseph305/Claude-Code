import CoreLocation
import Foundation
import Supabase

@MainActor
final class MessageStore: ObservableObject {
  @Published private(set) var messages: [SkyMessage] = []
  @Published var errorMessage: String?

  static let radiusM: Double = 500
  private var lastFetch: (center: CLLocationCoordinate2D, at: Date)?

  func refresh(near center: CLLocationCoordinate2D) async {
    struct Params: Encodable {
      let p_lat: Double
      let p_lng: Double
      let p_radius_m: Double
    }
    do {
      messages = try await supabase.rpc(
        "nearby_messages",
        params: Params(p_lat: center.latitude, p_lng: center.longitude, p_radius_m: Self.radiusM)
      ).execute().value
      lastFetch = (center, Date())
    } catch {
      errorMessage = error.userMessage
    }
  }

  /// Re-fetch when we've moved 75 m or the data is a minute old.
  func refreshIfNeeded(near center: CLLocationCoordinate2D) async {
    if let last = lastFetch,
      GeoMath.distance(last.center, center) < 75,
      Date().timeIntervalSince(last.at) < 60
    {
      return
    }
    await refresh(near: center)
  }

  func post(
    _ draft: MessageDraft, at point: CLLocationCoordinate2D, headingDeg: Double?
  ) async throws {
    struct Params: Encodable {
      let p_group_id: UUID
      let p_body: String
      let p_style: String
      let p_lat: Double
      let p_lng: Double
      let p_height_m: Double
      let p_facing_mode: String
      let p_heading_deg: Double?
      let p_expires_in: String
    }
    guard let groupId = draft.groupId else { return }
    let params = Params(
      p_group_id: groupId, p_body: draft.trimmedBody, p_style: draft.style.rawValue,
      p_lat: point.latitude, p_lng: point.longitude, p_height_m: draft.heightM,
      p_facing_mode: draft.facingMode.rawValue,
      p_heading_deg: draft.facingMode == .fixed ? headingDeg : nil,
      p_expires_in: draft.expiry.rawValue)
    let _: UUID = try await supabase.rpc("post_message", params: params).execute().value
    lastFetch = nil
  }

  func delete(_ message: SkyMessage) async {
    do {
      try await supabase.from("messages").delete().eq("id", value: message.id).execute()
      messages.removeAll { $0.id == message.id }
    } catch {
      errorMessage = error.userMessage
    }
  }

  func report(_ message: SkyMessage, reason: ReportReason) async -> Bool {
    struct Row: Encodable {
      let message_id: UUID
      let reason: String
    }
    do {
      try await supabase.from("reports")
        .insert(Row(message_id: message.id, reason: reason.rawValue)).execute()
      return true
    } catch {
      // Unique violation = already reported; treat as success.
      if String(describing: error).contains("duplicate key") { return true }
      errorMessage = error.userMessage
      return false
    }
  }

  func block(authorOf message: SkyMessage) async {
    struct Row: Encodable { let blocked_id: UUID }
    do {
      try await supabase.from("blocks").insert(Row(blocked_id: message.authorId)).execute()
      messages.removeAll { $0.authorId == message.authorId }
    } catch {
      errorMessage = error.userMessage
    }
  }
}
