import AVFoundation
import CoreMedia
import CoreVideo
import Foundation

/// Gestore registrazione video 1:1 (`AVAssetWriter` + `AVAssetWriterInputPixelBufferAdaptor` + AAC Audio Sync).
/// Rispetta integralmente la Regola d'Oro Sync Audio/Video (Governance §3.3 & docs/SPEC.md §3.4).
final class VideoRecorder {
    private enum State {
        case idle
        case starting
        case recording
        case finishing
    }

    private let writerQueue = DispatchQueue(label: "com.fisheyevideo.writer", qos: .userInitiated)
    private var state: State = .idle

    private var assetWriter: AVAssetWriter?
    private var videoInput: AVAssetWriterInput?
    private var audioInput: AVAssetWriterInput?
    private var pixelBufferAdaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var fallbackPool: CVPixelBufferPool?

    private var outputURL: URL?
    private var hasStartedSession = false
    private var firstVideoPTS: CMTime = .invalid
    private var lastVideoPTS: CMTime = .invalid
    private var lastAudioPTS: CMTime = .invalid
    private var writtenVideoFrameCount: Int = 0
    private var audioEnabled: Bool = true

    /// Flag thread-safe letto da `cameraQueue` per sapere se inviare i frame al renderer offscreen.
    var isRecordingActive: Bool {
        writerQueue.sync {
            state == .recording
        }
    }

    /// Avvia una nuova registrazione MP4 quadrata 1:1 sul preset selezionato.
    func startRecording(
        preset: VideoResolutionPreset,
        actualFPS: Int,
        includeAudio: Bool,
        completion: @escaping (Bool) -> Void
    ) {
        writerQueue.async { [weak self] in
            guard let self = self else {
                completion(false)
                return
            }
            guard self.state == .idle else {
                completion(false)
                return
            }

            self.state = .starting
            self.hasStartedSession = false
            self.firstVideoPTS = .invalid
            self.lastVideoPTS = .invalid
            self.lastAudioPTS = .invalid
            self.writtenVideoFrameCount = 0
            self.audioEnabled = includeAudio

            let tempURL = Self.makeTemporaryMovieURL()
            try? FileManager.default.removeItem(at: tempURL)

            do {
                let writer = try AVAssetWriter(outputURL: tempURL, fileType: .mp4)
                writer.shouldOptimizeForNetworkUse = true

                let side = preset.sideLength
                let videoSettings: [String: Any] = [
                    AVVideoCodecKey: AVVideoCodecType.h264,
                    AVVideoWidthKey: side,
                    AVVideoHeightKey: side,
                    AVVideoCompressionPropertiesKey: [
                        AVVideoAverageBitRateKey: preset.videoBitrate,
                        AVVideoProfileLevelKey: preset.h264ProfileLevel,
                        AVVideoExpectedSourceFrameRateKey: max(actualFPS, 24),
                        AVVideoMaxKeyFrameIntervalKey: max(actualFPS, 24)
                    ]
                ]

                let vInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
                vInput.expectsMediaDataInRealTime = true

                // Buffer Pool zero-copy Metal + IOSurface (Governance §3.3)
                let sourceAttributes: [String: Any] = [
                    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                    kCVPixelBufferWidthKey as String: side,
                    kCVPixelBufferHeightKey as String: side,
                    kCVPixelBufferMetalCompatibilityKey as String: true,
                    kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any]
                ]
                let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                    assetWriterInput: vInput,
                    sourcePixelBufferAttributes: sourceAttributes
                )

                guard writer.canAdd(vInput) else {
                    self.resetInternalState()
                    completion(false)
                    return
                }
                writer.add(vInput)

                var aInput: AVAssetWriterInput?
                if includeAudio {
                    let audioSettings: [String: Any] = [
                        AVFormatIDKey: kAudioFormatMPEG4AAC,
                        AVSampleRateKey: 44_100.0,
                        AVNumberOfChannelsKey: 1,
                        AVEncoderBitRateKey: preset.audioBitrate
                    ]
                    let input = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
                    input.expectsMediaDataInRealTime = true
                    if writer.canAdd(input) {
                        writer.add(input)
                        aInput = input
                    }
                }

                guard writer.startWriting() else {
                    self.resetInternalState()
                    completion(false)
                    return
                }

                // Crea pool di riserva esplicito con MinimumBufferCount = 8 (>= 6)
                self.fallbackPool = Self.createMetalCompatiblePixelBufferPool(side: side, minBufferCount: 8)
                self.assetWriter = writer
                self.videoInput = vInput
                self.audioInput = aInput
                self.pixelBufferAdaptor = adaptor
                self.outputURL = tempURL
                self.state = .recording

                completion(true)
            } catch {
                self.resetInternalState()
                completion(false)
            }
        }
    }

    /// Preleva un `CVPixelBuffer` Metal/IOSurface dal pool dell'adaptor (o dal pool minimo 8 buffer).
    func dequeuePixelBuffer() -> CVPixelBuffer? {
        writerQueue.sync { [weak self] in
            guard let self = self, self.state == .recording else { return nil }
            guard let vInput = self.videoInput, vInput.isReadyForMoreMediaData else { return nil }

            let activePool = self.pixelBufferAdaptor?.pixelBufferPool ?? self.fallbackPool
            guard let pool = activePool else { return nil }

            var pixelBuffer: CVPixelBuffer?
            let auxAttributes: [String: Any] = [
                kCVPixelBufferPoolAllocationThresholdKey as String: 8
            ]
            let status = CVPixelBufferPoolCreatePixelBufferWithAuxAttributes(
                kCFAllocatorDefault,
                pool,
                auxAttributes as CFDictionary,
                &pixelBuffer
            )
            return (status == kCVReturnSuccess) ? pixelBuffer : nil
        }
    }

    /// Appende un `CVPixelBuffer` già renderizzato dalla GPU.
    /// Deve essere chiamato ESCLUSIVAMENTE da `MTLCommandBuffer.addCompletedHandler`!
    func appendRenderedPixelBuffer(_ pixelBuffer: CVPixelBuffer, presentationTime: CMTime) {
        writerQueue.async { [weak self] in
            guard let self = self,
                  self.state == .recording,
                  let writer = self.assetWriter,
                  writer.status == .writing,
                  let vInput = self.videoInput,
                  let adaptor = self.pixelBufferAdaptor else {
                return
            }

            guard presentationTime.isValid && presentationTime.isNumeric else { return }

            // Protezione timestamp strettamente crescenti
            if self.lastVideoPTS.isValid && presentationTime <= self.lastVideoPTS {
                return
            }

            // Regola d'Oro Sync: inizializza sessione sul PTS esatto del primo frame video
            if !self.hasStartedSession {
                writer.startSession(atSourceTime: presentationTime)
                self.firstVideoPTS = presentationTime
                self.hasStartedSession = true
            }

            guard vInput.isReadyForMoreMediaData else { return }

            if adaptor.append(pixelBuffer, withPresentationTime: presentationTime) {
                self.lastVideoPTS = presentationTime
                self.writtenVideoFrameCount += 1
            }
        }
    }

    /// Appende un `CMSampleBuffer` audio, scartando ogni sample precedente al primo video PTS.
    func appendAudioSampleBuffer(_ sampleBuffer: CMSampleBuffer) {
        writerQueue.async { [weak self] in
            guard let self = self,
                  self.state == .recording,
                  self.audioEnabled,
                  self.hasStartedSession,
                  let writer = self.assetWriter,
                  writer.status == .writing,
                  let aInput = self.audioInput,
                  aInput.isReadyForMoreMediaData else {
                return
            }

            let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
            guard pts.isValid && pts.isNumeric else { return }

            // Scarta buffer audio precedenti al primo video frame per prevenire frame neri iniziali
            if self.firstVideoPTS.isValid && pts < self.firstVideoPTS {
                return
            }
            if self.lastAudioPTS.isValid && pts <= self.lastAudioPTS {
                return
            }

            if aInput.append(sampleBuffer) {
                self.lastAudioPTS = pts
            }
        }
    }

    /// Finalizza in modo atomico e sicuro il file `.mp4` (gestisce anche stop rapidi < 0.5s e interruzioni).
    func stopRecording(completion: @escaping (URL?) -> Void) {
        writerQueue.async { [weak self] in
            guard let self = self else {
                completion(nil)
                return
            }

            guard self.state == .recording || self.state == .starting else {
                completion(nil)
                return
            }

            self.state = .finishing

            guard let writer = self.assetWriter, let fileURL = self.outputURL else {
                self.resetInternalState()
                completion(nil)
                return
            }

            // Se l'utente ha interrotto prima che venisse scritto almeno un frame video, annulla pulitamente
            if !self.hasStartedSession || self.writtenVideoFrameCount == 0 || writer.status != .writing {
                writer.cancelWriting()
                try? FileManager.default.removeItem(at: fileURL)
                self.resetInternalState()
                completion(nil)
                return
            }

            self.videoInput?.markAsFinished()
            self.audioInput?.markAsFinished()

            writer.finishWriting { [weak self] in
                guard let self = self else {
                    completion(nil)
                    return
                }
                self.writerQueue.async {
                    let success = (writer.status == .completed)
                    if !success {
                        try? FileManager.default.removeItem(at: fileURL)
                    }
                    self.resetInternalState()
                    completion(success ? fileURL : nil)
                }
            }
        }
    }

    // MARK: - Helpers

    private func resetInternalState() {
        assetWriter = nil
        videoInput = nil
        audioInput = nil
        pixelBufferAdaptor = nil
        fallbackPool = nil
        outputURL = nil
        hasStartedSession = false
        firstVideoPTS = .invalid
        lastVideoPTS = .invalid
        lastAudioPTS = .invalid
        writtenVideoFrameCount = 0
        state = .idle
    }

    private static func makeTemporaryMovieURL() -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        let filename = "Fisheye_\(formatter.string(from: Date())).mp4"
        return FileManager.default.temporaryDirectory.appendingPathComponent(filename)
    }

    private static func createMetalCompatiblePixelBufferPool(side: Int, minBufferCount: Int) -> CVPixelBufferPool? {
        let poolAttributes: [String: Any] = [
            kCVPixelBufferPoolMinimumBufferCountKey as String: max(minBufferCount, 6)
        ]
        let pixelBufferAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: side,
            kCVPixelBufferHeightKey as String: side,
            kCVPixelBufferMetalCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any]
        ]

        var pool: CVPixelBufferPool?
        let status = CVPixelBufferPoolCreate(
            kCFAllocatorDefault,
            poolAttributes as CFDictionary,
            pixelBufferAttributes as CFDictionary,
            &pool
        )
        return (status == kCVReturnSuccess) ? pool : nil
    }
}
