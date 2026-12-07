import SwiftUI

/// Reticolo quadrato animato tap-to-focus `#00FEFC` (`64×64 pt`, docs/UI_BLUEPRINT.md §4).
struct FocusReticleView: View {
    @State private var scale: CGFloat = 1.32
    @State private var opacity: Double = 1.0

    var body: some View {
        ZStack {
            Rectangle()
                .stroke(ThemeColors.accentCyan, lineWidth: 1.8)
                .frame(width: 64, height: 64)

            // Tacche centrali sui 4 lati stile mirino fotografico
            VStack {
                Rectangle().fill(ThemeColors.accentCyan).frame(width: 1.5, height: 6)
                Spacer()
                Rectangle().fill(ThemeColors.accentCyan).frame(width: 1.5, height: 6)
            }
            .frame(height: 64)

            HStack {
                Rectangle().fill(ThemeColors.accentCyan).frame(width: 6, height: 1.5)
                Spacer()
                Rectangle().fill(ThemeColors.accentCyan).frame(width: 6, height: 1.5)
            }
            .frame(width: 64)
        }
        .scaleEffect(scale)
        .opacity(opacity)
        .onAppear {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.72)) {
                scale = 1.0
            }
            withAnimation(.easeInOut(duration: 0.28).delay(0.65)) {
                opacity = 0.45
            }
        }
    }
}
