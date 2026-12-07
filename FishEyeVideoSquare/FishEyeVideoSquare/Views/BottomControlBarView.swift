import SwiftUI

/// Barra controlli inferiore fedele 1:1 agli screenshot `01`, `02`, `03` + scatto foto in-recording iOS v1.8.
struct BottomControlBarView: View {
    @ObservedObject var viewModel: CameraViewModel
    @ObservedObject var photoLibrary: PhotoLibraryManager

    var body: some View {
        VStack(spacing: 12) {
            // Selettore testuale Photo | Video (nascosto durante registrazione attiva)
            if !viewModel.isRecording {
                HStack(spacing: 24) {
                    modeLabelButton(.photo)
                    modeLabelButton(.video)
                }
                .frame(height: 28)
            } else {
                Color.clear.frame(height: 28)
            }

            // Riga controlli principale: Galleria / Foto In-Rec | Shutter | Icona Pesce
            HStack {
                // Slot Basso-Sinistra
                if viewModel.isRecording {
                    // Pulsante Scatto Foto durante registrazione video (iOS v1.8)
                    Button(action: { viewModel.capturePhotoWhileRecording() }) {
                        ZStack {
                            Circle()
                                .fill(ThemeColors.shutterWhite)
                                .frame(width: 44, height: 44)
                            Image(systemName: "camera.fill")
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundColor(.black)
                                .rotationEffect(.degrees(viewModel.uiIconRotationDegrees))
                        }
                        .frame(width: 52, height: 52)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Take Photo While Recording")
                } else {
                    // Quadrato Galleria (46x46, bordo bianco 2pt, fill #7F7F7F o miniatura ultimo scatto)
                    Button(action: { viewModel.openGallery() }) {
                        ZStack {
                            Rectangle()
                                .fill(ThemeColors.galleryEmptyFill)
                            if let thumb = photoLibrary.latestThumbnail {
                                Image(uiImage: thumb)
                                    .resizable()
                                    .scaledToFill()
                            }
                        }
                        .frame(width: 46, height: 46)
                        .clipped()
                        .overlay(
                            Rectangle()
                                .stroke(ThemeColors.shutterWhite, lineWidth: 2)
                        )
                        .frame(width: 52, height: 52)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open Gallery")
                }

                Spacer()

                // Slot Basso-Centro: Pulsante Shutter Photo / Video / Stop
                Button(action: { viewModel.handleShutterTap() }) {
                    ZStack {
                        // Anello bianco esterno (68pt)
                        Circle()
                            .stroke(ThemeColors.shutterWhite, lineWidth: 4.5)
                            .frame(width: 68, height: 68)

                        // Forma interna con morph fluido cerchio <-> quadrato Stop
                        if viewModel.isRecording {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(ThemeColors.stopSquareRed)
                                .frame(width: 24, height: 24)
                        } else {
                            Circle()
                                .fill(
                                    viewModel.captureMode == .video
                                        ? ThemeColors.shutterVideoRed
                                        : ThemeColors.shutterWhite
                                )
                                .frame(width: 54, height: 54)
                        }
                    }
                    .animation(.easeInOut(duration: 0.20), value: viewModel.isRecording)
                    .animation(.easeInOut(duration: 0.15), value: viewModel.captureMode)
                    .frame(width: 76, height: 76)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isFinalizingRecording)
                .opacity(viewModel.isFinalizingRecording ? 0.55 : 1.0)
                .accessibilityLabel(viewModel.captureMode == .photo ? "Take Photo" : (viewModel.isRecording ? "Stop Recording" : "Start Recording"))

                Spacer()

                // Slot Basso-Destra: Icona Pesce (resta attiva anche durante registrazione video!)
                Button(action: { viewModel.toggleDrawer(.lenses) }) {
                    FishLensIconShape()
                        .fill(ThemeColors.fishIconGray, style: FillStyle(eoFill: true))
                        .frame(width: 44, height: 38)
                        .rotationEffect(.degrees(viewModel.uiIconRotationDegrees))
                        .frame(width: 52, height: 52)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Select Fisheye Lens")
            }
            .padding(.horizontal, 22)
        }
        .frame(height: 128)
        .background(ThemeColors.canvasBlack)
    }

    private func modeLabelButton(_ mode: CaptureMode) -> some View {
        let isSelected = (viewModel.captureMode == mode)
        return Button(action: { viewModel.selectCaptureMode(mode) }) {
            Text(mode.displayTitle)
                .font(.system(size: 16, weight: isSelected ? .semibold : .medium))
                .foregroundColor(isSelected ? ThemeColors.shutterWhite : ThemeColors.modeInactiveGray)
                .padding(.horizontal, 6)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
