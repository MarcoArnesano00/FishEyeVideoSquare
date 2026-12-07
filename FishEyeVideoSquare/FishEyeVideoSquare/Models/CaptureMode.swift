import Foundation

/// Modalità di cattura principale della fotocamera.
enum CaptureMode: String, CaseIterable, Identifiable, Sendable {
    case photo
    case video

    var id: String { rawValue }

    /// Etichetta UI originale esatta.
    var displayTitle: String {
        switch self {
        case .photo: return "Photo"
        case .video: return "Video"
        }
    }
}
