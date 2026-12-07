import SwiftUI

/// Dialog classico fedele 1:1 agli screenshot `09`, `21` e `23` (`#F5F5F5`, header `#35B5E5`, divider `#37B5DE`).
struct ClassicDialogContainer<Content: View>: View {
    let title: String?
    let onBackdropTap: (() -> Void)?
    @ViewBuilder let content: () -> Content

    init(
        title: String? = nil,
        onBackdropTap: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.onBackdropTap = onBackdropTap
        self.content = content
    }

    var body: some View {
        ZStack {
            ThemeColors.modalScrim
                .ignoresSafeArea()
                .onTapGesture {
                    onBackdropTap?()
                }

            VStack(alignment: .leading, spacing: 0) {
                if let title = title {
                    Text(title)
                        .font(.system(size: 21, weight: .regular))
                        .foregroundColor(ThemeColors.dialogHeaderCyan)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 16)

                    Rectangle()
                        .fill(ThemeColors.dialogDividerCyan)
                        .frame(height: 2)
                }

                content()
            }
            .background(ThemeColors.dialogSurface)
            .cornerRadius(3)
            .shadow(color: .black.opacity(0.45), radius: 14, x: 0, y: 6)
            .padding(.horizontal, 26)
        }
    }
}

/// Dialog informativo `Path` fedele 1:1 allo screenshot `21`.
struct PathInfoDialogView: View {
    let filename: String
    let metadataSummary: String
    let onDismiss: () -> Void

    var body: some View {
        ClassicDialogContainer(title: "Path", onBackdropTap: onDismiss) {
            VStack(alignment: .leading, spacing: 6) {
                Text("/Photos/FishEyeVideo Square/\(filename)")
                    .font(.system(size: 16.5, weight: .regular))
                    .foregroundColor(ThemeColors.dialogTextPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(metadataSummary)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundColor(Color(hex: 0x555555))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 18)

            Rectangle()
                .fill(ThemeColors.dialogSeparator)
                .frame(height: 1)

            Button(action: onDismiss) {
                Text("OK")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundColor(ThemeColors.dialogTextPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

/// Dialog di conferma eliminazione fedele 1:1 allo screenshot `23` (`Are you sure to delete?`, `Cancel` | `Yes`).
struct DeleteConfirmDialogView: View {
    let message: String
    let onCancel: () -> Void
    let onConfirm: () -> Void

    init(
        message: String = "Are you sure to delete?",
        onCancel: @escaping () -> Void,
        onConfirm: @escaping () -> Void
    ) {
        self.message = message
        self.onCancel = onCancel
        self.onConfirm = onConfirm
    }

    var body: some View {
        ClassicDialogContainer(title: nil, onBackdropTap: onCancel) {
            Text(message)
                .font(.system(size: 18.5, weight: .regular))
                .foregroundColor(ThemeColors.dialogTextPrimary)
                .padding(.horizontal, 20)
                .padding(.vertical, 22)

            Rectangle()
                .fill(ThemeColors.dialogSeparator)
                .frame(height: 1)

            HStack(spacing: 0) {
                Button(action: onCancel) {
                    Text("Cancel")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundColor(ThemeColors.dialogTextPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Rectangle()
                    .fill(ThemeColors.dialogSeparator)
                    .frame(width: 1, height: 48)

                Button(action: onConfirm) {
                    Text("Yes")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundColor(ThemeColors.dialogTextPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
