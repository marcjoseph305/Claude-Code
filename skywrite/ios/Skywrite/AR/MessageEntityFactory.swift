import RealityKit
import UIKit

/// Builds the 3D text for a message. Local +Z is the readable side.
/// Base glyph height is 0.5 m; the controller scales it with distance.
enum MessageEntityFactory {
  static func make(_ message: SkyMessage) -> Entity {
    let root = Entity()
    root.name = "msg:\(message.id.uuidString)"

    let weight: UIFont.Weight = message.style == .smoke ? .semibold : .bold
    let mesh = MeshResource.generateText(
      message.body,
      extrusionDepth: 0.02,
      font: .systemFont(ofSize: 0.5, weight: weight),
      containerFrame: CGRect(x: 0, y: 0, width: 6, height: 4),
      alignment: .center,
      lineBreakMode: .byWordWrapping)

    let text = ModelEntity(mesh: mesh, materials: [material(textColor(message.style))])
    let bounds = text.visualBounds(relativeTo: nil)
    // Center the text block on the anchor.
    text.position = SIMD3<Float>(-bounds.center.x, -bounds.center.y, 0)
    root.addChild(text)

    switch message.style {
    case .neon:
      let glow = ModelEntity(
        mesh: mesh,
        materials: [material(UIColor(red: 0.13, green: 0.83, blue: 0.93, alpha: 1), opacity: 0.35)]
      )
      glow.scale = SIMD3<Float>(1.04, 1.04, 1)
      glow.position = SIMD3<Float>(-bounds.center.x * 1.04, -bounds.center.y * 1.04, -0.03)
      root.addChild(glow)
    case .banner:
      let plate = ModelEntity(
        mesh: .generatePlane(
          width: bounds.extents.x + 0.4, height: bounds.extents.y + 0.25, cornerRadius: 0.06),
        materials: [material(UIColor(red: 1.0, green: 0.71, blue: 0.28, alpha: 1))])
      plate.position = SIMD3<Float>(0, 0, -0.03)
      root.addChild(plate)
    case .smoke:
      break
    }

    root.generateCollisionShapes(recursive: true)  // enables tap-to-open
    return root
  }

  private static func textColor(_ style: MessageStyle) -> UIColor {
    switch style {
    case .neon: return UIColor(red: 0.72, green: 0.97, blue: 1.0, alpha: 1)
    case .smoke: return UIColor.white.withAlphaComponent(0.9)
    case .banner: return UIColor(red: 0.10, green: 0.07, blue: 0.02, alpha: 1)
    }
  }

  private static func material(_ color: UIColor, opacity: Float? = nil) -> UnlitMaterial {
    var m = UnlitMaterial(color: color)
    if let opacity { m.blending = .transparent(opacity: .init(floatLiteral: opacity)) }
    return m
  }
}
