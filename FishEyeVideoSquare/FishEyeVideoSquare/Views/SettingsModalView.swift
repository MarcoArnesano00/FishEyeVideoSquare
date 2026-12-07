import SwiftUI

/// Dialog `Settings` fedele 1:1 agli screenshot `09`, `10` e `11` (Risoluzione 1:1 Photo/Video + 9 Filtri Colore).
struct SettingsModalView: View {
    @ObservedObject var viewModel: CameraViewModel
    var isImportedPhotoMode: Bool = false
    var onClose: (() -> Void)? = nil

    private enum ExpandedDropdown {
        case none
        case resolution
        case filter
    }

    @State private var expandedDropdown: ExpandedDropdown = .none

    private var currentResolutionLabel: String {
        if isImportedPhotoMode || viewModel.captureMode == .photo {
            return viewModel.selectedPhotoResolution.displayLabel
        } else {
            return viewModel.selectedVideoResolution.displayLabel
        }
    }

    var body: some View {
        ZStack {
            // Dialog principale Settings (#F5F5F5, header #35B5E5, divider #37B5DE)
            ClassicDialogContainer(
                title: "Settings",
                onBackdropTap: { dismissModal() }
            ) {
                VStack(spacing: 0) {
                    // Dropdown 1: Risoluzione (Photo o Video in base alla modalità attiva; bloccato durante REC)
                    dropdownRow(
                        label: currentResolutionLabel,
                        isDisabled: viewModel.isRecording && !isImportedPhotoMode
                    ) {
                        HapticManager.shared.lightTap()
                        expandedDropdown = .resolution
                    }

                    // Dropdown 2: Filtro Colore (9 voci esatte condivise)
                    dropdownRow(
                        label: viewModel.selectedFilter.displayName,
                        isDisabled: false
                    ) {
                        HapticManager.shared.lightTap()
                        expandedDropdown = .filter
                    }
                }
                .padding(.vertical, 6)

                Rectangle()
                    .fill(ThemeColors.dialogSeparator)
                    .frame(height: 1)

                Button(action: { dismissModal() }) {
                    Text("OK")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundColor(ThemeColors.dialogTextPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            // Overlay lista dropdown espansa stile classico (Ref screenshots 10-19)
            if expandedDropdown != .none {
                dropdownOverlayList()
                    .transition(.opacity)
            }
        }
    }

    private func dropdownRow(label: String, isDisabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 0) {
                HStack(alignment: .bottom) {
                    Text(label)
                        .font(.system(size: 17, weight: .regular))
                        .foregroundColor(isDisabled ? Color.gray : ThemeColors.dialogTextPrimary)
                        .padding(.vertical, 12)

                    Spacer()

                    if isDisabled {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 12))
                            .foregroundColor(Color.gray)
                            .padding(.bottom, 12)
                    } else {
                        ClassicSpinnerTriangle()
                            .fill(ThemeColors.dialogSpinnerArrow)
                            .frame(width: 10, height: 10)
                            .padding(.bottom, 4)
                    }
                }

                Rectangle()
                    .fill(ThemeColors.dialogSpinnerUnderline)
                    .frame(height: 1)
            }
            .padding(.horizontal, 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
    }

    @ViewBuilder
    private func dropdownOverlayList() -> some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture {
                    expandedDropdown = .none
                }

            ScrollView {
                VStack(spacing: 0) {
                    if expandedDropdown == .resolution {
                        if isImportedPhotoMode || viewModel.captureMode == .photo {
                            ForEach(PhotoResolutionPreset.allCases) { preset in
                                dropdownOptionRow(
                                    title: preset.displayLabel,
                                    isSelected: viewModel.selectedPhotoResolution == preset
                                ) {
                                    viewModel.selectPhotoResolution(preset)
                                    expandedDropdown = .none
                                }
                            }
                        } else {
                            ForEach(VideoResolutionPreset.allCases) { preset in
                                dropdownOptionRow(
                                    title: preset.displayLabel,
                                    isSelected: viewModel.selectedVideoResolution == preset
                                ) {
                                    viewModel.selectVideoResolution(preset)
                                    expandedDropdown = .none
                                }
                            }
                        }
                    } else if expandedDropdown == .filter {
                        ForEach(ColorFilter.allCases) { filter in
                            dropdownOptionRow(
                                title: filter.displayName,
                                isSelected: viewModel.selectedFilter == filter
                            ) {
                                viewModel.selectFilter(filter)
                                expandedDropdown = .none
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: 420)
            .fixedSize(horizontal: false, vertical: true)
            .background(ThemeColors.dialogSurface)
            .cornerRadius(2)
            .shadow(color: .black.opacity(0.5), radius: 14, x: 0, y: 6)
            .padding(.horizontal, 34)
        }
    }

    private func dropdownOptionRow(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 0) {
                HStack {
                    Text(title)
                        .font(.system(size: 17, weight: isSelected ? .semibold : .regular))
                        .foregroundColor(isSelected ? ThemeColors.dialogHeaderCyan : ThemeColors.dialogTextPrimary)
                    Spacer()
                }
                .padding(.horizontal, 18)
                .frame(height: 48)

                Rectangle()
                    .fill(ThemeColors.dialogSeparator)
                    .frame(height: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func dismissModal() {
        HapticManager.shared.lightTap()
        withAnimation(.easeInOut(duration: 0.16)) {
            expandedDropdown = .none
            if let onClose = onClose {
                onClose()
            } else {
                viewModel.showSettingsModal = false
            }
        }
    }
}
