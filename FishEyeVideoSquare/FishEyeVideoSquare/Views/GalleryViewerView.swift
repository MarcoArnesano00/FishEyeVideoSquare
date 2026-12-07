import AVKit
import Photos
import SwiftUI

/// Visualizzatore Galleria Interna fedele 1:1 agli screenshot `20`, `21`, `22` e `23`
/// (`< [AppIcon]`, Grid, Info `Path`, Share Sheet, Delete confirm).
struct GalleryViewerView: View {
    @StateObject private var viewModel = GalleryViewModel()
    @ObservedObject private var photoLibrary = PhotoLibraryManager.shared
    let onDismissToCamera: () -> Void

    var body: some View {
        ZStack {
            ThemeColors.canvasBlack
                .ignoresSafeArea()

            if viewModel.showGridView {
                GalleryGridView(
                    viewModel: viewModel,
                    onCloseToViewer: { viewModel.showGridView = false }
                )
            } else {
                viewerContent
            }

            // Modale Info `Path` (Ref screenshot 21)
            if viewModel.showPathDialog, let item = viewModel.currentItem {
                PathInfoDialogView(
                    filename: item.displayFilename,
                    metadataSummary: item.dimensionsSummary,
                    onDismiss: { viewModel.showPathDialog = false }
                )
            }

            // Modale Conferma Eliminazione (Ref screenshot 23)
            if viewModel.showDeleteConfirm {
                DeleteConfirmDialogView(
                    message: "Are you sure to delete?",
                    onCancel: { viewModel.showDeleteConfirm = false },
                    onConfirm: { viewModel.deleteCurrentItem() }
                )
            }

            if viewModel.isPreparingShare {
                ZStack {
                    Color.black.opacity(0.45).ignoresSafeArea()
                    ProgressView()
                        .tint(ThemeColors.accentCyan)
                        .scaleEffect(1.3)
                }
            }
        }
        .sheet(isPresented: $viewModel.showShareSheet) {
            ShareSheetView(activityItems: viewModel.shareItems)
        }
        .onAppear {
            viewModel.clampIndexIfNeeded()
        }
        .statusBarHidden(true)
    }

    private var viewerContent: some View {
        VStack(spacing: 0) {
            // Top Bar (56 pt): [< [AppIcon]] ... [⊞] [ⓘ] [⇪] [🗑]
            HStack(spacing: 0) {
                Button(action: {
                    HapticManager.shared.lightTap()
                    onDismissToCamera()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(ThemeColors.modeInactiveGray)
                        AppIconBadgeView(size: 28)
                    }
                    .frame(height: 44)
                    .padding(.trailing, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer()

                HStack(spacing: 14) {
                    // Grid 2x2
                    Button(action: {
                        HapticManager.shared.lightTap()
                        viewModel.showGridView = true
                    }) {
                        Image(systemName: "square.grid.2x2.fill")
                            .font(.system(size: 21))
                            .foregroundColor(ThemeColors.shutterWhite)
                            .frame(width: 40, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    // Info (Path)
                    Button(action: {
                        HapticManager.shared.lightTap()
                        viewModel.showPathDialog = true
                    }) {
                        Image(systemName: "info.circle")
                            .font(.system(size: 22))
                            .foregroundColor(
                                viewModel.currentItem == nil
                                    ? ThemeColors.modeInactiveGray
                                    : ThemeColors.shutterWhite
                            )
                            .frame(width: 40, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.currentItem == nil)

                    // Share
                    Button(action: { viewModel.shareCurrentItem() }) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 21))
                            .foregroundColor(
                                viewModel.currentItem == nil
                                    ? ThemeColors.modeInactiveGray
                                    : ThemeColors.shutterWhite
                            )
                            .frame(width: 40, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.currentItem == nil)

                    // Delete
                    Button(action: {
                        HapticManager.shared.lightTap()
                        viewModel.showDeleteConfirm = true
                    }) {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 21))
                            .foregroundColor(
                                viewModel.currentItem == nil
                                    ? ThemeColors.modeInactiveGray
                                    : ThemeColors.shutterWhite
                            )
                            .frame(width: 40, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.currentItem == nil)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 56)
            .background(ThemeColors.canvasBlack)

            // Contenuto Viewer
            if photoLibrary.authorizationStatus == .denied || photoLibrary.authorizationStatus == .restricted {
                Spacer()
                VStack(spacing: 14) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 44))
                        .foregroundColor(ThemeColors.accentCyan)
                    Text("Photo Library Access Denied")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(ThemeColors.shutterWhite)
                    Text("Enable Photo Library access in iOS Settings to view and manage your captured fisheye media.")
                        .font(.system(size: 14))
                        .foregroundColor(ThemeColors.fishIconGray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 36)
                    Button(action: {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }) {
                        Text("Open Settings")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 24)
                            .frame(height: 42)
                            .background(ThemeColors.accentCyan)
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            } else if viewModel.items.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: "photo")
                        .font(.system(size: 44))
                        .foregroundColor(ThemeColors.modeInactiveGray)
                    Text("No captured media yet")
                        .font(.system(size: 16))
                        .foregroundColor(ThemeColors.modeInactiveGray)
                }
                Spacer()
            } else {
                TabView(selection: $viewModel.currentIndex) {
                    ForEach(Array(viewModel.items.enumerated()), id: \.element.id) { index, item in
                        MediaDetailPageView(item: item, photoLibrary: photoLibrary)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }

            if photoLibrary.authorizationStatus == .limited {
                HStack(spacing: 8) {
                    Text("Showing selected photos (Limited Access)")
                        .font(.system(size: 12))
                        .foregroundColor(ThemeColors.fishIconGray)
                    Button("Manage") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(ThemeColors.accentCyan)
                }
                .padding(.vertical, 8)
            }
        }
    }
}

/// Pagina singola foto (con pinch-to-zoom) o video (`AVPlayer`) nel pager della Galleria Interna.
private struct MediaDetailPageView: View {
    let item: MediaItem
    let photoLibrary: PhotoLibraryManager

    @State private var fullImage: UIImage?
    @State private var player: AVPlayer?
    @State private var zoomScale: CGFloat = 1.0
    @State private var lastZoomScale: CGFloat = 1.0

    var body: some View {
        ZStack {
            ThemeColors.canvasBlack

            if item.isVideo {
                if let activePlayer = player {
                    VideoPlayer(player: activePlayer)
                        .aspectRatio(1.0, contentMode: .fit)
                } else {
                    ProgressView()
                        .tint(ThemeColors.accentCyan)
                }
            } else {
                if let image = fullImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(zoomScale)
                        .gesture(
                            MagnificationGesture()
                                .onChanged { value in
                                    zoomScale = min(max(lastZoomScale * value, 1.0), 4.0)
                                }
                                .onEnded { _ in
                                    lastZoomScale = zoomScale
                                }
                        )
                        .onTapGesture(count: 2) {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                zoomScale = (zoomScale > 1.05) ? 1.0 : 2.2
                                lastZoomScale = zoomScale
                            }
                        }
                } else {
                    ProgressView()
                        .tint(ThemeColors.accentCyan)
                }
            }
        }
        .task(id: item.id) {
            if item.isVideo {
                if let playerItem = await photoLibrary.loadPlayerItem(for: item.asset) {
                    let avPlayer = AVPlayer(playerItem: playerItem)
                    player = avPlayer
                }
            } else {
                fullImage = await photoLibrary.loadFullImage(for: item.asset)
            }
        }
        .onDisappear {
            player?.pause()
            player = nil
            zoomScale = 1.0
            lastZoomScale = 1.0
        }
    }
}
