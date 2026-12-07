import AVFoundation
import CoreMedia
import CoreVideo
import Foundation
import UIKit

/// Gestore `AVCaptureSession` disaccoppiato su code seriali (`cameraQueue` + `audioQueue`).
/// Implementa selezione formato 60 fps con fallback automatico 30 fps, switch fronte/retro,
/// torcia/flash, tap-to-focus/exposure con mapping 1:1 -> sensore e pinch-to-zoom clampato.
final class CameraSessionManager: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureAudioDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()
    let orientationManager = CameraOrientationManager()
    let videoRecorder = VideoRecorder()

    private let renderer: MetalCameraRenderer
    private let photoPipeline: PhotoCapturePipeline

    /// Code seriali rigorosamente disaccoppiate (Governance §3.3).
    private let cameraQueue = DispatchQueue(label: "com.fisheyevideo.camera", qos: .userInteractive)
    private let audioQueue = DispatchQueue(label: "com.fisheyevideo.audio", qos: .userInitiated)

    private let videoDataOutput = AVCaptureVideoDataOutput()
    private let audioDataOutput = AVCaptureAudioDataOutput()
    private let photoOutput = AVCapturePhotoOutput()

    private var videoInput: AVCaptureDeviceInput?
    private var audioInput: AVCaptureDeviceInput?
    private var activeDevice: AVCaptureDevice?

    private var isConfigured = false
    private var currentPosition: AVCaptureDevice.Position = .back
    private var currentVideoPreset: VideoResolutionPreset = .defaultPreset
    private var currentCaptureMode: CaptureMode = .photo
    private var currentFlashMode: FlashMode = .auto
    private var activeFPS: Int = 60
    private var latestSourceAspect: CGFloat = 16.0 / 9.0
    private var isMicrophoneAuthorized = false

    /// Orientamento cattura bloccato all'avvio di ogni registrazione video per evitare flip a metà clip.
    private var lockedRecordingRotationSteps: UInt32 = 1
    private var lockedRecordingMirrored: Bool = false

    /// Callback verso il ViewModel (@MainActor) per stato hardware e interruzioni.
    var onHardwareStateChanged: ((_ isFrontCamera: Bool, _ isFlashAvailable: Bool, _ maxZoom: CGFloat, _ actualFPS: Int) -> Void)?
    var onSessionInterruptedDuringRecording: (() -> Void)?

    private var interruptionObservers: [NSObjectProtocol] = []

    init(renderer: MetalCameraRenderer) {
        self.renderer = renderer
        self.photoPipeline = PhotoCapturePipeline(renderer: renderer)
        super.init()

        orientationManager.onGeometryChanged = { [weak self] previewSteps, isFront in
            self?.renderer.updateCameraGeometry(previewRotationSteps: previewSteps, isMirrored: isFront)
        }

        registerInterruptionObservers()
    }

    deinit {
        for observer in interruptionObservers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    // MARK: - Ciclo di Vita Sessione

    func configureAndStart(
        videoPreset: VideoResolutionPreset,
        captureMode: CaptureMode,
        flashMode: FlashMode,
        microphoneAuthorized: Bool
    ) {
        cameraQueue.async { [weak self] in
            guard let self = self else { return }
            self.currentVideoPreset = videoPreset
            self.currentCaptureMode = captureMode
            self.currentFlashMode = flashMode
            self.isMicrophoneAuthorized = microphoneAuthorized

            if !self.isConfigured {
                self.setupAudioSession()
                self.configureSessionLocked()
            }

            if !self.session.isRunning {
                self.session.startRunning()
            }
            self.applyTorchForCurrentStateLocked()
        }
    }

    func stopSession() {
        cameraQueue.async { [weak self] in
            guard let self = self else { return }
            self.setTorchOffLocked()
            if self.session.isRunning {
                self.session.stopRunning()
            }
            self.renderer.flushTextureCache()
        }
    }

    func resumeSessionIfConfigured() {
        cameraQueue.async { [weak self] in
            guard let self = self, self.isConfigured else { return }
            self.setupAudioSession()
            if !self.session.isRunning {
                self.session.startRunning()
            }
            self.applyTorchForCurrentStateLocked()
        }
    }

    // MARK: - Controlli Fotocamera (Switch, Risoluzione, Flash/Torcia, Focus, Zoom)

    func switchCamera() {
        cameraQueue.async { [weak self] in
            guard let self = self else { return }
            guard !self.videoRecorder.isRecordingActive else { return }

            self.setTorchOffLocked()
            let nextPosition: AVCaptureDevice.Position = (self.currentPosition == .back) ? .front : .back
            guard let newDevice = Self.preferredCamera(for: nextPosition) else { return }

            self.session.beginConfiguration()
            if let existing = self.videoInput {
                self.session.removeInput(existing)
            }

            if let newInput = try? AVCaptureDeviceInput(device: newDevice),
               self.session.canAddInput(newInput) {
                self.session.addInput(newInput)
                self.videoInput = newInput
                self.activeDevice = newDevice
                self.currentPosition = nextPosition
                self.configureBestFormatLocked(for: newDevice, preset: self.currentVideoPreset)
                self.resetZoomLocked(on: newDevice)
                self.orientationManager.attach(to: newDevice)
            } else if let existing = self.videoInput, self.session.canAddInput(existing) {
                self.session.addInput(existing)
            }
            self.session.commitConfiguration()

            self.applyTorchForCurrentStateLocked()
            self.notifyHardwareStateLocked()
        }
    }

    func updateVideoPreset(_ preset: VideoResolutionPreset) {
        cameraQueue.async { [weak self] in
            guard let self = self else { return }
            self.currentVideoPreset = preset
            guard !self.videoRecorder.isRecordingActive, let device = self.activeDevice else { return }

            self.session.beginConfiguration()
            self.configureBestFormatLocked(for: device, preset: preset)
            self.session.commitConfiguration()
            self.notifyHardwareStateLocked()
        }
    }

    func updateCaptureMode(_ mode: CaptureMode) {
        cameraQueue.async { [weak self] in
            guard let self = self else { return }
            self.currentCaptureMode = mode
            self.applyTorchForCurrentStateLocked()
        }
    }

    func updateFlashMode(_ mode: FlashMode) {
        cameraQueue.async { [weak self] in
            guard let self = self else { return }
            self.currentFlashMode = mode
            self.applyTorchForCurrentStateLocked()
        }
    }

    /// Imposta autofocus e auto-esposizione convertendo il punto toccato nel mirino 1:1 in coordinate sensore.
    func focusAndExpose(atSquareNormalizedPoint point: CGPoint) {
        cameraQueue.async { [weak self] in
            guard let self = self, let device = self.activeDevice else { return }

            let sensorPoint = self.mapSquarePointToSensorPoint(
                point,
                rotationSteps: self.orientationManager.currentPreviewRotationSteps,
                isMirrored: (self.currentPosition == .front),
                sourceAspect: self.latestSourceAspect
            )

            do {
                try device.lockForConfiguration()
                if device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = sensorPoint
                    if device.isFocusModeSupported(.autoFocus) {
                        device.focusMode = .autoFocus
                    } else if device.isFocusModeSupported(.continuousAutoFocus) {
                        device.focusMode = .continuousAutoFocus
                    }
                }
                if device.isExposurePointOfInterestSupported {
                    device.exposurePointOfInterest = sensorPoint
                    if device.isExposureModeSupported(.autoExpose) {
                        device.exposureMode = .autoExpose
                    } else if device.isExposureModeSupported(.continuousAutoExposure) {
                        device.exposureMode = .continuousAutoExposure
                    }
                }
                device.isSubjectAreaChangeMonitoringEnabled = true
                device.unlockForConfiguration()
            } catch {
                // Errore hardware transitorio ignorato in sicurezza
            }
        }
    }

    /// Applica zoom fluido clampato tra `1.0x` e `min(8.0, videoMaxZoomFactor)`.
    func setZoomFactor(_ requestedZoom: CGFloat) {
        cameraQueue.async { [weak self] in
            guard let self = self, let device = self.activeDevice else { return }
            let upperBound = min(8.0, device.activeFormat.videoMaxZoomFactor)
            let clamped = min(max(requestedZoom, 1.0), max(upperBound, 1.0))
            do {
                try device.lockForConfiguration()
                device.videoZoomFactor = clamped
                device.unlockForConfiguration()
            } catch {
                // Ignorato in sicurezza
            }
        }
    }

    // MARK: - Cattura Foto & Registrazione Video

    func captureStandalonePhoto(
        resolution: PhotoResolutionPreset,
        completion: @escaping (Data?) -> Void
    ) {
        cameraQueue.async { [weak self] in
            guard let self = self else {
                completion(nil)
                return
            }
            let isFlashAvail = (self.activeDevice?.hasFlash ?? false) && (self.currentPosition == .back)
            let captureSteps = self.orientationManager.currentCaptureRotationSteps
            let isMirrored = (self.currentPosition == .front)

            self.photoPipeline.captureStandalonePhoto(
                photoOutput: self.photoOutput,
                flashMode: self.currentFlashMode,
                isFlashAvailable: isFlashAvail,
                resolution: resolution,
                captureRotationSteps: captureSteps,
                isMirrored: isMirrored,
                completion: completion
            )
        }
    }

    func captureInRecordingPhoto(completion: @escaping (Data?) -> Void) {
        photoPipeline.captureInRecordingPhoto(completion: completion)
    }

    func startVideoRecording(
        preset: VideoResolutionPreset,
        completion: @escaping (Bool) -> Void
    ) {
        cameraQueue.async { [weak self] in
            guard let self = self else {
                completion(false)
                return
            }
            self.lockedRecordingRotationSteps = self.orientationManager.currentCaptureRotationSteps
            self.lockedRecordingMirrored = (self.currentPosition == .front)
            self.applyTorchForCurrentStateLocked()

            self.videoRecorder.startRecording(
                preset: preset,
                actualFPS: self.activeFPS,
                includeAudio: self.isMicrophoneAuthorized && (self.audioInput != nil),
                completion: completion
            )
        }
    }

    func stopVideoRecording(completion: @escaping (URL?) -> Void) {
        videoRecorder.stopRecording(completion: completion)
    }

    // MARK: - Configurazione Interna Sessione & Lock 60 fps

    private func configureSessionLocked() {
        session.beginConfiguration()
        session.sessionPreset = .inputPriority

        // Input Video (Camera Posteriore Wide default)
        guard let camera = Self.preferredCamera(for: currentPosition),
              let vInput = try? AVCaptureDeviceInput(device: camera),
              session.canAddInput(vInput) else {
            session.commitConfiguration()
            return
        }
        session.addInput(vInput)
        self.videoInput = vInput
        self.activeDevice = camera

        // Output Video: 420YpCbCr8BiPlanarFullRange (Apple TN3121 zero-copy preferito)
        videoDataOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        ]
        videoDataOutput.alwaysDiscardsLateVideoFrames = true
        videoDataOutput.setSampleBufferDelegate(self, queue: cameraQueue)
        if session.canAddOutput(videoDataOutput) {
            session.addOutput(videoDataOutput)
        }

        // Output Foto ad alta risoluzione (iOS 16+ usa maxPhotoDimensions)
        if session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
        }

        // Input & Output Audio (solo se permesso microfono concesso; altrimenti video muto non bloccante)
        if isMicrophoneAuthorized,
           let mic = AVCaptureDevice.default(for: .audio),
           let aInput = try? AVCaptureDeviceInput(device: mic),
           session.canAddInput(aInput) {
            session.addInput(aInput)
            self.audioInput = aInput

            audioDataOutput.setSampleBufferDelegate(self, queue: audioQueue)
            if session.canAddOutput(audioDataOutput) {
                session.addOutput(audioDataOutput)
            }
        }

        // Selezione esplicita formato 60 fps (con fallback sicuro 30 fps)
        configureBestFormatLocked(for: camera, preset: currentVideoPreset)
        orientationManager.attach(to: camera)

        session.commitConfiguration()
        isConfigured = true
        notifyHardwareStateLocked()
    }

    /// Seleziona un `activeFormat` `420f` che supporti `targetFPS` (60 fps) alla risoluzione minima adeguata,
    /// con fallback automatico e trasparente a 30 fps se il sensore non supporta 60 fps.
    private func configureBestFormatLocked(for device: AVCaptureDevice, preset: VideoResolutionPreset) {
        let minShortSide = Int32(min(max(preset.sideLength, 720), 1080))
        let desiredFPS = Double(preset.targetFPS)

        let formats = device.formats.filter { format in
            let subType = CMFormatDescriptionGetMediaSubType(format.formatDescription)
            guard subType == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange else { return false }
            let dims = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            return min(dims.width, dims.height) >= minShortSide
        }

        // Prima scelta: formato che supporta esattamente desiredFPS (es. 60 fps) con dimensioni più vicine a minShortSide
        let matchingFPSFormats = formats.filter { format in
            format.videoSupportedFrameRateRanges.contains { $0.maxFrameRate >= desiredFPS }
        }

        let selectedFormat: AVCaptureDevice.Format?
        let resolvedFPS: Int

        if let best60 = matchingFPSFormats.min(by: { lhs, rhs in
            let lDim = CMVideoFormatDescriptionGetDimensions(lhs.formatDescription)
            let rDim = CMVideoFormatDescriptionGetDimensions(rhs.formatDescription)
            return (Int64(lDim.width) * Int64(lDim.height)) < (Int64(rDim.width) * Int64(rDim.height))
        }) {
            selectedFormat = best60
            resolvedFPS = preset.targetFPS
        } else {
            // Fallback automatico a 30 fps (es. camera frontale o hardware senza 60fps)
            let fallback30 = formats.filter { format in
                format.videoSupportedFrameRateRanges.contains { $0.maxFrameRate >= 30.0 }
            }
            selectedFormat = fallback30.min(by: { lhs, rhs in
                let lDim = CMVideoFormatDescriptionGetDimensions(lhs.formatDescription)
                let rDim = CMVideoFormatDescriptionGetDimensions(rhs.formatDescription)
                return (Int64(lDim.width) * Int64(lDim.height)) < (Int64(rDim.width) * Int64(rDim.height))
            })
            resolvedFPS = 30
        }

        guard let targetFormat = selectedFormat else {
            activeFPS = 30
            return
        }

        do {
            try device.lockForConfiguration()
            device.activeFormat = targetFormat

            let frameDuration = CMTime(value: 1, timescale: CMTimeScale(resolvedFPS))
            if targetFormat.videoSupportedFrameRateRanges.contains(where: {
                $0.minFrameDuration <= frameDuration && frameDuration <= $0.maxFrameDuration
            }) {
                device.activeVideoMinFrameDuration = frameDuration
                device.activeVideoMaxFrameDuration = frameDuration
            }

            if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
            }
            if device.isExposureModeSupported(.continuousAutoExposure) {
                device.exposureMode = .continuousAutoExposure
            }
            device.unlockForConfiguration()
            if let maxDim = targetFormat.supportedMaxPhotoDimensions.max(by: {
                (Int64($0.width) * Int64($0.height)) < (Int64($1.width) * Int64($1.height))
            }) {
                photoOutput.maxPhotoDimensions = maxDim
            }
            activeFPS = resolvedFPS
        } catch {
            activeFPS = 30
        }
    }

    private func applyTorchForCurrentStateLocked() {
        guard let device = activeDevice, device.hasTorch, device.isTorchAvailable else { return }

        // Torcia attiva solo su camera posteriore e in modalità Video (in Photo si usa il flash allo scatto)
        let targetTorch: AVCaptureDevice.TorchMode
        if currentPosition == .back && currentCaptureMode == .video {
            targetTorch = currentFlashMode.avTorchMode
        } else {
            targetTorch = .off
        }

        guard device.isTorchModeSupported(targetTorch), device.torchMode != targetTorch else { return }
        do {
            try device.lockForConfiguration()
            device.torchMode = targetTorch
            device.unlockForConfiguration()
        } catch {
            // Ignorato in sicurezza
        }
    }

    private func setTorchOffLocked() {
        guard let device = activeDevice, device.hasTorch, device.torchMode != .off else { return }
        do {
            try device.lockForConfiguration()
            device.torchMode = .off
            device.unlockForConfiguration()
        } catch {
            // Ignorato in sicurezza
        }
    }

    private func resetZoomLocked(on device: AVCaptureDevice) {
        do {
            try device.lockForConfiguration()
            device.videoZoomFactor = 1.0
            device.unlockForConfiguration()
        } catch {
            // Ignorato in sicurezza
        }
    }

    private func notifyHardwareStateLocked() {
        let isFront = (currentPosition == .front)
        let hasFlash = !isFront && ((activeDevice?.hasFlash ?? false) || (activeDevice?.hasTorch ?? false))
        let maxZoom = min(8.0, activeDevice?.activeFormat.videoMaxZoomFactor ?? 1.0)
        let fps = activeFPS
        DispatchQueue.main.async { [weak self] in
            self?.onHardwareStateChanged?(isFront, hasFlash, max(maxZoom, 1.0), fps)
        }
    }

    private func setupAudioSession() {
        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(
                .playAndRecord,
                mode: .videoRecording,
                options: [.defaultToSpeaker, .allowBluetooth]
            )
            try audioSession.setActive(true)
        } catch {
            // Non blocca la fotocamera se l'audio session è temporaneamente occupata
        }
    }

    private func registerInterruptionObservers() {
        let nc = NotificationCenter.default
        let sessionInt = nc.addObserver(
            forName: AVCaptureSession.wasInterruptedNotification,
            object: session,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            if self.videoRecorder.isRecordingActive {
                self.onSessionInterruptedDuringRecording?()
            }
        }
        let audioInt = nc.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self = self,
                  let typeValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeValue),
                  type == .began else { return }
            if self.videoRecorder.isRecordingActive {
                self.onSessionInterruptedDuringRecording?()
            }
        }
        let areaChange = nc.addObserver(
            forName: AVCaptureDevice.subjectAreaDidChangeNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.cameraQueue.async { [weak self] in
                guard let device = self?.activeDevice else { return }
                do {
                    try device.lockForConfiguration()
                    if device.isFocusModeSupported(.continuousAutoFocus) {
                        device.focusMode = .continuousAutoFocus
                    }
                    if device.isExposureModeSupported(.continuousAutoExposure) {
                        device.exposureMode = .continuousAutoExposure
                    }
                    device.unlockForConfiguration()
                } catch {}
            }
        }
        interruptionObservers = [sessionInt, audioInt, areaChange]
    }

    /// Converte esattamente il punto toccato nel mirino quadrato 1:1 in coordinate sensore `AVCaptureDevice`.
    private func mapSquarePointToSensorPoint(
        _ point: CGPoint,
        rotationSteps: UInt32,
        isMirrored: Bool,
        sourceAspect: CGFloat
    ) -> CGPoint {
        var ux = min(max(point.x, 0.0), 1.0)
        let uy = min(max(point.y, 0.0), 1.0)

        if isMirrored {
            ux = 1.0 - ux
        }

        let rawSq: CGPoint
        switch rotationSteps % 4 {
        case 1:
            rawSq = CGPoint(x: uy, y: 1.0 - ux)
        case 2:
            rawSq = CGPoint(x: 1.0 - ux, y: 1.0 - uy)
        case 3:
            rawSq = CGPoint(x: 1.0 - uy, y: ux)
        default:
            rawSq = CGPoint(x: ux, y: uy)
        }

        let aspect = max(sourceAspect, 0.01)
        var sensorX = rawSq.x
        var sensorY = rawSq.y
        if aspect > 1.0 {
            sensorX = (rawSq.x - 0.5) / aspect + 0.5
        } else if aspect < 1.0 {
            sensorY = (rawSq.y - 0.5) * aspect + 0.5
        }
        return CGPoint(
            x: min(max(sensorX, 0.0), 1.0),
            y: min(max(sensorY, 0.0), 1.0)
        )
    }

    private static func preferredCamera(for position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        if let wide = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position) {
            return wide
        }
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .builtInTrueDepthCamera],
            mediaType: .video,
            position: position
        )
        return discovery.devices.first
    }

    // MARK: - AVCaptureVideoDataOutputSampleBufferDelegate & AudioDelegate

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        if output === videoDataOutput {
            guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
            let w = CGFloat(CVPixelBufferGetWidth(pixelBuffer))
            let h = CGFloat(max(CVPixelBufferGetHeight(pixelBuffer), 1))
            latestSourceAspect = w / h

            // 1. Alimenta sempre la preview live Metal 60fps (zero copie CPU)
            renderer.ingestCameraFrame(pixelBuffer)

            // 2. Se la registrazione è attiva, renderizza anche il frame offscreen 1:1 con il PTS hardware originale
            if videoRecorder.isRecordingActive {
                let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
                renderer.renderOffscreenVideoFrame(
                    cameraPixelBuffer: pixelBuffer,
                    presentationTime: pts,
                    captureRotationSteps: lockedRecordingRotationSteps,
                    isMirrored: lockedRecordingMirrored,
                    recorder: videoRecorder
                )
            }
        } else if output === audioDataOutput {
            if videoRecorder.isRecordingActive {
                videoRecorder.appendAudioSampleBuffer(sampleBuffer)
            }
        }
    }
}
