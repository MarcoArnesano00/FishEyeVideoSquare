import Foundation
import Photos
import SwiftUI
import UIKit

/// ViewModel della Galleria Interna (Viewer media 1:1 + Griglia 3 colonne + Multi-Selezione SELECT + Path/Share/Delete).
@MainActor
final class GalleryViewModel: ObservableObject {
    let photoLibrary = PhotoLibraryManager.shared

    @Published var currentIndex: Int = 0
    @Published var showGridView: Bool = false

    // Dialog classici Viewer
    @Published var showPathDialog: Bool = false
    @Published var showDeleteConfirm: Bool = false

    // Condivisione Share Sheet nativa iOS
    @Published var shareItems: [Any] = []
    @Published var showShareSheet: Bool = false
    @Published var isPreparingShare: Bool = false

    // Multi-selezione nella Griglia 3 colonne
    @Published var isSelectionMode: Bool = false
    @Published var selectedItemIDs: Set<String> = []
    @Published var showBatchDeleteConfirm: Bool = false

    var items: [MediaItem] {
        photoLibrary.mediaItems
    }

    var currentItem: MediaItem? {
        guard !items.isEmpty else { return nil }
        let safeIndex = min(max(currentIndex, 0), items.count - 1)
        return items[safeIndex]
    }

    func clampIndexIfNeeded() {
        if items.isEmpty {
            currentIndex = 0
        } else if currentIndex >= items.count {
            currentIndex = items.count - 1
        }
    }

    func selectItemFromGrid(_ item: MediaItem) {
        if isSelectionMode {
            HapticManager.shared.selectionChanged()
            if selectedItemIDs.contains(item.id) {
                selectedItemIDs.remove(item.id)
            } else {
                selectedItemIDs.insert(item.id)
            }
            return
        }

        if let idx = items.firstIndex(of: item) {
            HapticManager.shared.lightTap()
            currentIndex = idx
            showGridView = false
        }
    }

    func toggleSelectionMode() {
        HapticManager.shared.selectionChanged()
        withAnimation(.easeInOut(duration: 0.15)) {
            isSelectionMode.toggle()
            if !isSelectionMode {
                selectedItemIDs.removeAll()
            }
        }
    }

    func shareCurrentItem() {
        guard let item = currentItem, !isPreparingShare else { return }
        HapticManager.shared.lightTap()
        prepareShare(for: [item])
    }

    func shareSelectedItems() {
        let targets = items.filter { selectedItemIDs.contains($0.id) }
        guard !targets.isEmpty, !isPreparingShare else { return }
        HapticManager.shared.lightTap()
        prepareShare(for: targets)
    }

    private func prepareShare(for targets: [MediaItem]) {
        isPreparingShare = true
        Task {
            let exported = await photoLibrary.exportShareItems(for: targets)
            isPreparingShare = false
            if !exported.isEmpty {
                shareItems = exported
                showShareSheet = true
            }
        }
    }

    func deleteCurrentItem() {
        guard let item = currentItem else { return }
        HapticManager.shared.warningNotification()
        showDeleteConfirm = false
        Task {
            _ = await photoLibrary.deleteItems([item])
            clampIndexIfNeeded()
        }
    }

    func deleteSelectedItems() {
        let targets = items.filter { selectedItemIDs.contains($0.id) }
        guard !targets.isEmpty else { return }
        HapticManager.shared.warningNotification()
        showBatchDeleteConfirm = false
        Task {
            _ = await photoLibrary.deleteItems(targets)
            selectedItemIDs.removeAll()
            isSelectionMode = false
            clampIndexIfNeeded()
        }
    }
}
