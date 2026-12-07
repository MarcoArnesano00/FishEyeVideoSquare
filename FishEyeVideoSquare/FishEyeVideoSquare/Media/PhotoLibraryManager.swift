import AVFoundation
import Foundation
import Photos
import UIKit

/// Gestore completo `PHPhotoLibrary` con album dedicato `"FishEyeVideo Square"`, salvataggio atomico,
/// gestione autorizzazioni (`.authorized`, `.limited`, `.denied`, `.restricted`), fetch, delete ed export per Share.
final class PhotoLibraryManager: ObservableObject {
    static let shared = PhotoLibraryManager()
    static let albumTitle = "FishEyeVideo Square"

    @Published private(set) var authorizationStatus: PHAuthorizationStatus
    @Published private(set) var latestThumbnail: UIImage?
    @Published private(set) var mediaItems: [MediaItem] = []

    private let imageManager = PHCachingImageManager()

    private init() {
        self.authorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    }

    /// Richiede autorizzazione `.readWrite` (per salvataggio + galleria interna).
    @MainActor
    func requestReadWriteAuthorization() async -> PHAuthorizationStatus {
        let current = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if current == .notDetermined {
            let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            authorizationStatus = status
            return status
        }
        authorizationStatus = current
        return current
    }

    /// Verifica o richiede almeno `.addOnly` prima di scrivere foto o video (Governance §3.4).
    func ensureAddAuthorization() async -> PHAuthorizationStatus {
        let addStatus = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if addStatus == .notDetermined {
            let granted = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            await MainActor.run {
                self.authorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
            }
            return granted
        }
        return addStatus
    }

    var canSaveMedia: Bool {
        let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        return status == .authorized || status == .limited
    }

    var canBrowseGallery: Bool {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        return status == .authorized || status == .limited
    }

    // MARK: - Salvataggio Atomico Foto & Video

    /// Salva una foto JPEG nel Rullino (e nell'album `"FishEyeVideo Square"` se autorizzato) con nome `Fisheye_YYYYMMDD_HHmmss.jpg`.
    func savePhotoJPEG(_ jpegData: Data) async -> Bool {
        let status = await ensureAddAuthorization()
        guard status == .authorized || status == .limited else { return false }

        let filename = Self.makeFilename(ext: "jpg")
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        do {
            try jpegData.write(to: tempURL, options: .atomic)
        } catch {
            return false
        }

        defer { try? FileManager.default.removeItem(at: tempURL) }

        let album = await fetchOrCreateAppAlbumIfPermitted()
        let saved = await performAssetSave(fileURL: tempURL, filename: filename, resourceType: .photo, album: album)
        if saved {
            await refreshGalleryAndThumbnail()
        }
        return saved
    }

    /// Salva un video MP4 nel Rullino (e nell'album `"FishEyeVideo Square"` se autorizzato) e rimuove il file temporaneo.
    func saveVideoFile(at fileURL: URL) async -> Bool {
        let status = await ensureAddAuthorization()
        guard status == .authorized || status == .limited else {
            try? FileManager.default.removeItem(at: fileURL)
            return false
        }

        defer { try? FileManager.default.removeItem(at: fileURL) }

        let filename = fileURL.lastPathComponent
        let album = await fetchOrCreateAppAlbumIfPermitted()
        let saved = await performAssetSave(fileURL: fileURL, filename: filename, resourceType: .video, album: album)
        if saved {
            await refreshGalleryAndThumbnail()
        }
        return saved
    }

    private func performAssetSave(
        fileURL: URL,
        filename: String,
        resourceType: PHAssetResourceType,
        album: PHAssetCollection?
    ) async -> Bool {
        await withCheckedContinuation { continuation in
            PHPhotoLibrary.shared().performChanges({
                let options = PHAssetResourceCreationOptions()
                options.originalFilename = filename
                let creationRequest = PHAssetCreationRequest.forAsset()
                creationRequest.addResource(with: resourceType, fileURL: fileURL, options: options)

                if let album = album,
                   let placeholder = creationRequest.placeholderForCreatedAsset,
                   let albumChangeRequest = PHAssetCollectionChangeRequest(for: album) {
                    albumChangeRequest.addAssets([placeholder] as NSArray)
                }
            }, completionHandler: { success, _ in
                continuation.resume(returning: success)
            })
        }
    }

    private func fetchOrCreateAppAlbumIfPermitted() async -> PHAssetCollection? {
        guard PHPhotoLibrary.authorizationStatus(for: .readWrite) == .authorized else {
            return nil
        }

        if let existing = findAppAlbum() {
            return existing
        }

        var createdIdentifier: String?
        let created = await withCheckedContinuation { continuation in
            PHPhotoLibrary.shared().performChanges({
                let req = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: Self.albumTitle)
                createdIdentifier = req.placeholderForCreatedAssetCollection.localIdentifier
            }, completionHandler: { success, _ in
                continuation.resume(returning: success)
            })
        }

        if created, let id = createdIdentifier {
            return PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [id], options: nil).firstObject
        }
        return findAppAlbum()
    }

    private func findAppAlbum() -> PHAssetCollection? {
        let fetchOptions = PHFetchOptions()
        fetchOptions.predicate = NSPredicate(format: "title = %@", Self.albumTitle)
        return PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: fetchOptions).firstObject
    }

    // MARK: - Caricamento Galleria Interna & Miniature

    @MainActor
    func refreshGalleryAndThumbnail() async {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        authorizationStatus = status

        guard status == .authorized || status == .limited else {
            mediaItems = []
            latestThumbnail = nil
            return
        }

        let items = await Task.detached(priority: .userInitiated) { [weak self] () -> [MediaItem] in
            guard let self = self else { return [] }
            let fetchOptions = PHFetchOptions()
            fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            fetchOptions.predicate = NSPredicate(
                format: "mediaType == %d || mediaType == %d",
                PHAssetMediaType.image.rawValue,
                PHAssetMediaType.video.rawValue
            )

            let assetsResult: PHFetchResult<PHAsset>
            if status == .authorized, let album = self.findAppAlbum() {
                let albumAssets = PHAsset.fetchAssets(in: album, options: fetchOptions)
                if albumAssets.count > 0 {
                    assetsResult = albumAssets
                } else {
                    assetsResult = PHAsset.fetchAssets(with: fetchOptions)
                }
            } else {
                assetsResult = PHAsset.fetchAssets(with: fetchOptions)
            }

            var loaded: [MediaItem] = []
            loaded.reserveCapacity(min(assetsResult.count, 300))
            assetsResult.enumerateObjects { asset, idx, stop in
                loaded.append(MediaItem(asset: asset))
                if idx >= 299 {
                    stop.pointee = true
                }
            }
            return loaded
        }.value

        mediaItems = items

        if let first = items.first {
            let thumb = await loadThumbnail(for: first.asset, targetSize: CGSize(width: 140, height: 140))
            latestThumbnail = thumb
        } else {
            latestThumbnail = nil
        }
    }

    func loadThumbnail(for asset: PHAsset, targetSize: CGSize) async -> UIImage? {
        await withCheckedContinuation { continuation in
            let options = PHImageRequestOptions()
            options.deliveryMode = .highQualityFormat
            options.resizeMode = .fast
            options.isNetworkAccessAllowed = true
            options.isSynchronous = false

            let resumeLock = NSLock()
            var resumed = false
            imageManager.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFill,
                options: options
            ) { image, info in
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                let isCancelled = (info?[PHImageCancelledKey] as? Bool) ?? false
                let hasError = info?[PHImageErrorKey] != nil
                guard !isDegraded || isCancelled || hasError else { return }

                resumeLock.lock()
                let shouldResume = !resumed
                resumed = true
                resumeLock.unlock()

                if shouldResume {
                    continuation.resume(returning: image)
                }
            }
        }
    }

    func loadFullImage(for asset: PHAsset) async -> UIImage? {
        await withCheckedContinuation { continuation in
            let options = PHImageRequestOptions()
            options.deliveryMode = .highQualityFormat
            options.isNetworkAccessAllowed = true
            options.isSynchronous = false

            let resumeLock = NSLock()
            var resumed = false
            imageManager.requestImage(
                for: asset,
                targetSize: CGSize(width: 2048, height: 2048),
                contentMode: .aspectFit,
                options: options
            ) { image, info in
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                let isCancelled = (info?[PHImageCancelledKey] as? Bool) ?? false
                let hasError = info?[PHImageErrorKey] != nil
                guard !isDegraded || isCancelled || hasError else { return }

                resumeLock.lock()
                let shouldResume = !resumed
                resumed = true
                resumeLock.unlock()

                if shouldResume {
                    continuation.resume(returning: image)
                }
            }
        }
    }

    func loadPlayerItem(for asset: PHAsset) async -> AVPlayerItem? {
        await withCheckedContinuation { continuation in
            let options = PHVideoRequestOptions()
            options.deliveryMode = .automatic
            options.isNetworkAccessAllowed = true

            imageManager.requestPlayerItem(forVideo: asset, options: options) { playerItem, _ in
                continuation.resume(returning: playerItem)
            }
        }
    }

    // MARK: - Eliminazione & Export Share

    func deleteItems(_ items: [MediaItem]) async -> Bool {
        let assets = items.map(\.asset)
        guard !assets.isEmpty else { return false }

        let deleted = await withCheckedContinuation { continuation in
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.deleteAssets(assets as NSArray)
            }, completionHandler: { success, _ in
                continuation.resume(returning: success)
            })
        }

        if deleted {
            await refreshGalleryAndThumbnail()
        }
        return deleted
    }

    /// Esporta uno o più media come oggetti condivisibili da `UIActivityViewController` (URL video o UIImage).
    func exportShareItems(for items: [MediaItem]) async -> [Any] {
        var shareables: [Any] = []
        for item in items {
            if item.isVideo {
                if let url = await exportVideoTempURL(for: item.asset, filename: item.displayFilename) {
                    shareables.append(url)
                }
            } else {
                if let img = await loadFullImage(for: item.asset) {
                    shareables.append(img)
                }
            }
        }
        return shareables
    }

    private func exportVideoTempURL(for asset: PHAsset, filename: String) async -> URL? {
        guard let resource = PHAssetResource.assetResources(for: asset).first(where: { $0.type == .video })
                ?? PHAssetResource.assetResources(for: asset).first else {
            return nil
        }

        let safeName = filename.hasSuffix(".mp4") || filename.hasSuffix(".mov") ? filename : "\(filename).mp4"
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("share_\(UUID().uuidString)_\(safeName)")
        try? FileManager.default.removeItem(at: tempURL)

        let options = PHAssetResourceRequestOptions()
        options.isNetworkAccessAllowed = true

        return await withCheckedContinuation { continuation in
            PHAssetResourceManager.default().writeData(for: resource, toFile: tempURL, options: options) { error in
                if error == nil {
                    continuation.resume(returning: tempURL)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private static func makeFilename(ext: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        return "Fisheye_\(formatter.string(from: Date())).\(ext)"
    }
}
