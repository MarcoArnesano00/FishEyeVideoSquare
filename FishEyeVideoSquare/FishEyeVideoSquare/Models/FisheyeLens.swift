import Foundation
import simd

/// Modalità di riempimento della regione esterna al cerchio fisheye nello shader Metal.
enum LensOuterMode: UInt32, Sendable {
    /// Maschera circolare nera pura (#000000), applicata dopo il filtro colore.
    case blackMask = 0
    /// Sfondo originale nitido non distorto.
    case sharpOriginal = 1
    /// Sfondo ruotato di 180 gradi.
    case inverted180 = 2
    /// Sfondo sfocato con kernel Gaussiano circolare a 13 tap.
    case gaussianBokehBlur = 3
    /// Sfondo specchiato orizzontalmente.
    case horizontalMirror = 4
    /// Fisheye diagonale full-frame 1:1 (r = sqrt(2), zero angoli neri).
    case fullFrameDiagonal = 5
}

/// Catalogo completo delle 9 lenti fisheye (Lenti 1-8 calibrate sugli screenshot Android + Lente 9 iOS v1.8).
struct FisheyeLens: Identifiable, Hashable, Sendable {
    let id: String
    /// Indice ordinato 1...9 fedele al carosello originale.
    let index: Int
    let displayName: String
    let outerMode: LensOuterMode
    let radius: Float
    let fovDegrees: Float
    let fovRadians: Float
    let k1: Float
    let k2: Float
    let zoom: Float
    let edgeSoftness: Float
    let vignetteStrength: Float
    let vignettePower: Float
    let chromaticAberration: Float
    let blurRadius: Float
    let borderColor: SIMD4<Float>

    /// Lente di default all'avvio: Lente 1 (Classic Circular).
    static let defaultLens: FisheyeLens = allLenses[0]

    /// Le 9 lenti fisheye nell'ordine esatto documentato in docs/SPEC.md §4.2
    /// (curva ottica semisferica `asin(rn * sin(alpha)) / alpha` calibrata su 25_sample_captured_photo.jpeg).
    static let allLenses: [FisheyeLens] = [
        // Lente 1 — Classic Circular (Default)
        FisheyeLens(
            id: "circularClassic",
            index: 1,
            displayName: "Classic Circular",
            outerMode: .blackMask,
            radius: 0.860,
            fovDegrees: 154.0,
            fovRadians: 2.688,
            k1: 0.00,
            k2: 0.00,
            zoom: 1.00,
            edgeSoftness: 0.005,
            vignetteStrength: 0.16,
            vignettePower: 3.4,
            chromaticAberration: 0.0015,
            blurRadius: 0.000,
            borderColor: SIMD4<Float>(0.0, 0.0, 0.0, 1.0)
        ),
        // Lente 2 — Crystal Orb Small (Sfera piccola su sfondo nitido)
        FisheyeLens(
            id: "crystalOrbSmall",
            index: 2,
            displayName: "Crystal Orb Small",
            outerMode: .sharpOriginal,
            radius: 0.620,
            fovDegrees: 156.0,
            fovRadians: 2.723,
            k1: 0.00,
            k2: 0.00,
            zoom: 1.00,
            edgeSoftness: 0.004,
            vignetteStrength: 0.12,
            vignettePower: 3.6,
            chromaticAberration: 0.0012,
            blurRadius: 0.000,
            borderColor: SIMD4<Float>(0.0, 0.0, 0.0, 0.0)
        ),
        // Lente 3 — Peephole Compact (Circolare compatto su sfondo nero)
        FisheyeLens(
            id: "circularCompact",
            index: 3,
            displayName: "Peephole Compact",
            outerMode: .blackMask,
            radius: 0.650,
            fovDegrees: 158.0,
            fovRadians: 2.758,
            k1: 0.00,
            k2: 0.00,
            zoom: 1.00,
            edgeSoftness: 0.005,
            vignetteStrength: 0.18,
            vignettePower: 3.2,
            chromaticAberration: 0.0018,
            blurRadius: 0.000,
            borderColor: SIMD4<Float>(0.0, 0.0, 0.0, 1.0)
        ),
        // Lente 4 — Full Inverted 180° (Sfera piena su sfondo capovolto 180°)
        FisheyeLens(
            id: "fullInverted",
            index: 4,
            displayName: "Full Inverted 180°",
            outerMode: .inverted180,
            radius: 0.980,
            fovDegrees: 152.0,
            fovRadians: 2.653,
            k1: 0.00,
            k2: 0.00,
            zoom: 1.00,
            edgeSoftness: 0.004,
            vignetteStrength: 0.14,
            vignettePower: 3.5,
            chromaticAberration: 0.0015,
            blurRadius: 0.000,
            borderColor: SIMD4<Float>(0.0, 0.0, 0.0, 0.0)
        ),
        // Lente 5 — Crystal Bokeh Blur (Sfera media su sfondo sfocato Gaussiano)
        FisheyeLens(
            id: "crystalBokeh",
            index: 5,
            displayName: "Crystal Bokeh Blur",
            outerMode: .gaussianBokehBlur,
            radius: 0.780,
            fovDegrees: 154.0,
            fovRadians: 2.688,
            k1: 0.00,
            k2: 0.00,
            zoom: 1.00,
            edgeSoftness: 0.005,
            vignetteStrength: 0.14,
            vignettePower: 3.4,
            chromaticAberration: 0.0014,
            blurRadius: 0.018,
            borderColor: SIMD4<Float>(0.0, 0.0, 0.0, 0.0)
        ),
        // Lente 6 — Crystal Mirror X (Sfera piccola su sfondo specchiato orizzontalmente)
        FisheyeLens(
            id: "crystalMirror",
            index: 6,
            displayName: "Crystal Mirror X",
            outerMode: .horizontalMirror,
            radius: 0.620,
            fovDegrees: 156.0,
            fovRadians: 2.723,
            k1: 0.00,
            k2: 0.00,
            zoom: 1.00,
            edgeSoftness: 0.004,
            vignetteStrength: 0.12,
            vignettePower: 3.6,
            chromaticAberration: 0.0012,
            blurRadius: 0.000,
            borderColor: SIMD4<Float>(0.0, 0.0, 0.0, 0.0)
        ),
        // Lente 7 — Crystal Orb Large (Sfera grande su sfondo nitido)
        FisheyeLens(
            id: "crystalOrbLarge",
            index: 7,
            displayName: "Crystal Orb Large",
            outerMode: .sharpOriginal,
            radius: 0.780,
            fovDegrees: 154.0,
            fovRadians: 2.688,
            k1: 0.00,
            k2: 0.00,
            zoom: 1.00,
            edgeSoftness: 0.004,
            vignetteStrength: 0.12,
            vignettePower: 3.5,
            chromaticAberration: 0.0012,
            blurRadius: 0.000,
            borderColor: SIMD4<Float>(0.0, 0.0, 0.0, 0.0)
        ),
        // Lente 8 — Full Circular Edge (Circolare a pieno diametro su bordo nero)
        FisheyeLens(
            id: "circularFull",
            index: 8,
            displayName: "Full Circular Edge",
            outerMode: .blackMask,
            radius: 0.980,
            fovDegrees: 154.0,
            fovRadians: 2.688,
            k1: 0.00,
            k2: 0.00,
            zoom: 1.00,
            edgeSoftness: 0.005,
            vignetteStrength: 0.18,
            vignettePower: 3.3,
            chromaticAberration: 0.0016,
            blurRadius: 0.000,
            borderColor: SIMD4<Float>(0.0, 0.0, 0.0, 1.0)
        ),
        // Lente 9 — Full-Frame Diagonal (Completamento set iOS v1.8 a 9 lenti)
        FisheyeLens(
            id: "diagonalFullFrame",
            index: 9,
            displayName: "Full-Frame Diagonal",
            outerMode: .fullFrameDiagonal,
            radius: 1.4142136,
            fovDegrees: 136.0,
            fovRadians: 2.374,
            k1: 0.00,
            k2: 0.00,
            zoom: 1.00,
            edgeSoftness: 0.000,
            vignetteStrength: 0.24,
            vignettePower: 2.8,
            chromaticAberration: 0.0022,
            blurRadius: 0.000,
            borderColor: SIMD4<Float>(0.0, 0.0, 0.0, 1.0)
        )
    ]

    static func lens(byID id: String) -> FisheyeLens {
        allLenses.first(where: { $0.id == id }) ?? defaultLens
    }
}
