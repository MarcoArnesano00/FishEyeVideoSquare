import Foundation
import simd

/// Modalità di blending GPU per gli effetti particellari.
enum ParticleBlendMode: UInt32, Sendable {
    case premultipliedAlpha = 0
    case additive = 1
}

/// Catalogo completo dei 9 stati particellari live di FishEyeVideo Square iOS v1.8.
enum ParticleEffect: UInt32, CaseIterable, Identifiable, Sendable {
    case none = 0
    case star = 1
    case snow = 2
    case light = 3
    case mapleLeaf = 4
    case heart = 5
    case butterfly = 6
    case flower = 7
    case clover = 8

    var id: UInt32 { rawValue }

    /// Nome UI esatto iOS v1.8.
    var displayName: String {
        switch self {
        case .none: return "None"
        case .star: return "Star"
        case .snow: return "Snow"
        case .light: return "Light"
        case .mapleLeaf: return "Maple Leaf"
        case .heart: return "Heart"
        case .butterfly: return "Butterfly"
        case .flower: return "Flower"
        case .clover: return "Clover"
        }
    }

    /// Etichetta breve per le tile quadrate del drawer.
    var shortLabel: String {
        switch self {
        case .mapleLeaf: return "Maple"
        default: return displayName
        }
    }

    /// Nome SF Symbol usato nella tile del drawer particelle.
    var symbolName: String {
        switch self {
        case .none: return "nosign"
        case .star: return "star.fill"
        case .snow: return "snowflake"
        case .light: return "sparkle"
        case .mapleLeaf: return "leaf.fill"
        case .heart: return "heart.fill"
        case .butterfly: return "ant.fill" // Sostituito da shape custom ButterflyIcon nel drawer
        case .flower: return "camera.macro"
        case .clover: return "suit.club.fill"
        }
    }

    /// Numero massimo di particelle attive con slider densità = 1.0 (docs/SPEC.md §6.2).
    var maxCount: Int {
        switch self {
        case .none: return 0
        case .star: return 90
        case .snow: return 120
        case .light: return 65
        case .mapleLeaf: return 45
        case .heart: return 55
        case .butterfly: return 28
        case .flower: return 55
        case .clover: return 48
        }
    }

    /// Intervallo dimensione (frazione del lato 1:1) convertito in semi-lato NDC nel simulatore.
    var sizeRange: ClosedRange<Float> {
        switch self {
        case .none: return 0.0...0.0
        case .star: return 0.022...0.065
        case .snow: return 0.016...0.055
        case .light: return 0.045...0.145
        case .mapleLeaf: return 0.045...0.095
        case .heart: return 0.032...0.078
        case .butterfly: return 0.048...0.092
        case .flower: return 0.036...0.082
        case .clover: return 0.038...0.080
        }
    }

    var blendMode: ParticleBlendMode {
        switch self {
        case .star, .light:
            return .additive
        case .none, .snow, .mapleLeaf, .heart, .butterfly, .flower, .clover:
            return .premultipliedAlpha
        }
    }

    /// Palette colori RGBA lineare esatta da docs/SPEC.md §6.2.
    var palette: [SIMD4<Float>] {
        switch self {
        case .none:
            return []
        case .star:
            return [
                Self.rgba(0xFFF8CC),
                Self.rgba(0xFFE066),
                Self.rgba(0xFFFFFF),
                Self.rgba(0xFFD180)
            ]
        case .snow:
            return [
                Self.rgba(0xFFFFFF),
                Self.rgba(0xEBF7FF),
                Self.rgba(0xD9F0FF)
            ]
        case .light:
            return [
                Self.rgba(0xFFE5A3),
                Self.rgba(0xA3ECFF),
                Self.rgba(0xFFC2DE),
                Self.rgba(0xFFFDF5)
            ]
        case .mapleLeaf:
            return [
                Self.rgba(0xD9381E),
                Self.rgba(0xE86F1C),
                Self.rgba(0xF2A922),
                Self.rgba(0xB82814)
            ]
        case .heart:
            return [
                Self.rgba(0xFF4D79),
                Self.rgba(0xFF7A9E),
                Self.rgba(0xE62E5C),
                Self.rgba(0xFFB3C6)
            ]
        case .butterfly:
            return [
                Self.rgba(0x5CD6FF),
                Self.rgba(0xC78BFF),
                Self.rgba(0xFFD44D),
                Self.rgba(0xFF88A8)
            ]
        case .flower:
            return [
                Self.rgba(0xFFB7C5),
                Self.rgba(0xFFF0F5),
                Self.rgba(0xFFD1DC),
                Self.rgba(0xFFA3B8)
            ]
        case .clover:
            return [
                Self.rgba(0x2ECC71),
                Self.rgba(0x58D68D),
                Self.rgba(0x82E0AA),
                Self.rgba(0x27AE60)
            ]
        }
    }

    /// Colore tint rappresentativo per la tile nel drawer UI.
    var previewHex: UInt32 {
        switch self {
        case .none: return 0x9E9E9E
        case .star: return 0xFFE066
        case .snow: return 0xD9F0FF
        case .light: return 0xA3ECFF
        case .mapleLeaf: return 0xE86F1C
        case .heart: return 0xFF4D79
        case .butterfly: return 0x5CD6FF
        case .flower: return 0xFFB7C5
        case .clover: return 0x2ECC71
        }
    }

    private static func rgba(_ hex: UInt32, alpha: Float = 1.0) -> SIMD4<Float> {
        let r = Float((hex >> 16) & 0xFF) / 255.0
        let g = Float((hex >> 8) & 0xFF) / 255.0
        let b = Float(hex & 0xFF) / 255.0
        return SIMD4<Float>(r, g, b, alpha)
    }
}
