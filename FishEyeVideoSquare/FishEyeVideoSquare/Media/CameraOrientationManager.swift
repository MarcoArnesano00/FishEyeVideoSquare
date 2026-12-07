import AVFoundation
import Combine
import Foundation
import os
import UIKit

/// Gestisce l'orientamento hardware del sensore (iOS 17+ `AVCaptureDevice.RotationCoordinator` + fallback iOS 16)
/// e l'angolo di rotazione delle icone UI su layout bloccato Portrait (docs/SPEC.md §3.3).
final class CameraOrientationManager: ObservableObject {
    /// Rotazione dinamica in gradi delle sole icone UI (0, 90, -90, 180) come nell'app originale.
    @Published private(set) var uiIconRotationDegrees: Double = 0.0

    private var lock = os_unfair_lock()
    private var _previewRotationSteps: UInt32 = 1
    private var _captureRotationSteps: UInt32 = 1
    private var _isFrontCamera: Bool = false

    private var rotationCoordinatorStorage: AnyObject?
    private var previewObservation: NSKeyValueObservation?
    private var captureObservation: NSKeyValueObservation?
    private var deviceOrientationObserver: NSObjectProtocol?

    var currentPreviewRotationSteps: UInt32 {
        os_unfair_lock_lock(&lock)
        defer { os_unfair_lock_unlock(&lock) }
        return _previewRotationSteps
    }

    var currentCaptureRotationSteps: UInt32 {
        os_unfair_lock_lock(&lock)
        defer { os_unfair_lock_unlock(&lock) }
        return _captureRotationSteps
    }

    var onGeometryChanged: ((UInt32, Bool) -> Void)?

    init() {
        startObservingDeviceOrientation()
    }

    deinit {
        previewObservation?.invalidate()
        captureObservation?.invalidate()
        if let observer = deviceOrientationObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        DispatchQueue.main.async {
            UIDevice.current.endGeneratingDeviceOrientationNotifications()
        }
    }

    /// Collega il coordinatore di rotazione al dispositivo fotocamera attivo.
    func attach(to device: AVCaptureDevice) {
        let isFront = (device.position == .front)

        previewObservation?.invalidate()
        captureObservation?.invalidate()
        previewObservation = nil
        captureObservation = nil
        rotationCoordinatorStorage = nil

        os_unfair_lock_lock(&lock)
        _isFrontCamera = isFront
        os_unfair_lock_unlock(&lock)

        if #available(iOS 17.0, *) {
            let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
            rotationCoordinatorStorage = coordinator

            let initialPreview = Self.rotationSteps(fromAngle: coordinator.videoRotationAngleForHorizonLevelPreview)
            let initialCapture = Self.rotationSteps(fromAngle: coordinator.videoRotationAngleForHorizonLevelCapture)
            updateSteps(preview: initialPreview, capture: initialCapture, isFront: isFront)

            previewObservation = coordinator.observe(
                \.videoRotationAngleForHorizonLevelPreview,
                options: [.new]
            ) { [weak self] coord, _ in
                let pSteps = Self.rotationSteps(fromAngle: coord.videoRotationAngleForHorizonLevelPreview)
                let cSteps = Self.rotationSteps(fromAngle: coord.videoRotationAngleForHorizonLevelCapture)
                self?.updateSteps(preview: pSteps, capture: cSteps, isFront: isFront)
            }

            captureObservation = coordinator.observe(
                \.videoRotationAngleForHorizonLevelCapture,
                options: [.new]
            ) { [weak self] coord, _ in
                let pSteps = Self.rotationSteps(fromAngle: coord.videoRotationAngleForHorizonLevelPreview)
                let cSteps = Self.rotationSteps(fromAngle: coord.videoRotationAngleForHorizonLevelCapture)
                self?.updateSteps(preview: pSteps, capture: cSteps, isFront: isFront)
            }
        } else {
            // Fallback deterministico iOS 16
            let orientation = UIDevice.current.orientation
            let captureSteps = Self.fallbackCaptureSteps(for: orientation, isFrontCamera: isFront)
            updateSteps(preview: 1, capture: captureSteps, isFront: isFront)
        }
    }

    // MARK: - Osservazione Orientamento Fisico Dispositivo (Icone + Fallback iOS 16)

    private func startObservingDeviceOrientation() {
        DispatchQueue.main.async { [weak self] in
            UIDevice.current.beginGeneratingDeviceOrientationNotifications()
            self?.handleDeviceOrientationChange()
        }

        deviceOrientationObserver = NotificationCenter.default.addObserver(
            forName: UIDevice.orientationDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleDeviceOrientationChange()
        }
    }

    private func handleDeviceOrientationChange() {
        let orientation = UIDevice.current.orientation
        let newIconAngle: Double?
        switch orientation {
        case .portrait:
            newIconAngle = 0
        case .landscapeLeft:
            newIconAngle = 90
        case .landscapeRight:
            newIconAngle = -90
        case .portraitUpsideDown:
            newIconAngle = 180
        default:
            newIconAngle = nil
        }

        if let angle = newIconAngle, angle != uiIconRotationDegrees {
            uiIconRotationDegrees = angle
        }

        if #available(iOS 17.0, *) {
            // Su iOS 17+ RotationCoordinator gestisce autonomamente preview/capture steps.
        } else {
            os_unfair_lock_lock(&lock)
            let isFront = _isFrontCamera
            let preview = _previewRotationSteps
            os_unfair_lock_unlock(&lock)

            let captureSteps = Self.fallbackCaptureSteps(for: orientation, isFrontCamera: isFront)
            updateSteps(preview: preview, capture: captureSteps, isFront: isFront)
        }
    }

    private func updateSteps(preview: UInt32, capture: UInt32, isFront: Bool) {
        os_unfair_lock_lock(&lock)
        _previewRotationSteps = preview % 4
        _captureRotationSteps = capture % 4
        os_unfair_lock_unlock(&lock)
        onGeometryChanged?(preview % 4, isFront)
    }

    private static func rotationSteps(fromAngle angle: CGFloat) -> UInt32 {
        let normalized = ((Int(angle.rounded()) % 360) + 360) % 360
        switch normalized {
        case 45..<135: return 1
        case 135..<225: return 2
        case 225..<315: return 3
        default: return 0
        }
    }

    private static func fallbackCaptureSteps(for orientation: UIDeviceOrientation, isFrontCamera: Bool) -> UInt32 {
        switch orientation {
        case .landscapeLeft:
            return isFrontCamera ? 2 : 0
        case .landscapeRight:
            return isFrontCamera ? 0 : 2
        case .portraitUpsideDown:
            return 3
        default:
            return 1 // Portrait (90 deg CW standard su tutti gli iPhone iOS 16)
        }
    }
}
