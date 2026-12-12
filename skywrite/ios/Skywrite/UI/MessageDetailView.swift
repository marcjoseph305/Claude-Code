import SwiftUI

/// Opened by tapping a message in AR. Holds the safety actions (report, block, delete).
struct MessageDetailView: View {
  @EnvironmentObject private var messages: MessageStore
  @EnvironmentObject private var groups: GroupStore
  @EnvironmentObject private var session: SessionStore
  @Environment(\.dismiss) private var dismiss
  let message: SkyMessage

  @State private var reporting = false
  @State private var confirmBlock = false
  @State private var reported = false

  private var isAuthor: Bool { message.authorId == session.userId }
  private var isGroupOwner: Bool { groups.group(message.groupId)?.ownerId == session.userId }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      StyledMessageText(text: message.body, style: message.style, size: 24)
      Text("@\(message.authorHandle) · \(message.groupName)").font(.subheadline)
      Text(details).font(.footnote).foregroundStyle(Theme.muted)
      if reported {
        Text("Thanks. The report was sent to the Skywrite team.").font(.footnote)
          .foregroundStyle(Theme.ok)
      }
      Spacer()
      HStack(spacing: 10) {
        if isAuthor || isGroupOwner {
          Button("Delete", role: .destructive) {
            Task {
              await messages.delete(message)
              dismiss()
            }
          }
        }
        if !isAuthor {
          Button("Report") { reporting = true }
          Button("Block @\(message.authorHandle)", role: .destructive) { confirmBlock = true }
        }
      }
      .buttonStyle(.bordered)
    }
    .padding(24)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Theme.bg)
    .confirmationDialog("Why are you reporting this?", isPresented: $reporting, titleVisibility: .visible) {
      ForEach(ReportReason.allCases) { reason in
        Button(reason.label) {
          Task { reported = await messages.report(message, reason: reason) }
        }
      }
    }
    .confirmationDialog(
      "Block @\(message.authorHandle)? You won't see their messages anywhere.",
      isPresented: $confirmBlock, titleVisibility: .visible
    ) {
      Button("Block", role: .destructive) {
        Task {
          await messages.block(authorOf: message)
          dismiss()
        }
      }
    }
  }

  private var details: String {
    var parts = [
      "\(Int(message.distanceM)) m away", "\(Int(message.heightM)) m up",
      message.facingMode == .billboard ? "faces viewer" : "fixed direction",
    ]
    parts.append(
      message.expiresAt.map { "expires \($0.formatted(.relative(presentation: .named)))" }
        ?? "permanent")
    return parts.joined(separator: " · ")
  }
}
