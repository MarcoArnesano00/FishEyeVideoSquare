import AVFoundation
import Foundation

/// Stato del flash (modalità Photo) e della torcia continua (modalità Video).
enum FlashMode: String, CaseIterable, Identifiable, Sendable {
    case auto
    case off
    case on

    var id: String { rawValue }

    var displayTitle: String {
        switch self {
        case .auto: return "Auto"
        case .off: return "Off"
        case .on: return "On"
        }
    }

    var avFlashMode: AVCaptureDevice.FlashMode {
        switch self {
        case .auto: return .auto
        case .off: return .off
        case .on: return .on
        }
    }

    var avTorchMode: AVCaptureDevice.TorchMode {
        switch self {
        case .auto: return .auto
        case .off: return .off
        case .on: return .on
        }
    }
}
