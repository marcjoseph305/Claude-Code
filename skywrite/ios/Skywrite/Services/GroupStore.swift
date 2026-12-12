import Foundation
import Supabase

@MainActor
final class GroupStore: ObservableObject {
  @Published private(set) var groups: [SkyGroup] = []
  @Published var errorMessage: String?
  @Published var notice: String?

  func group(_ id: UUID) -> SkyGroup? { groups.first { $0.id == id } }

  func load() async {
    do {
      groups = try await supabase.from("groups")
        .select("id,name,owner_id,invite_code,created_at,group_members(count)")
        .order("created_at")
        .execute().value
    } catch {
      errorMessage = error.userMessage
    }
  }

  @discardableResult
  func create(name: String) async -> SkyGroup? {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    do {
      let g: SkyGroup = try await supabase.rpc("create_group", params: ["p_name": trimmed])
        .execute().value
      await load()
      notice = "Created \(g.name). Share the invite code."
      return g
    } catch {
      errorMessage = error.userMessage
      return nil
    }
  }

  @discardableResult
  func join(code: String) async -> SkyGroup? {
    let normalized = InviteLink.normalize(code)
    guard normalized.count == 6 else {
      errorMessage = "Invite codes are 6 characters."
      return nil
    }
    do {
      let g: SkyGroup = try await supabase.rpc("join_group", params: ["p_code": normalized])
        .execute().value
      await load()
      notice = "Joined \(g.name)"
      return g
    } catch {
      errorMessage = error.userMessage
      return nil
    }
  }

  func leave(_ group: SkyGroup) async {
    do {
      try await supabase.rpc("leave_group", params: ["p_group_id": group.id.uuidString]).execute()
      await load()
    } catch {
      errorMessage = error.userMessage
    }
  }

  func rotateCode(_ group: SkyGroup) async {
    do {
      let _: String = try await supabase.rpc(
        "rotate_invite_code", params: ["p_group_id": group.id.uuidString]
      ).execute().value
      await load()
      notice = "New invite code for \(group.name). Old links stop working."
    } catch {
      errorMessage = error.userMessage
    }
  }
}
