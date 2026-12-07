import SwiftUI

/// Palette cromatica esatta estratta pixel-per-pixel in docs/UI_BLUEPRINT.md §1.
enum ThemeColors {
    static let canvasBlack = Color(hex: 0x000000)
    static let accentCyan = Color(hex: 0x00FEFC)
    static let dialogHeaderCyan = Color(hex: 0x35B5E5)
    static let dialogDividerCyan = Color(hex: 0x37B5DE)
    static let shutterWhite = Color(hex: 0xFFFFFF)
    static let shutterVideoRed = Color(hex: 0xFF0300)
    static let stopSquareRed = Color(hex: 0xFE0000)
    static let recIndicatorRed = Color(hex: 0xC40001)
    static let modeInactiveGray = Color(hex: 0x5A5A5A)
    static let galleryEmptyFill = Color(hex: 0x7F7F7F)
    static let fishIconGray = Color(hex: 0xAFAFAF)
    static let topBarIconLight = Color(hex: 0xE0E0E0)
    static let floatingIconWhite = Color.white.opacity(0.85)
    static let carouselTrackBg = Color(hex: 0x444344)
    static let carouselCloseGray = Color(hex: 0x9E9E9E)
    static let dialogSurface = Color(hex: 0xF5F5F5)
    static let dialogSeparator = Color(hex: 0xEBEBEB)
    static let dialogSpinnerUnderline = Color(hex: 0xCCCCCC)
    static let dialogSpinnerArrow = Color(hex: 0x787878)
    static let dialogTextPrimary = Color(hex: 0x111111)
    static let modalScrim = Color.black.opacity(0.58)
    static let durationBadgeBg = Color.black.opacity(0.55)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
