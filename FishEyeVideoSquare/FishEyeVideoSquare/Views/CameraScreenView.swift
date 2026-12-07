import PhotosUI
import SwiftUI

/// Schermata principale della fotocamera 1:1 fedele pixel-per-pixel a docs/UI_BLUEPRINT.md §3.1-§3.7.
struct CameraScreenView: View {
    @ObservedObject var viewModel: CameraViewModel
    @ObservedObject var photoLibrary = PhotoLibraryManager.shared

    var body: some View {
        ZStack {
            ThemeColors.canvasBlack
                .ignoresSafeArea()

            if viewModel.cameraPermissionDenied {
                PermissionPromptView {
                    viewModel.openSystemSettings()
                }
            } else {
                mainCameraLayout
            }

            // Modale `Settings` fedele 1:1 (Risoluzioni Photo/Video + 9 Filtri Colore)
            if viewModel.showSettingsModal && !viewModel.showImportedPhotoEditor {
                SettingsModalView(viewModel: viewModel, isImportedPhotoMode: false)
                    .transition(.opacity)
            }
        }
        .fullScreenCover(isPresented: $viewModel.showGallery, onDismiss: {
            viewModel.closeGallery()
        }) {
            GalleryViewerView {
                viewModel.closeGallery()
            }
        }
        .fullScreenCover(isPresented: $viewModel.showImportedPhotoEditor, onDismiss: {
            viewModel.dismissImportedPhotoEditor()
        }) {
            ImportedPhotoEditorView(viewModel: viewModel)
        }
        .onChange(of: viewModel.selectedPhotoPickerItem) { newItem in
            viewModel.handlePickedPhotoItem(newItem)
        }
        .task {
            await viewModel.onAppear()
        }
        .statusBarHidden(true)
    }

    private var mainCameraLayout: some View {
        VStack(spacing: 0) {
            // 1. Barra superiore fissa (56 pt) subito sotto Safe Area Top
            TopControlBarView(viewModel: viewModel)

            // Banner discreto se microfono negato durante registrazione video (non blocca mai la camera!)
            if viewModel.showMicMutedBanner {
                HStack(spacing: 8) {
                    Image(systemName: "mic.slash.fill")
                        .font(.system(size: 12))
                        .foregroundColor(ThemeColors.accentCyan)
                    Text("Recording muted (Microphone access disabled)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(ThemeColors.shutterWhite)
                    Spacer()
                    Button("Settings") {
                        viewModel.openSystemSettings()
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(ThemeColors.accentCyan)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color(hex: 0x1A1A1A))
            }

            Spacer(minLength: 0)

            // 2. Mirino Quadrato 1:1 Live Metal 60 fps + controlli fluttuanti [↓] e [✦]
            viewfinderSquareSection

            Spacer(minLength: 0)

            // 3. Zona inferiore (128 pt): Bottom Bar / Carosello 9 Lenti / Drawer 9 Particelle + Slider
            Group {
                switch viewModel.activeDrawer {
                case .none:
                    BottomControlBarView(viewModel: viewModel, photoLibrary: photoLibrary)
                case .lenses:
                    LensCarouselView(viewModel: viewModel, showModeSelector: true)
                case .particles:
                    ParticleDrawerView(viewModel: viewModel)
                }
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private var viewfinderSquareSection: some View {
        ZStack {
            // Preview Live Metal 1:1 con gesture tap-to-focus e pinch-to-zoom
            MetalPreviewView(
                renderer: viewModel.renderer,
                interactiveGesturesEnabled: true,
                onTapToFocus: { normalizedPoint, viewPoint in
                    viewModel.handleTapToFocus(normalizedPoint: normalizedPoint, viewPoint: viewPoint)
                },
                onPinchChanged: { scale in
                    viewModel.handlePinchZoomChanged(scale: scale)
                },
                onPinchEnded: {
                    viewModel.handlePinchZoomEnded()
                }
            )
            .aspectRatio(1.0, contentMode: .fit)
            .clipped()

            // Reticolo animato Tap-to-Focus `#00FEFC`
            if let focusPoint = viewModel.focusPointInView {
                FocusReticleView()
                    .id(viewModel.focusReticleID)
                    .position(focusPoint)
                    .allowsHitTesting(false)
            }

            // Pillola transitoria Zoom (`2.4x`) in alto al centro del mirino
            if viewModel.showZoomBadge {
                VStack {
                    Text(viewModel.formattedZoomText)
                        .font(.system(size: 13, weight: .semibold).monospacedDigit())
                        .foregroundColor(ThemeColors.shutterWhite)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.65))
                        .cornerRadius(12)
                        .padding(.top, 10)
                    Spacer()
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }

            // Controlli fluttuanti laterali sul bordo del mirino:
            // Sinistra: [↓] Import Photo (`PhotosPicker`, nascosto durante registrazione)
            // Destra:   [✦] Effetti Particellari + Slider (iOS v1.8, nello slot liberato dalla rimozione Pro)
            HStack {
                if !viewModel.isRecording {
                    PhotosPicker(
                        selection: $viewModel.selectedPhotoPickerItem,
                        matching: .images,
                        photoLibrary: .shared()
                    ) {
                        ImportPhotoArrowIconView(color: ThemeColors.floatingIconWhite)
                            .rotationEffect(.degrees(viewModel.uiIconRotationDegrees))
                            .frame(width: 48, height: 48)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 8)
                    .accessibilityLabel("Import Photo")
                }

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
                        .rotationEffect(.degrees(viewModel.uiIconRotationDegrees))
                        .frame(width: 48, height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 8)
                .accessibilityLabel("Particle Effects")
            }

            // Flash bianco breve allo scatto (120 ms)
            Color.white
                .opacity(viewModel.shutterFlashOpacity)
                .allowsHitTesting(false)

            // Toast discreto di conferma/avviso
            if let toast = viewModel.toastMessage {
                VStack {
                    Spacer()
                    Text(toast)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(ThemeColors.shutterWhite)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.black.opacity(0.75))
                        .cornerRadius(14)
                        .padding(.bottom, 12)
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
        .aspectRatio(1.0, contentMode: .fit)
    }
}
