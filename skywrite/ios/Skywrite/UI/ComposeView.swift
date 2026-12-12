import SwiftUI

struct ComposeView: View {
  @EnvironmentObject private var groups: GroupStore
  @Environment(\.dismiss) private var dismiss

  let canPlace: Bool
  /// Returns an error message, or nil on success.
  let onPlace: (MessageDraft) async -> String?
  let goToGroups: () -> Void

  @State private var draft = MessageDraft()
  @State private var placing = false
  @State private var error: String?

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 22) {
          preview
          messageField
          section("Style") {
            HStack(spacing: 8) {
              ForEach(MessageStyle.allCases) { s in
                Pill(title: s.label, selected: draft.style == s, fill: true) { draft.style = s }
              }
            }
          }
          VStack(alignment: .leading, spacing: 8) {
            FieldLabel(text: "Height", trailing: "\(Int(draft.heightM)) m")
            Slider(value: $draft.heightM, in: 10...100, step: 5)
              .accessibilityLabel("Height above ground")
          }
          facing
          section("Share with") { groupPicker }
          section("Expires") {
            HStack(spacing: 8) {
              ForEach(Expiry.allCases) { e in
                Pill(title: e.label, selected: draft.expiry == e, fill: true) { draft.expiry = e }
              }
            }
          }
        }
        .padding(16)
        .padding(.bottom, 100)
      }
      .safeAreaInset(edge: .bottom) { placeBar }
      .background(Theme.bg)
      .navigationTitle("New sky message")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
      }
      .onAppear {
        if draft.groupId == nil { draft.groupId = groups.groups.first?.id }
      }
    }
  }

  private var preview: some View {
    ZStack(alignment: .bottomLeading) {
      Theme.sky
      Rectangle().fill(Color(hex: 0x0E1428)).frame(height: 36)
        .frame(maxHeight: .infinity, alignment: .bottom)
      GeometryReader { geo in
        StyledMessageText(
          text: draft.trimmedBody.isEmpty ? "Your message" : draft.trimmedBody, style: draft.style
        )
        .multilineTextAlignment(.center)
        .frame(maxWidth: 260)
        .rotation3DEffect(
          .degrees(draft.facingMode == .fixed ? draft.facingOffset : 0), axis: (0, 1, 0),
          perspective: 0.5)
        .position(x: geo.size.width / 2, y: 170 - (draft.heightM - 10) / 90 * 130)
      }
      Text("~\(Int(SkyView.placementDistanceM)) m ahead · \(Int(draft.heightM)) m up")
        .font(.caption2).padding(.horizontal, 8).padding(.vertical, 3)
        .background(Theme.glass, in: Capsule())
        .padding(.leading, 12).padding(.bottom, 44)
    }
    .frame(height: 210)
    .clipShape(RoundedRectangle(cornerRadius: 16))
    .accessibilityHidden(true)
  }

  private var messageField: some View {
    VStack(alignment: .leading, spacing: 8) {
      FieldLabel(text: "Message")
      TextField("Write something for the sky", text: $draft.body, axis: .vertical)
        .lineLimit(2...3)
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border))
        .onChange(of: draft.body) { _, new in
          if new.count > MessageDraft.maxLength { draft.body = String(new.prefix(MessageDraft.maxLength)) }
        }
      Text("\(draft.body.count)/\(MessageDraft.maxLength)")
        .font(.caption).foregroundStyle(Theme.muted)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
  }

  private var facing: some View {
    VStack(alignment: .leading, spacing: 8) {
      FieldLabel(text: "Facing", trailing: facingLabel)
      HStack(spacing: 8) {
        Pill(title: "Always faces viewer", selected: draft.facingMode == .billboard, fill: true) {
          draft.facingMode = .billboard
        }
        Pill(title: "Fixed direction", selected: draft.facingMode == .fixed, fill: true) {
          draft.facingMode = .fixed
        }
      }
      if draft.facingMode == .fixed {
        Slider(value: $draft.facingOffset, in: -90...90, step: 5)
          .accessibilityLabel("Facing angle")
      } else {
        Text("The text turns to face each viewer, so it reads straight-on from any side.")
          .font(.caption).foregroundStyle(Theme.muted)
      }
    }
  }

  private var facingLabel: String {
    if draft.facingMode == .billboard { return "Always faces viewer" }
    if draft.facingOffset == 0 { return "Faces you" }
    return "Turned \(Int(abs(draft.facingOffset)))° \(draft.facingOffset > 0 ? "right" : "left")"
  }

  @ViewBuilder private var groupPicker: some View {
    if groups.groups.isEmpty {
      VStack(alignment: .leading, spacing: 8) {
        Text("Messages are shared with a group. Create or join one first.")
          .font(.subheadline).foregroundStyle(Theme.muted)
        Button("Go to Groups", action: goToGroups).font(.subheadline.weight(.semibold))
      }
    } else {
      FlowLayout(spacing: 8) {
        ForEach(groups.groups) { g in
          Pill(title: g.name, selected: draft.groupId == g.id) { draft.groupId = g.id }
        }
      }
    }
  }

  private var placeBar: some View {
    VStack(spacing: 8) {
      if let error { Text(error).font(.footnote).foregroundStyle(Theme.amber) }
      if !canPlace {
        Text("Waiting for precise positioning (±3 m). Point at buildings.")
          .font(.footnote).foregroundStyle(Theme.muted)
      }
      Button {
        Task {
          placing = true
          error = await onPlace(draft)
          placing = false
          if error == nil { dismiss() }
        }
      } label: {
        Group {
          if placing { ProgressView().tint(Theme.onAccent) } else { Text("Place in sky") }
        }
        .font(.headline)
        .frame(maxWidth: .infinity, minHeight: 54)
        .foregroundStyle(draft.isValid && canPlace ? Theme.onAccent : Theme.muted)
        .background(
          draft.isValid && canPlace ? Theme.accent : Theme.border,
          in: RoundedRectangle(cornerRadius: 14))
      }
      .disabled(!draft.isValid || !canPlace || placing)
    }
    .padding(16)
    .background(Theme.bg)
  }

  private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      FieldLabel(text: title)
      content()
    }
  }
}

/// Wrapping row of pills.
struct FlowLayout: Layout {
  var spacing: CGFloat = 8

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
    let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
    return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    var y = bounds.minY
    for row in arrange(width: bounds.width, subviews: subviews) {
      var x = bounds.minX
      for index in row.indices {
        let size = subviews[index].sizeThatFits(.unspecified)
        subviews[index].place(at: CGPoint(x: x, y: y), proposal: .init(size))
        x += size.width + spacing
      }
      y += row.height + spacing
    }
  }

  private struct Row {
    var indices: [Int] = []
    var width: CGFloat = 0
    var height: CGFloat = 0
  }

  private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
    var rows: [Row] = [Row()]
    for (i, view) in subviews.enumerated() {
      let size = view.sizeThatFits(.unspecified)
      if !rows[rows.count - 1].indices.isEmpty, rows[rows.count - 1].width + spacing + size.width > width {
        rows.append(Row())
      }
      var row = rows[rows.count - 1]
      row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
      row.height = max(row.height, size.height)
      row.indices.append(i)
      rows[rows.count - 1] = row
    }
    return rows
  }
}
