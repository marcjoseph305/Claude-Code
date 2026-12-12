import SwiftUI

struct GroupsView: View {
  @EnvironmentObject private var groups: GroupStore
  @EnvironmentObject private var session: SessionStore
  @State private var newName = ""
  @State private var joinCode = ""
  @State private var leaving: SkyGroup?

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          if let error = groups.errorMessage {
            Text(error).font(.footnote).foregroundStyle(Theme.amber)
          }
          ForEach(groups.groups) { card($0) }
          if groups.groups.isEmpty {
            Text("You're not in any groups yet. Create one for your crew, or join with a code a friend sent you.")
              .font(.subheadline).foregroundStyle(Theme.muted)
          }
          inputRow(
            label: "Create a group", placeholder: "e.g. Saturday gravel crew", text: $newName,
            button: "Create", filled: true
          ) {
            if await groups.create(name: newName) != nil { newName = "" }
          }
          inputRow(
            label: "Join with an invite code", placeholder: "ABC-123", text: $joinCode,
            button: "Join", filled: false
          ) {
            if await groups.join(code: joinCode) != nil { joinCode = "" }
          }
          Button("Sign out", role: .destructive) { Task { await session.signOut() } }
            .font(.footnote).padding(.top, 24)
        }
        .padding(16)
      }
      .background(Theme.bg)
      .navigationTitle("Groups")
      .refreshable { await groups.load() }
      .confirmationDialog(
        "Leave \(leaving?.name ?? "group")?", isPresented: Binding(get: { leaving != nil }, set: { if !$0 { leaving = nil } }),
        titleVisibility: .visible
      ) {
        Button("Leave group", role: .destructive) {
          if let g = leaving { Task { await groups.leave(g) } }
          leaving = nil
        }
        Button("Cancel", role: .cancel) { leaving = nil }
      }
    }
  }

  private func card(_ g: SkyGroup) -> some View {
    let isOwner = g.ownerId == session.userId
    return VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text(g.name).font(.headline)
        Spacer()
        if let count = g.memberCount {
          Text("\(count) member\(count == 1 ? "" : "s")").font(.caption).foregroundStyle(Theme.muted)
        }
        Menu {
          if isOwner {
            Button("New invite code", systemImage: "arrow.triangle.2.circlepath") {
              Task { await groups.rotateCode(g) }
            }
          }
          Button("Leave group", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
            leaving = g
          }
        } label: {
          Image(systemName: "ellipsis").frame(width: 44, height: 32)
        }
        .accessibilityLabel("Group options")
      }
      HStack(spacing: 8) {
        Text(g.displayCode)
          .font(Theme.display(15, .semibold)).kerning(1)
          .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
          .padding(.horizontal, 12)
          .background(Theme.bg, in: RoundedRectangle(cornerRadius: 10))
          .textSelection(.enabled)
        ShareLink(
          item: g.inviteURL,
          message: Text("Join \(g.name) on Skywrite: code \(g.displayCode)")
        ) {
          Text("Share invite").font(.footnote.weight(.semibold))
            .padding(.horizontal, 14).frame(minHeight: 36)
            .background(Theme.border, in: RoundedRectangle(cornerRadius: 10))
        }
      }
    }
    .padding(14)
    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.border))
  }

  private func inputRow(
    label: String, placeholder: String, text: Binding<String>, button: String, filled: Bool,
    action: @escaping () async -> Void
  ) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      FieldLabel(text: label)
      HStack(spacing: 8) {
        TextField(placeholder, text: text)
          .textInputAutocapitalization(filled ? .sentences : .characters)
          .autocorrectionDisabled(!filled)
          .padding(.horizontal, 14).frame(height: 44)
          .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
          .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border))
        Button {
          Task { await action() }
        } label: {
          Text(button).font(.subheadline.weight(.bold))
            .padding(.horizontal, 16).frame(height: 44)
            .foregroundStyle(filled ? Theme.onAccent : Theme.accent)
            .background(filled ? Theme.accent : .clear, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.accent))
        }
        .disabled(text.wrappedValue.trimmingCharacters(in: .whitespaces).isEmpty)
      }
    }
  }
}
