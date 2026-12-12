import SwiftUI

struct NearbyView: View {
  @EnvironmentObject private var messages: MessageStore
  @EnvironmentObject private var groups: GroupStore
  @EnvironmentObject private var location: LocationService
  let onLook: (SkyMessage) -> Void

  var body: some View {
    NavigationStack {
      List {
        Section {
          if messages.messages.isEmpty {
            Text(
              location.location == nil
                ? "Finding your location…"
                : "No messages from your groups within \(Int(MessageStore.radiusM)) m. Be the first: open Sky and tap +."
            )
            .font(.subheadline).foregroundStyle(Theme.muted)
            .listRowBackground(Theme.bg)
          }
          ForEach(messages.messages) { m in row(m) }
        } header: {
          Text("\(messages.messages.count) messages within \(Int(MessageStore.radiusM)) m, nearest first")
            .textCase(nil)
        }
      }
      .listStyle(.plain)
      .scrollContentBackground(.hidden)
      .background(Theme.bg)
      .navigationTitle("Nearby")
      .refreshable { await refresh(force: true) }
    }
    .onAppear { location.start() }
    .onDisappear { location.stop() }
    .task(id: location.location?.timestamp) { await refresh(force: false) }
  }

  private func refresh(force: Bool) async {
    guard let c = location.location?.coordinate else { return }
    if force { await messages.refresh(near: c) } else { await messages.refreshIfNeeded(near: c) }
  }

  private func row(_ m: SkyMessage) -> some View {
    let color = groupColor(m.groupId)
    let relative: Double? = {
      guard let here = location.location?.coordinate, let heading = location.heading else {
        return nil
      }
      return GeoMath.signedDelta(GeoMath.bearing(from: here, to: m.coordinate) - heading)
    }()
    return HStack(spacing: 12) {
      Image(systemName: "location.north.fill")
        .rotationEffect(.degrees(relative ?? 0))
        .opacity(relative == nil ? 0.4 : 1)
        .foregroundStyle(color)
        .frame(width: 40, height: 40)
        .background(Theme.bg, in: Circle())
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 3) {
        Text(m.body).font(.subheadline.weight(.semibold)).lineLimit(1)
        Text(meta(m)).font(.caption).foregroundStyle(Theme.muted)
      }
      Spacer(minLength: 8)
      Button("Look") { onLook(m) }
        .font(.footnote.weight(.semibold))
        .buttonStyle(.bordered)
        .tint(Theme.accent)
    }
    .padding(14)
    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.border))
    .listRowSeparator(.hidden)
    .listRowBackground(Theme.bg)
    .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
  }

  private func meta(_ m: SkyMessage) -> String {
    var parts = [m.groupName, "\(Int(m.distanceM)) m away", "\(Int(m.heightM)) m up"]
    if let exp = m.expiresAt {
      parts.append(exp.formatted(.relative(presentation: .named)).replacingOccurrences(of: "in ", with: "") + " left")
    } else {
      parts.append("Permanent")
    }
    return parts.joined(separator: " · ")
  }

  private func groupColor(_ id: UUID) -> Color {
    let palette: [Color] = [Theme.amber, Theme.accent, Color(hex: 0xC4B5FD), Color(hex: 0x86EFAC), Color(hex: 0xF9A8D4)]
    let index = groups.groups.firstIndex { $0.id == id } ?? 0
    return palette[index % palette.count]
  }
}
