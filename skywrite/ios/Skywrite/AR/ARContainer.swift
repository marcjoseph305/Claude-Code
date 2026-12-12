import RealityKit
import SwiftUI

struct ARContainer: UIViewRepresentable {
  let controller: GeospatialController
  func makeUIView(context: Context) -> ARView { controller.arView }
  func updateUIView(_ uiView: ARView, context: Context) {}
}
