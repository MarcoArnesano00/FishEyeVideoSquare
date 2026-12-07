import MetalKit
import SwiftUI
import UIKit

/// Mirino quadrato 1:1 su `MTKView` Metal 60 fps con gesture native tap-to-focus e pinch-to-zoom.
struct MetalPreviewView: UIViewRepresentable {
    let renderer: MetalCameraRenderer?
    var interactiveGesturesEnabled: Bool = true
    var onTapToFocus: ((_ normalizedPoint: CGPoint, _ viewPoint: CGPoint) -> Void)?
    var onPinchChanged: ((CGFloat) -> Void)?
    var onPinchEnded: (() -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> MTKView {
        let mtkView = MTKView()
        mtkView.backgroundColor = .black
        mtkView.isOpaque = true
        mtkView.colorPixelFormat = .bgra8Unorm
        mtkView.clearColor = MTLClearColorMake(0, 0, 0, 1)
        mtkView.framebufferOnly = true
        mtkView.preferredFramesPerSecond = 60
        mtkView.enableSetNeedsDisplay = false
        mtkView.isPaused = false
        mtkView.contentMode = .scaleAspectFit

        if let renderer = renderer {
            mtkView.device = renderer.device
            mtkView.delegate = renderer
        }

        let tapGesture = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        let pinchGesture = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePinch(_:)))
        mtkView.addGestureRecognizer(tapGesture)
        mtkView.addGestureRecognizer(pinchGesture)

        return mtkView
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        context.coordinator.parent = self
        if let renderer = renderer, uiView.delegate !== renderer {
            uiView.device = renderer.device
            uiView.delegate = renderer
        }
    }

    final class Coordinator: NSObject {
        var parent: MetalPreviewView

        init(parent: MetalPreviewView) {
            self.parent = parent
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard parent.interactiveGesturesEnabled, let view = gesture.view else { return }
            let location = gesture.location(in: view)
            let bounds = view.bounds
            guard bounds.width > 0 && bounds.height > 0 else { return }

            let normalized = CGPoint(
                x: min(max(location.x / bounds.width, 0.0), 1.0),
                y: min(max(location.y / bounds.height, 0.0), 1.0)
            )
            parent.onTapToFocus?(normalized, location)
        }

        @objc func handlePinch(_ gesture: UIPinchGestureRecognizer) {
            guard parent.interactiveGesturesEnabled else { return }
            switch gesture.state {
            case .changed:
                parent.onPinchChanged?(gesture.scale)
            case .ended, .cancelled, .failed:
                parent.onPinchEnded?()
            default:
                break
            }
        }
    }
}
