import SwiftUI

/// Entry point nativo iOS 16+ di FishEyeVideo Square.
@main
struct FishEyeVideoSquareApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var cameraViewModel = CameraViewModel()

    var body: some Scene {
        WindowGroup {
            CameraScreenView(viewModel: cameraViewModel)
                .preferredColorScheme(.dark)
                .onChange(of: scenePhase) { newPhase in
                    cameraViewModel.handleScenePhaseChange(newPhase)
                }
        }
    }
}
