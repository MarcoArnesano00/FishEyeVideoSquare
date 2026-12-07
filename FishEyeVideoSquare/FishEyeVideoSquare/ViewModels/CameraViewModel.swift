import AVFoundation
import Combine
import Foundation
import Photos
import PhotosUI
import SwiftUI
import UIKit

/// Drawer attivo nella parte inferiore della fotocamera.
enum ActiveBottomDrawer: Equatable {
    case none
    case lenses
    case particles
}

/// ViewModel principale (@MainActor) che coordina CameraSessionManager, MetalCameraRenderer,
/// PhotoLibraryManager, timer REC, impostazioni persistenti, focus/zoom e importazione foto.
@MainActor
final class CameraViewModel: ObservableObject {
    // MARK: - Dipendenze Core
    let renderer: MetalCameraRenderer?
    let cameraManager: CameraSessionManager?
    let photoLibrary = PhotoLibraryManager.shared

    // MARK: - Stato Permessi
    @Published var cameraPermissionGranted: Bool = false
    @Published var cameraPermissionDenied: Bool = false
    @Published var microphonePermissionDenied: Bool = false
    @Published var showMicMutedBanner: Bool = false

    // MARK: - Stato Modalità & Controlli Camera
    @Published var captureMode: CaptureMode = .photo
    @Published var flashMode: FlashMode = .auto
    @Published var isFlashMenuExpanded: Bool = false
    @Published var isFrontCamera: Bool = false
    @Published var isFlashAvailable: Bool = true
    @Published var currentZoomFactor: CGFloat = 1.0
    @Published var maxZoomFactor: CGFloat = 8.0
    @Published var showZoomBadge: Bool = false
    @Published var actualFPS: Int = 60

    // MARK: - Stato Ottico & Effetti (persistiti in UserDefaults)
    @Published var selectedLens: FisheyeLens = .defaultLens
    @Published var selectedFilter: ColorFilter = .none
    @Published var selectedParticle: ParticleEffect = .none
    @Published var particleDensity: Float = 0.50
    @Published var selectedPhotoResolution: PhotoResolutionPreset = .defaultPreset
    @Published var selectedVideoResolution: VideoResolutionPreset = .defaultPreset

    // MARK: - Stato Registrazione, Scatto & Feedback Visivi
    @Published var isRecording: Bool = false
    @Published var isFinalizingRecording: Bool = false
    @Published var recordingElapsedSeconds: Int = 0
    @Published var shutterFlashOpacity: Double = 0.0
    @Published var toastMessage: String?

    // MARK: - Stato Focus Reticle & Rotazione Icone
    @Published var focusPointInView: CGPoint?
    @Published var focusReticleID: UUID = UUID()
    @Published var uiIconRotationDegrees: Double = 0.0

    // MARK: - Navigazione Modali & Drawer
    @Published var activeDrawer: ActiveBottomDrawer = .none
    @Published var showSettingsModal: Bool = false
    @Published var showGallery: Bool = false

    // MARK: - Importazione Foto (`PhotosPicker` -> Live Metal Editor)
    @Published var selectedPhotoPickerItem: PhotosPickerItem?
    @Published var importedImage: UIImage?
    @Published var showImportedPhotoEditor: Bool = false
    @Published var isSavingImportedPhoto: Bool = false

    // MARK: - Miniature Carosello Lenti (generate da Metal)
    @Published var lensThumbnails: [String: UIImage] = [:]

    private var recordingTimer: Timer?
    private var recordingStartDate: Date?
    private var zoomBadgeHideWorkItem: DispatchWorkItem?
    private var focusHideWorkItem: DispatchWorkItem?
    private var toastHideWorkItem: DispatchWorkItem?
    private var cancellables = Set<AnyCancellable>()
    private var basePinchZoom: CGFloat = 1.0

    private enum DefaultsKey {
        static let lensID = "fisheye_selected_lens_id"
        static let filterName = "fisheye_selected_filter_name"
        static let photoRes = "fisheye_photo_resolution"
        static let videoRes = "fisheye_video_resolution"
        static let particleDensity = "fisheye_particle_density"
    }

    init() {
        let metalRenderer = MetalCameraRenderer()
        self.renderer = metalRenderer
        self.cameraManager = metalRenderer.map { CameraSessionManager(renderer: $0) }

        restorePreferences()
        bindCallbacks()
        syncOpticalStateToRenderer()
    }

    // MARK: - Avvio & Permessi

    func onAppear() async {
        await checkAndRequestPermissions()
        await photoLibrary.refreshGalleryAndThumbnail()
        await loadLensThumbnailsIfNeeded()
    }

    func checkAndRequestPermissions() async {
        // 1. Fotocamera
        let camStatus = AVCaptureDevice.authorizationStatus(for: .video)
        let camGranted: Bool
        switch camStatus {
        case .authorized:
            camGranted = true
        case .notDetermined:
            camGranted = await AVCaptureDevice.requestAccess(for: .video)
        default:
            camGranted = false
        }

        cameraPermissionGranted = camGranted
        cameraPermissionDenied = !camGranted

        guard camGranted else { return }

        // 2. Microfono (non blocca la fotocamera se negato: registra video muto con banner informativo)
        let micStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        let micGranted: Bool
        switch micStatus {
        case .authorized:
            micGranted = true
        case .notDetermined:
            micGranted = await AVCaptureDevice.requestAccess(for: .audio)
        default:
            micGranted = false
        }
        microphonePermissionDenied = !micGranted

        // 3. Libreria Foto (richiesta non bloccante per galleria + salvataggio)
        _ = await photoLibrary.requestReadWriteAuthorization()

        // 4. Configura e avvia AVCaptureSession su cameraQueue
        cameraManager?.configureAndStart(
            videoPreset: selectedVideoResolution,
            captureMode: captureMode,
            flashMode: flashMode,
            microphoneAuthorized: micGranted
        )
    }

    func handleScenePhaseChange(_ phase: ScenePhase) {
        switch phase {
        case .active:
            if cameraPermissionGranted && !showGallery && !showImportedPhotoEditor {
                cameraManager?.resumeSessionIfConfigured()
            }
            Task {
                await photoLibrary.refreshGalleryAndThumbnail()
            }
        case .background, .inactive:
            if phase == .background {
                if isRecording {
                    stopRecordingAndSave(dueToInterruption: true)
                }
                cameraManager?.stopSession()
                renderer?.flushTextureCache()
            }
        @unknown default:
            break
        }
    }

    // MARK: - Azioni Utente Camera

    func selectCaptureMode(_ mode: CaptureMode) {
        guard !isRecording, captureMode != mode else { return }
        HapticManager.shared.selectionChanged()
        captureMode = mode
        isFlashMenuExpanded = false
        cameraManager?.updateCaptureMode(mode)
    }

    func selectFlashMode(_ mode: FlashMode) {
        HapticManager.shared.lightTap()
        flashMode = mode
        isFlashMenuExpanded = false
        cameraManager?.updateFlashMode(mode)
    }

    func toggleFlashMenu() {
        guard isFlashAvailable && !isFrontCamera && !isRecording else { return }
        HapticManager.shared.lightTap()
        withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
            isFlashMenuExpanded.toggle()
        }
    }

    func switchCamera() {
        guard !isRecording else { return }
        HapticManager.shared.lightTap()
        isFlashMenuExpanded = false
        currentZoomFactor = 1.0
        basePinchZoom = 1.0
        cameraManager?.switchCamera()
    }

    func selectLens(_ lens: FisheyeLens) {
        guard selectedLens != lens else { return }
        HapticManager.shared.selectionChanged()
        selectedLens = lens
        UserDefaults.standard.set(lens.id, forKey: DefaultsKey.lensID)
        syncOpticalStateToRenderer()
    }

    func selectFilter(_ filter: ColorFilter) {
        guard selectedFilter != filter else { return }
        HapticManager.shared.selectionChanged()
        selectedFilter = filter
        UserDefaults.standard.set(filter.displayName, forKey: DefaultsKey.filterName)
        syncOpticalStateToRenderer()
    }

    func selectParticle(_ effect: ParticleEffect) {
        guard selectedParticle != effect else { return }
        HapticManager.shared.selectionChanged()
        selectedParticle = effect
        syncOpticalStateToRenderer()
    }

    func updateParticleDensity(_ value: Float) {
        let clamped = min(max(value, 0.0), 1.0)
        particleDensity = clamped
        UserDefaults.standard.set(clamped, forKey: DefaultsKey.particleDensity)
        renderer?.particleSystem.setDensity(clamped)
    }

    func selectPhotoResolution(_ preset: PhotoResolutionPreset) {
        HapticManager.shared.selectionChanged()
        selectedPhotoResolution = preset
        UserDefaults.standard.set(preset.rawValue, forKey: DefaultsKey.photoRes)
    }

    func selectVideoResolution(_ preset: VideoResolutionPreset) {
        guard !isRecording else { return }
        HapticManager.shared.selectionChanged()
        selectedVideoResolution = preset
        UserDefaults.standard.set(preset.rawValue, forKey: DefaultsKey.videoRes)
        cameraManager?.updateVideoPreset(preset)
    }

    func toggleDrawer(_ drawer: ActiveBottomDrawer) {
        HapticManager.shared.lightTap()
        isFlashMenuExpanded = false
        withAnimation(.easeInOut(duration: 0.22)) {
            activeDrawer = (activeDrawer == drawer) ? .none : drawer
        }
    }

    func closeDrawer() {
        guard activeDrawer != .none else { return }
        HapticManager.shared.lightTap()
        withAnimation(.easeInOut(duration: 0.20)) {
            activeDrawer = .none
        }
    }

    // MARK: - Focus & Zoom Gestures

    func handleTapToFocus(normalizedPoint: CGPoint, viewPoint: CGPoint) {
        guard !showImportedPhotoEditor else { return }
        if isFlashMenuExpanded {
            withAnimation(.easeOut(duration: 0.16)) { isFlashMenuExpanded = false }
        }
        cameraManager?.focusAndExpose(atSquareNormalizedPoint: normalizedPoint)
        focusPointInView = viewPoint
        focusReticleID = UUID()

        focusHideWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.22)) {
                self?.focusPointInView = nil
            }
        }
        focusHideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: work)
    }

    func handlePinchZoomChanged(scale: CGFloat) {
        guard !showImportedPhotoEditor else { return }
        let proposed = min(max(basePinchZoom * scale, 1.0), maxZoomFactor)
        currentZoomFactor = proposed
        cameraManager?.setZoomFactor(proposed)
        showZoomBadge = true

        zoomBadgeHideWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.25)) {
                self?.showZoomBadge = false
            }
        }
        zoomBadgeHideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: work)
    }

    func handlePinchZoomEnded() {
        basePinchZoom = currentZoomFactor
    }

    // MARK: - Shutter Principale (Photo & Video) + Foto In-Recording

    func handleShutterTap() {
        guard !isFinalizingRecording else { return }
        isFlashMenuExpanded = false

        switch captureMode {
        case .photo:
            captureStandalonePhoto()
        case .video:
            if isRecording {
                stopRecordingAndSave(dueToInterruption: false)
            } else {
                startVideoRecording()
            }
        }
    }

    private func captureStandalonePhoto() {
        HapticManager.shared.photoShutter()
        triggerShutterFlash()

        cameraManager?.captureStandalonePhoto(resolution: selectedPhotoResolution) { [weak self] jpegData in
            guard let self = self, let data = jpegData else { return }
            Task { @MainActor in
                let saved = await self.photoLibrary.savePhotoJPEG(data)
                if !saved {
                    self.showToast("Photo Library access denied")
                }
            }
        }
    }

    /// Scatto foto istantaneo DURANTE la registrazione video attiva (iOS v1.8, 0 drop frame).
    func capturePhotoWhileRecording() {
        guard isRecording else { return }
        HapticManager.shared.photoShutter()
        triggerShutterFlash()

        cameraManager?.captureInRecordingPhoto { [weak self] jpegData in
            guard let self = self, let data = jpegData else { return }
            Task { @MainActor in
                let saved = await self.photoLibrary.savePhotoJPEG(data)
                if saved {
                    self.showToast("Photo saved")
                } else {
                    self.showToast("Photo Library access denied")
                }
            }
        }
    }

    private func startVideoRecording() {
        HapticManager.shared.videoRecordToggle()
        isFlashMenuExpanded = false

        if microphonePermissionDenied {
            showMicMutedBanner = true
        }

        cameraManager?.startVideoRecording(preset: selectedVideoResolution) { [weak self] started in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if started {
                    self.isRecording = true
                    self.recordingElapsedSeconds = 0
                    self.recordingStartDate = Date()
                    self.startRecordingTimer()
                } else {
                    self.showToast("Unable to start recording")
                }
            }
        }
    }

    func stopRecordingAndSave(dueToInterruption: Bool) {
        guard isRecording && !isFinalizingRecording else { return }
        if !dueToInterruption {
            HapticManager.shared.videoRecordToggle()
        }

        isFinalizingRecording = true
        isRecording = false
        showMicMutedBanner = false
        stopRecordingTimer()

        cameraManager?.stopVideoRecording { [weak self] outputURL in
            Task { @MainActor in
                guard let self = self else { return }
                defer {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        self.isFinalizingRecording = false
                    }
                }
                if let fileURL = outputURL {
                    let saved = await self.photoLibrary.saveVideoFile(at: fileURL)
                    if !saved {
                        self.showToast("Photo Library access denied")
                    }
                }
            }
        }
    }

    // MARK: - Importazione Foto (`PhotosUI` -> Live Editing Metal)

    func handlePickedPhotoItem(_ item: PhotosPickerItem?) {
        guard let item = item else { return }
        Task {
            guard let data = try? await item.loadTransferable(type: Data.self) else {
                selectedPhotoPickerItem = nil
                showToast("Unable to load photo")
                return
            }

            let normalized = await Task.detached(priority: .userInitiated) {
                PhotoCapturePipeline.normalizeImportedImage(from: data, maxDimension: 3024.0)
            }.value

            selectedPhotoPickerItem = nil

            guard let normalizedImage = normalized else {
                showToast("Unsupported image format")
                return
            }

            importedImage = normalizedImage
            renderer?.setImportedImage(normalizedImage)
            cameraManager?.stopSession()
            activeDrawer = .none
            showImportedPhotoEditor = true
        }
    }

    func dismissImportedPhotoEditor() {
        renderer?.setImportedImage(nil)
        importedImage = nil
        showImportedPhotoEditor = false
        activeDrawer = .none
        if cameraPermissionGranted {
            cameraManager?.resumeSessionIfConfigured()
        }
    }

    func saveImportedPhoto() {
        guard !isSavingImportedPhoto else { return }
        isSavingImportedPhoto = true

        renderer?.exportImportedPhotoJPEG(sideLength: selectedPhotoResolution.sideLength) { [weak self] jpegData in
            Task { @MainActor in
                guard let self = self else { return }
                self.isSavingImportedPhoto = false
                guard let data = jpegData else {
                    self.showToast("Export failed")
                    return
                }
                let saved = await self.photoLibrary.savePhotoJPEG(data)
                if saved {
                    HapticManager.shared.successNotification()
                    self.showToast("Saved to Photos")
                    self.dismissImportedPhotoEditor()
                } else {
                    self.showToast("Photo Library access denied")
                }
            }
        }
    }

    // MARK: - Galleria Interna

    func openGallery() {
        guard !isRecording else { return }
        HapticManager.shared.lightTap()
        isFlashMenuExpanded = false
        activeDrawer = .none
        cameraManager?.stopSession()
        Task {
            await photoLibrary.refreshGalleryAndThumbnail()
            showGallery = true
        }
    }

    func closeGallery() {
        showGallery = false
        if cameraPermissionGranted {
            cameraManager?.resumeSessionIfConfigured()
        }
        Task {
            await photoLibrary.refreshGalleryAndThumbnail()
        }
    }

    // MARK: - Timer & Utilità

    var formattedRecordingTime: String {
        let hours = recordingElapsedSeconds / 3600
        let minutes = (recordingElapsedSeconds % 3600) / 60
        let seconds = recordingElapsedSeconds % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    var formattedZoomText: String {
        String(format: "%.1fx", currentZoomFactor)
    }

    func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func startRecordingTimer() {
        recordingTimer?.invalidate()
        recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self, let start = self.recordingStartDate else { return }
                self.recordingElapsedSeconds = max(0, Int(Date().timeIntervalSince(start)))
            }
        }
    }

    private func stopRecordingTimer() {
        recordingTimer?.invalidate()
        recordingTimer = nil
        recordingStartDate = nil
    }

    private func triggerShutterFlash() {
        shutterFlashOpacity = 0.78
        withAnimation(.easeOut(duration: 0.12)) {
            shutterFlashOpacity = 0.0
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.easeInOut(duration: 0.18)) {
            toastMessage = text
        }
        toastHideWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.22)) {
                self?.toastMessage = nil
            }
        }
        toastHideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: work)
    }

    private func syncOpticalStateToRenderer() {
        renderer?.updateOpticalState(
            lens: selectedLens,
            filter: selectedFilter,
            particleEffect: selectedParticle,
            particleDensity: particleDensity
        )
    }

    private func loadLensThumbnailsIfNeeded() async {
        guard lensThumbnails.isEmpty, let renderer = renderer else { return }
        lensThumbnails = await LensThumbnailGenerator.generateThumbnails(using: renderer, sideLength: 180)
    }

    private func bindCallbacks() {
        cameraManager?.onHardwareStateChanged = { [weak self] isFront, hasFlash, maxZoom, fps in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                self.isFrontCamera = isFront
                self.isFlashAvailable = hasFlash
                self.maxZoomFactor = maxZoom
                self.actualFPS = fps
                if isFront {
                    self.isFlashMenuExpanded = false
                }
            }
        }

        cameraManager?.onSessionInterruptedDuringRecording = { [weak self] in
            Task { @MainActor [weak self] in
                self?.stopRecordingAndSave(dueToInterruption: true)
            }
        }

        cameraManager?.orientationManager.$uiIconRotationDegrees
            .receive(on: RunLoop.main)
            .sink { [weak self] degrees in
                withAnimation(.easeInOut(duration: 0.24)) {
                    self?.uiIconRotationDegrees = degrees
                }
            }
            .store(in: &cancellables)
    }

    private func restorePreferences() {
        let defaults = UserDefaults.standard
        if let savedLensID = defaults.string(forKey: DefaultsKey.lensID) {
            selectedLens = FisheyeLens.lens(byID: savedLensID)
        }
        if let savedFilterName = defaults.string(forKey: DefaultsKey.filterName) {
            selectedFilter = ColorFilter.from(name: savedFilterName)
        }
        let savedPhotoRes = defaults.integer(forKey: DefaultsKey.photoRes)
        if let preset = PhotoResolutionPreset(rawValue: savedPhotoRes) {
            selectedPhotoResolution = preset
        }
        if let savedVideoRaw = defaults.string(forKey: DefaultsKey.videoRes),
           let preset = VideoResolutionPreset(rawValue: savedVideoRaw) {
            selectedVideoResolution = preset
        }
        if defaults.object(forKey: DefaultsKey.particleDensity) != nil {
            particleDensity = min(max(defaults.float(forKey: DefaultsKey.particleDensity), 0.0), 1.0)
        }
    }
}
