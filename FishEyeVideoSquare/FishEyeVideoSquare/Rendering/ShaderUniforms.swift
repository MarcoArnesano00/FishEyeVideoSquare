import Foundation
import simd

/// Uniform principale condivisa 1:1 tra Swift e `Shaders.metal` (128 byte, allineamento 16 byte).
/// Ogni offset corrisponde esattamente alla tabella in docs/SPEC.md §7.1.
struct FisheyeFilterUniforms {
    var radius: Float = 0.765                   // offset 0
    var fovRadians: Float = 2.758               // offset 4
    var k1: Float = 0.18                        // offset 8
    var k2: Float = 0.06                        // offset 12
    var zoom: Float = 1.0                       // offset 16
    var edgeSoftness: Float = 0.005             // offset 20
    var vignetteStrength: Float = 0.18          // offset 24
    var vignettePower: Float = 3.2              // offset 28
    var chromaticAberration: Float = 0.0020     // offset 32
    var blurRadius: Float = 0.0                 // offset 36
    var outerMode: UInt32 = 0                   // offset 40
    var filterIndex: UInt32 = 0                 // offset 44
    var sourceAspect: Float = 16.0 / 9.0        // offset 48
    var rotationSteps: UInt32 = 1               // offset 52
    var mirrorHorizontal: UInt32 = 0            // offset 56
    var isYUV: UInt32 = 1                       // offset 60
    var borderColor: SIMD4<Float> = SIMD4<Float>(0, 0, 0, 1) // offset 64 (16-byte aligned)
    var filterIntensity: Float = 1.0            // offset 80
    var time: Float = 0.0                       // offset 84
    var texelWidth: Float = 1.0 / 1080.0        // offset 88
    var texelHeight: Float = 1.0 / 1080.0       // offset 92
    var contrast: Float = 1.0                   // offset 96
    var saturation: Float = 1.0                 // offset 100
    var brightness: Float = 0.0                 // offset 104
    var gamma: Float = 1.0                      // offset 108
    var extraParams: SIMD4<Float> = SIMD4<Float>(0.50, 5.0, 0.0, 0.0) // offset 112 (16-byte aligned)

    /// Costruisce la struct uniform a partire dai preset di lente, filtro e geometria sorgente.
    static func make(
        lens: FisheyeLens,
        filter: ColorFilter,
        sourceAspect: Float,
        rotationSteps: UInt32,
        mirrorHorizontal: Bool,
        isYUV: Bool,
        outputSide: Float,
        time: Float
    ) -> FisheyeFilterUniforms {
        let safeSide = max(outputSide, 1.0)
        return FisheyeFilterUniforms(
            radius: lens.radius,
            fovRadians: lens.fovRadians,
            k1: lens.k1,
            k2: lens.k2,
            zoom: lens.zoom,
            edgeSoftness: lens.edgeSoftness,
            vignetteStrength: lens.vignetteStrength,
            vignettePower: lens.vignettePower,
            chromaticAberration: lens.chromaticAberration,
            blurRadius: lens.blurRadius,
            outerMode: lens.outerMode.rawValue,
            filterIndex: filter.rawValue,
            sourceAspect: max(sourceAspect, 0.01),
            rotationSteps: rotationSteps % 4,
            mirrorHorizontal: mirrorHorizontal ? 1 : 0,
            isYUV: isYUV ? 1 : 0,
            borderColor: lens.borderColor,
            filterIntensity: 1.0,
            time: time,
            texelWidth: 1.0 / safeSide,
            texelHeight: 1.0 / safeSide,
            contrast: 1.0,
            saturation: 1.0,
            brightness: 0.0,
            gamma: 1.0,
            extraParams: SIMD4<Float>(0.50, 5.0, 0.0, 0.0)
        )
    }

    static func verifyLayout() {
        assert(MemoryLayout<FisheyeFilterUniforms>.stride == 128, "FisheyeFilterUniforms stride deve essere 128 byte")
        assert(MemoryLayout<FisheyeFilterUniforms>.alignment == 16, "FisheyeFilterUniforms alignment deve essere 16 byte")
    }
}

/// Istanza singola particella inviata in instanced draw a Metal (48 byte, allineamento 16 byte).
/// Corrisponde esattamente a docs/SPEC.md §7.2.
struct ParticleInstance {
    var position: SIMD2<Float> = .zero          // offset 0
    var size: Float = 0.05                      // offset 8
    var rotation: Float = 0.0                   // offset 12
    var color: SIMD4<Float> = SIMD4<Float>(1, 1, 1, 1) // offset 16 (16-byte aligned)
    var alpha: Float = 1.0                      // offset 32
    var phase: Float = 0.0                      // offset 36
    var particleType: UInt32 = 0                // offset 40
    var seed: Float = 0.0                       // offset 44

    static func verifyLayout() {
        assert(MemoryLayout<ParticleInstance>.stride == 48, "ParticleInstance stride deve essere 48 byte")
        assert(MemoryLayout<ParticleInstance>.alignment == 16, "ParticleInstance alignment deve essere 16 byte")
    }
}

/// Uniform globale del pass particellare (16 byte). Corrisponde a docs/SPEC.md §7.3.
struct ParticleGlobalUniforms {
    var time: Float = 0.0                       // offset 0
    var density: Float = 0.5                    // offset 4
    var blendMode: UInt32 = 0                   // offset 8
    var outputScale: Float = 1.0                // offset 12

    static func verifyLayout() {
        assert(MemoryLayout<ParticleGlobalUniforms>.stride == 16, "ParticleGlobalUniforms stride deve essere 16 byte")
    }
}
