import SwiftUI

enum Theme {
  static let bg = Color(hex: 0x0B1020)
  static let surface = Color(hex: 0x151B30)
  static let border = Color(hex: 0x26304F)
  static let text = Color(hex: 0xE8ECF6)
  static let muted = Color(hex: 0x9AA3BD)
  static let accent = Color(hex: 0x7CF3FF)
  static let onAccent = Color(hex: 0x04121A)
  static let amber = Color(hex: 0xFFB547)
  static let ok = Color(hex: 0x4ADE80)
  static let glass = Color(hex: 0x0B1020).opacity(0.72)

  static let sky = LinearGradient(
    colors: [Color(hex: 0x121C44), Color(hex: 0x2C3F7E), Color(hex: 0x8C6C8E)],
    startPoint: .top, endPoint: .bottom)

  static func display(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
    .system(size: size, weight: weight, design: .rounded)
  }
}

extension Color {
  init(hex: UInt32) {
    self.init(
      red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
      blue: Double(hex & 0xFF) / 255)
  }
}

/// Selectable capsule used for styles, groups, expiry, layers.
struct Pill: View {
  let title: String
  let selected: Bool
  var fill = false
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Text(title)
        .font(.subheadline.weight(.medium))
        .lineLimit(1)
        .padding(.horizontal, 14)
        .frame(maxWidth: fill ? .infinity : nil, minHeight: 40)
        .foregroundStyle(selected ? Theme.onAccent : Theme.text)
        .background(selected ? Theme.accent : Theme.surface.opacity(0.85), in: Capsule())
        .overlay(Capsule().stroke(selected ? Theme.accent : Theme.border))
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

struct FieldLabel: View {
  let text: String
  var trailing: String?
  var body: some View {
    HStack {
      Text(text).font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
      Spacer()
      if let trailing { Text(trailing).font(.footnote.weight(.semibold)).foregroundStyle(Theme.text) }
    }
  }
}

/// SwiftUI rendering of a message style, used in the compose preview.
struct StyledMessageText: View {
  let text: String
  let style: MessageStyle
  var size: CGFloat = 26

  var body: some View {
    switch style {
    case .neon:
      Text(text).font(Theme.display(size, .semibold))
        .foregroundStyle(Color(hex: 0xB8F8FF))
        .shadow(color: Color(hex: 0x22D3EE), radius: 3)
        .shadow(color: Color(hex: 0x22D3EE), radius: 9)
    case .smoke:
      Text(text).font(.system(size: size, weight: .semibold)).kerning(0.5)
        .foregroundStyle(.white)
        .shadow(color: .white.opacity(0.75), radius: 7)
    case .banner:
      Text(text).font(Theme.display(size))
        .foregroundStyle(Color(hex: 0x1A1206))
        .padding(.horizontal, 14).padding(.vertical, 6)
        .background(Theme.amber, in: RoundedRectangle(cornerRadius: 6))
    }
  }
}

extension View {
  /// Shows a transient banner for store notices / errors.
  func toast(_ message: Binding<String?>) -> some View {
    overlay(alignment: .top) {
      if let text = message.wrappedValue {
        Text(text)
          .font(.subheadline.weight(.semibold))
          .multilineTextAlignment(.center)
          .foregroundStyle(Theme.bg)
          .padding(.horizontal, 16).padding(.vertical, 12)
          .background(Theme.text, in: RoundedRectangle(cornerRadius: 14))
          .padding(.top, 60).padding(.horizontal, 24)
          .transition(.move(edge: .top).combined(with: .opacity))
          .task(id: text) {
            try? await Task.sleep(for: .seconds(2.6))
            withAnimation { message.wrappedValue = nil }
          }
          .accessibilityAddTraits(.isStaticText)
      }
    }
    .animation(.easeOut(duration: 0.2), value: message.wrappedValue)
  }
}
