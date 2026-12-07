import SwiftUI

/// Drawer effetti particellari live (9 stati: None..Clover) + slider densità continuo real-time (iOS v1.8).
struct ParticleDrawerView: View {
    @ObservedObject var viewModel: CameraViewModel

    var body: some View {
        VStack(spacing: 6) {
            // Riga superiore: Slider densità continuo (visibile se effetto != None) + tasto chiusura [X]
            HStack(spacing: 10) {
                if viewModel.selectedParticle != .none {
                    Text("Density")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(ThemeColors.topBarIconLight)

                    Slider(
                        value: Binding(
                            get: { Double(viewModel.particleDensity) },
                            set: { viewModel.updateParticleDensity(Float($0)) }
                        ),
                        in: 0.0...1.0
                    )
                    .tint(ThemeColors.accentCyan)

                    Text("\(Int((viewModel.particleDensity * 100).rounded()))%")
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundColor(ThemeColors.accentCyan)
                        .frame(width: 38, alignment: .trailing)
                } else {
                    Text("Particles")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(ThemeColors.topBarIconLight)
                    Spacer()
                }

                Button(action: { viewModel.closeDrawer() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 22, weight: .light))
                        .foregroundColor(ThemeColors.carouselCloseGray)
                        .frame(width: 38, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .frame(height: 34)

            // Track #444344 con le 9 tile quadrate 72x72
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(ParticleEffect.allCases) { effect in
                            let isSelected = (viewModel.selectedParticle == effect)
                            Button(action: { viewModel.selectParticle(effect) }) {
                                VStack(spacing: 5) {
                                    particleGlyph(for: effect)
                                        .frame(width: 28, height: 28)

                                    Text(effect.shortLabel)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(isSelected ? ThemeColors.accentCyan : ThemeColors.shutterWhite)
                                        .lineLimit(1)
                                }
                                .frame(width: 72, height: 72)
                                .background(Color(hex: 0x1E1E1E))
                                .overlay(
                                    Rectangle()
                                        .stroke(
                                            isSelected
                                                ? ThemeColors.accentCyan
                                                : Color.white.opacity(0.15),
                                            lineWidth: isSelected ? 3 : 1
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                            .id(effect.id)
                            .accessibilityLabel(effect.displayName)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 8)
                }
                .background(ThemeColors.carouselTrackBg)
                .frame(height: 88)
                .onAppear {
                    proxy.scrollTo(viewModel.selectedParticle.id, anchor: .center)
                }
            }
        }
        .frame(height: 128)
        .background(ThemeColors.canvasBlack)
    }

    @ViewBuilder
    private func particleGlyph(for effect: ParticleEffect) -> some View {
        let tint = Color(hex: effect.previewHex)
        if effect == .butterfly {
            ButterflyIconShape()
                .fill(tint)
                .frame(width: 26, height: 22)
        } else {
            Image(systemName: effect.symbolName)
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(tint)
        }
    }
}
