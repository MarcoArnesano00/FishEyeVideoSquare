import SwiftUI

/// Barra controlli superiore fedele 1:1 agli screenshot `01`, `03`, `07` e `08` (altezza 56 pt, sfondo #000000).
struct TopControlBarView: View {
    @ObservedObject var viewModel: CameraViewModel
    @State private var isRecDotBright: Bool = true

    var body: some View {
        ZStack {
            if viewModel.isRecording {
                // Stato registrazione attiva (Ref screenshot 03): ● 00:00:06 al centro + ⚙ a destra
                HStack(spacing: 10) {
                    Circle()
                        .fill(ThemeColors.recIndicatorRed)
                        .frame(width: 11, height: 11)
                        .opacity(isRecDotBright ? 1.0 : 0.25)
                        .onAppear {
                            isRecDotBright = true
                            withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) {
                                isRecDotBright = false
                            }
                        }

                    Text(viewModel.formattedRecordingTime)
                        .font(.system(size: 20, weight: .regular).monospacedDigit())
                        .foregroundColor(ThemeColors.shutterWhite)
                }
            } else {
                // Stato idle: Switch Camera al centro (sfuma quando il menu Flash inline è espanso)
                if !viewModel.isFlashMenuExpanded {
                    Button(action: { viewModel.switchCamera() }) {
                        SwitchCameraIconView(color: ThemeColors.topBarIconLight)
                            .rotationEffect(.degrees(viewModel.uiIconRotationDegrees))
                            .frame(width: 48, height: 48)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .transition(.opacity)
                }
            }

            HStack {
                // Sinistra: Flash / Torcia con espansione inline Auto | Off | On (nascosto in REC o su camera frontale)
                if !viewModel.isRecording && viewModel.isFlashAvailable && !viewModel.isFrontCamera {
                    HStack(spacing: 4) {
                        Button(action: { viewModel.toggleFlashMenu() }) {
                            FlashModeIconView(
                                mode: viewModel.flashMode,
                                color: viewModel.isFlashMenuExpanded
                                    ? ThemeColors.accentCyan
                                    : ThemeColors.topBarIconLight
                            )
                            .rotationEffect(.degrees(viewModel.uiIconRotationDegrees))
                            .frame(width: 48, height: 48)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if viewModel.isFlashMenuExpanded {
                            HStack(spacing: 6) {
                                ForEach(FlashMode.allCases) { mode in
                                    Button(action: { viewModel.selectFlashMode(mode) }) {
                                        FlashModeIconView(
                                            mode: mode,
                                            color: viewModel.flashMode == mode
                                                ? ThemeColors.accentCyan
                                                : ThemeColors.topBarIconLight
                                        )
                                        .rotationEffect(.degrees(viewModel.uiIconRotationDegrees))
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .transition(.move(edge: .leading).combined(with: .opacity))
                        }
                    }
                }

                Spacer()

                // Destra: Ingranaggio Settings (visibile sempre, anche in REC come in screenshot 03)
                Button(action: {
                    HapticManager.shared.lightTap()
                    viewModel.isFlashMenuExpanded = false
                    withAnimation(.easeInOut(duration: 0.18)) {
                        viewModel.showSettingsModal = true
                    }
                }) {
                    SettingsGearIconView(color: ThemeColors.topBarIconLight)
                        .rotationEffect(.degrees(viewModel.uiIconRotationDegrees))
                        .frame(width: 48, height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
        }
        .frame(height: 56)
        .background(ThemeColors.canvasBlack)
    }
}
