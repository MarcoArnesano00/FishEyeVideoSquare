import Photos
import SwiftUI

/// Griglia Galleria Interna a 3 colonne con badge durata video `0:00:22` e modalità multi-selezione `SELECT` (Ref screenshot `24`).
struct GalleryGridView: View {
    @ObservedObject var viewModel: GalleryViewModel
    let onCloseToViewer: () -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 2),
        GridItem(.flexible(), spacing: 2),
        GridItem(.flexible(), spacing: 2)
    ]

    var body: some View {
        ZStack {
            ThemeColors.canvasBlack
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Top Bar (56 pt): [< [AppIcon]] ... SELECT (o CANCEL + Share/Delete in modalità selezione)
                HStack {
                    if viewModel.isSelectionMode {
                        Button(action: { viewModel.toggleSelectionMode() }) {
                            Text("CANCEL")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(ThemeColors.shutterWhite)
                                .padding(.horizontal, 8)
                                .frame(height: 44)
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Text("\(viewModel.selectedItemIDs.count) Selected")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(ThemeColors.topBarIconLight)

                        Spacer()

                        HStack(spacing: 12) {
                            Button(action: { viewModel.shareSelectedItems() }) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.system(size: 20, weight: .regular))
                                    .foregroundColor(
                                        viewModel.selectedItemIDs.isEmpty
                                            ? ThemeColors.modeInactiveGray
                                            : ThemeColors.shutterWhite
                                    )
                                    .frame(width: 40, height: 44)
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.selectedItemIDs.isEmpty)

                            Button(action: {
                                HapticManager.shared.lightTap()
                                viewModel.showBatchDeleteConfirm = true
                            }) {
                                Image(systemName: "trash.fill")
                                    .font(.system(size: 20, weight: .regular))
                                    .foregroundColor(
                                        viewModel.selectedItemIDs.isEmpty
                                            ? ThemeColors.modeInactiveGray
                                            : ThemeColors.shutterWhite
                                    )
                                    .frame(width: 40, height: 44)
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.selectedItemIDs.isEmpty)
                        }
                    } else {
                        Button(action: {
                            HapticManager.shared.lightTap()
                            onCloseToViewer()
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

                        Button(action: { viewModel.toggleSelectionMode() }) {
                            Text("SELECT")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(ThemeColors.shutterWhite)
                                .padding(.horizontal, 10)
                                .frame(height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(viewModel.items.isEmpty)
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 56)
                .background(ThemeColors.canvasBlack)

                // Griglia 3 colonne 1:1
                if viewModel.items.isEmpty {
                    Spacer()
                    Text("No photos or videos yet")
                        .font(.system(size: 16))
                        .foregroundColor(ThemeColors.modeInactiveGray)
                    Spacer()
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 2) {
                            ForEach(viewModel.items) { item in
                                GalleryGridCellView(
                                    item: item,
                                    photoLibrary: viewModel.photoLibrary,
                                    isSelectionMode: viewModel.isSelectionMode,
                                    isSelected: viewModel.selectedItemIDs.contains(item.id)
                                )
                                .onTapGesture {
                                    viewModel.selectItemFromGrid(item)
                                }
                            }
                        }
                    }
                }
            }

            if viewModel.showBatchDeleteConfirm {
                let count = viewModel.selectedItemIDs.count
                DeleteConfirmDialogView(
                    message: count == 1
                        ? "Are you sure to delete?"
                        : "Are you sure to delete \(count) items?",
                    onCancel: { viewModel.showBatchDeleteConfirm = false },
                    onConfirm: { viewModel.deleteSelectedItems() }
                )
            }
        }
        .statusBarHidden(true)
    }
}

/// Singola cella quadrata 1:1 della griglia con caricamento asincrono PHImageManager e badge durata video.
private struct GalleryGridCellView: View {
    let item: MediaItem
    let photoLibrary: PhotoLibraryManager
    let isSelectionMode: Bool
    let isSelected: Bool

    @State private var thumbnail: UIImage?

    var body: some View {
        GeometryReader { geo in
            let side = geo.size.width
            ZStack(alignment: .bottom) {
                Rectangle()
                    .fill(Color(hex: 0x262626))

                if let image = thumbnail {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: side, height: side)
                        .clipped()
                } else {
                    Image(systemName: item.isVideo ? "video.fill" : "photo")
                        .font(.system(size: 24))
                        .foregroundColor(Color(hex: 0x6E6E6E))
                        .frame(width: side, height: side)
                }

                // Badge durata video stile screenshot 24 (`0:00:22`)
                if item.isVideo {
                    Text(item.formattedDuration)
                        .font(.system(size: 13, weight: .medium).monospacedDigit())
                        .foregroundColor(ThemeColors.shutterWhite)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(ThemeColors.durationBadgeBg)
                        .padding(.bottom, 3)
                }

                // Checkmark selezione multipla in alto a destra (#00FEFC)
                if isSelectionMode {
                    VStack {
                        HStack {
                            Spacer()
                            ZStack {
                                Circle()
                                    .fill(isSelected ? ThemeColors.accentCyan : Color.black.opacity(0.55))
                                    .frame(width: 24, height: 24)
                                Circle()
                                    .stroke(isSelected ? ThemeColors.accentCyan : Color.white, lineWidth: 1.8)
                                    .frame(width: 24, height: 24)
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(.black)
                                }
                            }
                            .padding(6)
                        }
                        Spacer()
                    }
                }
            }
            .frame(width: side, height: side)
            .clipped()
        }
        .aspectRatio(1.0, contentMode: .fit)
        .task(id: item.id) {
            if thumbnail == nil {
                thumbnail = await photoLibrary.loadThumbnail(
                    for: item.asset,
                    targetSize: CGSize(width: 320, height: 320)
                )
            }
        }
    }
}
