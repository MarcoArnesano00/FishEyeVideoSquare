import Foundation
import Photos

/// Modello rappresentante un media salvato nella libreria fotografica e mostrato nella Galleria Interna.
struct MediaItem: Identifiable, Hashable {
    let id: String
    let asset: PHAsset
    let isVideo: Bool
    let duration: TimeInterval
    let creationDate: Date
    let pixelWidth: Int
    let pixelHeight: Int

    init(asset: PHAsset) {
        self.id = asset.localIdentifier
        self.asset = asset
        self.isVideo = asset.mediaType == .video
        self.duration = asset.duration
        self.creationDate = asset.creationDate ?? Date()
        self.pixelWidth = asset.pixelWidth
        self.pixelHeight = asset.pixelHeight
    }

    /// Durata formattata identica allo screenshot 24 (`0:00:22`).
    var formattedDuration: String {
        let totalSeconds = max(0, Int(duration.rounded(.down)))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        return String(format: "%d:%02d:%02d", hours, minutes, seconds)
    }

    /// Nome file coerente con lo screenshot 21 (`Fisheye_YYYYMMDD_HHmmss.jpg` / `.mp4`).
    var displayFilename: String {
        let resources = PHAssetResource.assetResources(for: asset)
        if let originalName = resources.first?.originalFilename, !originalName.isEmpty {
            return originalName
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        let stamp = formatter.string(from: creationDate)
        let ext = isVideo ? "mp4" : "jpg"
        return "Fisheye_\(stamp).\(ext)"
    }

    /// Riga metadati compatta per il dialog Path (es. `1080 × 1080 • Photo`).
    var dimensionsSummary: String {
        let kind = isVideo ? "Video (\(formattedDuration))" : "Photo"
        return "\(pixelWidth) × \(pixelHeight) • \(kind)"
    }

    static func == (lhs: MediaItem, rhs: MediaItem) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
