import SwiftUI

/// Carosello selettore delle 9 lenti fisheye fedele 1:1 agli screenshot `06` e `07` + Lente 9 Diagonal iOS v1.8.
struct LensCarouselView: View {
    @ObservedObject var viewModel: CameraViewModel
    var showModeSelector: Bool = true

    var body: some View {
        VStack(spacing: 6) {
            // Riga superiore: Photo | Video centrato + [X] chiusura (#9E9E9E) a destra
            ZStack {
                if showModeSelector && !viewModel.isRecording {
                    HStack(spacing: 24) {
                        modeButton(.photo)
                        modeButton(.video)
                    }
                }

                HStack {
                    Spacer()
                    Button(action: { viewModel.closeDrawer() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 22, weight: .light))
                            .foregroundColor(ThemeColors.carouselCloseGray)
                            .frame(width: 44, height: 34)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 8)
                }
            }
            .frame(height: 34)

            // Track #444344 con le 9 miniature quadrate WYSIWYG (74x74, bordo #00FEFC 3pt su attiva)
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(FisheyeLens.allLenses) { lens in
                            let isSelected = (viewModel.selectedLens.id == lens.id)
                            Button(action: { viewModel.selectLens(lens) }) {
                                ZStack {
                                    if let thumb = viewModel.lensThumbnails[lens.id] {
                                        Image(uiImage: thumb)
                                            .resizable()
                                            .scaledToFill()
                                    } else {
                                        Color.black
                                        Circle()
                                            .stroke(Color.white.opacity(0.4), lineWidth: 1.5)
                                            .padding(10)
                                    }
                                }
                                .frame(width: 74, height: 74)
                                .clipped()
                                .overlay(
                                    Rectangle()
                                        .stroke(
                                            isSelected ? ThemeColors.accentCyan : Color.clear,
                                            lineWidth: 3
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                            .id(lens.id)
                            .accessibilityLabel(lens.displayName)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 7)
                }
                .background(ThemeColors.carouselTrackBg)
                .frame(height: 88)
                .onAppear {
                    proxy.scrollTo(viewModel.selectedLens.id, anchor: .center)
                }
            }
        }
        .frame(height: 128)
        .background(ThemeColors.canvasBlack)
    }

    private func modeButton(_ mode: CaptureMode) -> some View {
        let isSelected = (viewModel.captureMode == mode)
        return Button(action: { viewModel.selectCaptureMode(mode) }) {
            Text(mode.displayTitle)
                .font(.system(size: 16, weight: isSelected ? .semibold : .medium))
                .foregroundColor(isSelected ? ThemeColors.shutterWhite : ThemeColors.modeInactiveGray)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }
}
