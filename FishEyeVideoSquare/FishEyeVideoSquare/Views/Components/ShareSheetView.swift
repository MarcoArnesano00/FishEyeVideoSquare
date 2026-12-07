import SwiftUI
import UIKit

/// Wrapper nativo `UIActivityViewController` per la condivisione foto/video dalla Galleria (ref screenshot `22`).
struct ShareSheetView: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
