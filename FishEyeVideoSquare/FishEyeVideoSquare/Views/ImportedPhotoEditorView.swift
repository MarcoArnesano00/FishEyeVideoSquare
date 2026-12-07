import PhotosUI
import SwiftUI

/// Modalità editing live 1:1 per foto importate da `PhotosPicker` (Ref screenshot `04` + iOS v1.8).
/// Utilizza esattamente lo stesso shader Metal (9 lenti + 9 filtri + 8 particelle + slider densità).
struct ImportedPhotoEditorView: View {
    @ObservedObject var viewModel: CameraViewModel
    @State private var showFilterSettings: Bool = false

    var body: some View {
        ZStack {
            ThemeColors.canvasBlack
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Top Bar (56 pt): [Cancel] | Import Photo | [⚙]
                ZStack {
                    Text("Import Photo")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(ThemeColors.shutterWhite)

                    HStack {
                        Button(action: {
                            HapticManager.shared.lightTap()
                            viewModel.dismissImportedPhotoEditor()
                        }) {
                            Text("Cancel")
                                .font(.system(size: 16, weight: .regular))
                                .foregroundColor(ThemeColors.topBarIconLight)
                                .padding(.horizontal, 8)
                                .frame(height: 44)
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Button(action: {
                            HapticManager.shared.lightTap()
                            withAnimation(.easeInOut(duration: 0.18)) {
                                showFilterSettings = true
                            }
                        }) {
                            SettingsGearIconView(color: ThemeColors.topBarIconLight)
                                .frame(width: 48, height: 48)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 10)
                }
                .frame(height: 56)

                Spacer(minLength: 0)

                // Viewfinder 1:1 live Metal sulla foto importata + icona fluttuante Particelle [✦]
                ZStack {
                    MetalPreviewView(
                        renderer: viewModel.renderer,
                        interactiveGesturesEnabled: false
                    )
                    .aspectRatio(1.0, contentMode: .fit)

                    HStack {
                        Spacer()
                        Button(action: { viewModel.toggleDrawer(.particles) }) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 23, weight: .semibold))
                                .foregroundColor(
                                    viewModel.selectedParticle == .none
                                        ? ThemeColors.floatingIconWhite
                                        : ThemeColors.accentCyan
                                )
                                .shadow(color: .black.opacity(0.65), radius: 2, x: 0, y: 1)
                                .frame(width: 48, height: 48)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.trailing, 8)
                    }
                }
                .aspectRatio(1.0, contentMode: .fit)

                Spacer(minLength: 0)

                // Zona inferiore: Carosello Lenti / Drawer Particelle / Controlli New - SAVE - Fish
                switch viewModel.activeDrawer {
                case .lenses:
                    LensCarouselView(viewModel: viewModel, showModeSelector: false)
                case .particles:
                    ParticleDrawerView(viewModel: viewModel)
                case .none:
                    editorBottomBar
                }
            }

            if showFilterSettings {
                SettingsModalView(
                    viewModel: viewModel,
                    isImportedPhotoMode: true,
                    onClose: { showFilterSettings = false }
                )
            }
        }
        .statusBarHidden(true)
    }

    private var editorBottomBar: some View {
        HStack {
            // Sinistra: Scegli un'altra foto con PhotosPicker
            PhotosPicker(
                selection: $viewModel.selectedPhotoPickerItem,
                matching: .images,
                photoLibrary: .shared()
            ) {
                VStack(spacing: 3) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 20, weight: .medium))
                    Text("New")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundColor(ThemeColors.topBarIconLight)
                .frame(width: 56, height: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            // Centro: Pulsante SAVE in ciano #00FEFC
            Button(action: { viewModel.saveImportedPhoto() }) {
                HStack(spacing: 8) {
                    if viewModel.isSavingImportedPhoto {
                        ProgressView()
                            .tint(.black)
                    }
                    Text(viewModel.isSavingImportedPhoto ? "SAVING..." : "SAVE")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.black)
                }
                .padding(.horizontal, 34)
                .frame(height: 46)
                .background(ThemeColors.accentCyan)
                .cornerRadius(4)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isSavingImportedPhoto)

            Spacer()

            // Destra: Icona Pesce per aprire il Carosello 9 Lenti
            Button(action: { viewModel.toggleDrawer(.lenses) }) {
                FishLensIconShape()
                    .fill(ThemeColors.fishIconGray, style: FillStyle(eoFill: true))
                    .frame(width: 44, height: 38)
                    .frame(width: 56, height: 52)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 22)
        .frame(height: 128)
        .background(ThemeColors.canvasBlack)
    }
}
