import UIKit

/// Gestore centralizzato del feedback aptico UIKit (docs/UI_BLUEPRINT.md §2.3).
@MainActor
final class HapticManager {
    static let shared = HapticManager()

    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let selectionGenerator = UISelectionFeedbackGenerator()
    private let notificationGenerator = UINotificationFeedbackGenerator()

    private init() {
        lightImpact.prepare()
        mediumImpact.prepare()
        heavyImpact.prepare()
        selectionGenerator.prepare()
        notificationGenerator.prepare()
    }

    func lightTap() {
        lightImpact.impactOccurred()
        lightImpact.prepare()
    }

    func photoShutter() {
        mediumImpact.impactOccurred()
        mediumImpact.prepare()
    }

    func videoRecordToggle() {
        heavyImpact.impactOccurred()
        heavyImpact.prepare()
    }

    func selectionChanged() {
        selectionGenerator.selectionChanged()
        selectionGenerator.prepare()
    }

    func warningNotification() {
        notificationGenerator.notificationOccurred(.warning)
        notificationGenerator.prepare()
    }

    func successNotification() {
        notificationGenerator.notificationOccurred(.success)
        notificationGenerator.prepare()
    }
}
