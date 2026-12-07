import AVFoundation
import Foundation

/// Preset di risoluzione quadrata 1:1 per scatto Photo (docs/SPEC.md §3.5).
enum PhotoResolutionPreset: Int, CaseIterable, Identifiable, Sendable {
    case sq3024 = 3024
    case sq2048 = 2048
    case sq1080 = 1080
    case sq720 = 720
    case sq480 = 480

    var id: Int { rawValue }
    var sideLength: Int { rawValue }

    var displayLabel: String {
        "\(sideLength) x \(sideLength)"
    }

    static let defaultPreset: PhotoResolutionPreset = .sq3024
}

/// Preset di risoluzione quadrata 1:1 e framerate per registrazione Video (docs/SPEC.md §3.4).
enum VideoResolutionPreset: String, CaseIterable, Identifiable, Sendable {
    case p1080_60
    case p1080_30
    case p720_60
    case p720_30
    case p480_30

    var id: String { rawValue }

    var sideLength: Int {
        switch self {
        case .p1080_60, .p1080_30: return 1080
        case .p720_60, .p720_30: return 720
        case .p480_30: return 480
        }
    }

    var targetFPS: Int {
        switch self {
        case .p1080_60, .p720_60: return 60
        case .p1080_30, .p720_30, .p480_30: return 30
        }
    }

    var videoBitrate: Int {
        switch self {
        case .p1080_60: return 12_000_000
        case .p1080_30: return 8_000_000
        case .p720_60: return 6_000_000
        case .p720_30: return 4_500_000
        case .p480_30: return 2_500_000
        }
    }

    var audioBitrate: Int {
        switch self {
        case .p480_30: return 96_000
        default: return 128_000
        }
    }

    var h264ProfileLevel: String {
        switch self {
        case .p1080_60, .p1080_30, .p720_60:
            return AVVideoProfileLevelH264HighAutoLevel
        case .p720_30, .p480_30:
            return AVVideoProfileLevelH264MainAutoLevel
        }
    }

    var displayLabel: String {
        "\(sideLength) x \(sideLength) (\(targetFPS) fps)"
    }

    static let defaultPreset: VideoResolutionPreset = .p1080_60
}
