import AVFoundation
import CoreVideo
import Foundation
import UIKit

/// Gestisce lo scatto foto alta risoluzione (`AVCapturePhotoOutput` -> Metal), lo scatto istantaneo
/// durante la registrazione video (0 drop frame) e la normalizzazione EXIF delle foto importate da `PhotosPicker`.
final class PhotoCapturePipeline: NSObject, AVCapturePhotoCaptureDelegate {
    private struct PendingCapture {
        let sideLength: Int
        let rotationSteps: UInt32
        let isMirrored: Bool
        let completion: (Data?) -> Void
    }

    private let renderer: MetalCameraRenderer
    private let lock = NSLock()
    private var pendingCaptures: [Int64: PendingCapture] = [:]

    init(renderer: MetalCameraRenderer) {
        self.renderer = renderer
        super.init()
    }

    /// Cattura una foto quadrata 1:1 ad alta risoluzione con flash hardware (quando necessario)
    /// passando il `CVPixelBuffer` grezzo del sensore nello stesso shader Metal della preview.
    func captureStandalonePhoto(
        photoOutput: AVCapturePhotoOutput,
        flashMode: FlashMode,
        isFlashAvailable: Bool,
        resolution: PhotoResolutionPreset,
        captureRotationSteps: UInt32,
        isMirrored: Bool,
        completion: @escaping (Data?) -> Void
    ) {
        // Se la risoluzione richiesta è <= 1080 e il flash è spento, usa snapshot istantaneo zero-shutter-lag
        if resolution.sideLength <= 1080 && (flashMode == .off || !isFlashAvailable) {
            renderer.captureLatestLiveFrameJPEG(
                sideLength: resolution.sideLength,
                rotationSteps: captureRotationSteps,
                isMirrored: isMirrored,
                completion: completion
            )
            return
        }

        // Usa AVCapturePhotoOutput per alta risoluzione (2048/3024) e/o flash hardware reale
        let pixelFormat: OSType
        if photoOutput.availablePhotoPixelFormatTypes.contains(kCVPixelFormatType_420YpCbCr8BiPlanarFullRange) {
            pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        } else if photoOutput.availablePhotoPixelFormatTypes.contains(kCVPixelFormatType_32BGRA) {
            pixelFormat = kCVPixelFormatType_32BGRA
        } else {
            // Fallback sicuro su frame Metal corrente
            renderer.captureLatestLiveFrameJPEG(
                sideLength: resolution.sideLength,
                rotationSteps: captureRotationSteps,
                isMirrored: isMirrored,
                completion: completion
            )
            return
        }

        let settings = AVCapturePhotoSettings(format: [
            kCVPixelBufferPixelFormatTypeKey as String: pixelFormat
        ])

        if isFlashAvailable && photoOutput.supportedFlashModes.contains(flashMode.avFlashMode) {
            settings.flashMode = flashMode.avFlashMode
        } else {
            settings.flashMode = .off
        }

        lock.lock()
        pendingCaptures[settings.uniqueID] = PendingCapture(
            sideLength: resolution.sideLength,
            rotationSteps: captureRotationSteps,
            isMirrored: isMirrored,
            completion: completion
        )
        lock.unlock()

        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    /// Cattura un fermo immagine 1:1 istantaneo DURANTE la registrazione video senza interrompere `AVAssetWriter`.
    func captureInRecordingPhoto(completion: @escaping (Data?) -> Void) {
        renderer.requestInRecordingPhotoSnapshot(completion: completion)
    }

    // MARK: - AVCapturePhotoCaptureDelegate

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        lock.lock()
        let pending = pendingCaptures.removeValue(forKey: photo.resolvedSettings.uniqueID)
        lock.unlock()

        guard let request = pending else { return }

        guard error == nil, let pixelBuffer = photo.pixelBuffer else {
            // Fallback sicuro sul frame live Metal in caso di errore hardware
            renderer.captureLatestLiveFrameJPEG(
                sideLength: request.sideLength,
                rotationSteps: request.rotationSteps,
                isMirrored: request.isMirrored,
                completion: request.completion
            )
            return
        }

        renderer.renderStillPhotoJPEG(
            from: pixelBuffer,
            sideLength: request.sideLength,
            rotationSteps: request.rotationSteps,
            isMirrored: request.isMirrored,
            completion: request.completion
        )
    }

    // MARK: - Normalizzazione Orientamento EXIF per Foto Importate (Governance §3.4 & docs/SPEC.md §3.5)

    /// Decodifica una foto importata da `PhotosPicker` (`Data`), normalizza obbligatoriamente `UIImage.imageOrientation`
    /// a `.up` e limita il lato lungo a `maxDimension` (default `3024 px`) per proteggere la VRAM su scatti 48 MP.
    static func normalizeImportedImage(from data: Data, maxDimension: CGFloat = 3024.0) -> UIImage? {
        guard let rawImage = UIImage(data: data) else { return nil }

        let origSize = rawImage.size
        guard origSize.width > 0 && origSize.height > 0 else { return nil }

        let longestSide = max(origSize.width, origSize.height)
        let scaleFactor = (longestSide > maxDimension) ? (maxDimension / longestSide) : 1.0
        let targetSize = CGSize(
            width: max(1, (origSize.width * scaleFactor).rounded()),
            height: max(1, (origSize.height * scaleFactor).rounded())
        )

        // Se già .up e entro il limite pixel, evita lavoro superfluo verificando cgImage valido
        if rawImage.imageOrientation == .up && scaleFactor >= 0.999 && rawImage.cgImage != nil {
            return rawImage
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let imageRenderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return imageRenderer.image { _ in
            rawImage.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}
