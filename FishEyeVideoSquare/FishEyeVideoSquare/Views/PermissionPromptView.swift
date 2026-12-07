import SwiftUI

/// Schermata recupero permesso fotocamera negato (docs/UI_BLUEPRINT.md §3.11).
struct PermissionPromptView: View {
    let onOpenSettings: () -> Void

    var body: some View {
        ZStack {
            ThemeColors.canvasBlack
                .ignoresSafeArea()

            VStack(spacing: 20) {
                Spacer()

                Image(systemName: "camera.fill")
                    .font(.system(size: 52, weight: .regular))
                    .foregroundColor(ThemeColors.accentCyan)

                Text("Camera Access Required")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(ThemeColors.shutterWhite)

                Text("FishEyeVideo Square needs access to your camera to preview and record real-time 1:1 fisheye media.")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundColor(ThemeColors.fishIconGray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 36)

                Button(action: onOpenSettings) {
                    Text("Open Settings")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 28)
                        .frame(height: 46)
                        .background(ThemeColors.accentCyan)
                        .cornerRadius(4)
                }
                .buttonStyle(.plain)
                .padding(.top, 8)

                Spacer()
            }
        }
        .statusBarHidden(true)
    }
}
