import Foundation
import os
import simd

/// Simulatore particellare deterministico dt-indipendente per tutti gli 8 effetti + None (docs/SPEC.md §6).
/// Thread-safe: aggiornato a 60 fps dal MetalRenderer e letto in modo coerente da preview, video e foto.
final class ParticleSystem {
    static let maxPoolCapacity = 120

    private struct ParticleState {
        var position: SIMD2<Float>
        var velocity: SIMD2<Float>
        var baseSize: Float
        var rotation: Float
        var angularVelocity: Float
        var color: SIMD4<Float>
        var phase: Float
        var swayAmplitude: Float
        var swayFrequency: Float
        var seed: Float
        var life: Float
        var maxLife: Float
    }

    private var lock = os_unfair_lock()
    private var currentEffect: ParticleEffect = .none
    private var density: Float = 0.50
    private var particles: [ParticleState] = []
    private var lastUpdateTimestamp: CFTimeInterval = 0
    private var elapsedTime: Float = 0
    private var rngState: UInt64 = 0x5EED_CAFE_1234_5678

    init() {
        particles.reserveCapacity(Self.maxPoolCapacity)
    }

    /// Imposta l'effetto particellare attivo, ripopolando il pool in modo morbido.
    func setEffect(_ effect: ParticleEffect) {
        os_unfair_lock_lock(&lock)
        defer { os_unfair_lock_unlock(&lock) }

        guard effect != currentEffect else { return }
        currentEffect = effect
        particles.removeAll(keepingCapacity: true)

        guard effect != .none else { return }

        let count = min(effect.maxCount, Self.maxPoolCapacity)
        for index in 0..<count {
            particles.append(spawnParticle(for: effect, index: index, initialSpread: true))
        }
    }

    /// Aggiorna continuamente lo slider densità (0.0 ... 1.0) senza mai resettare le posizioni.
    func setDensity(_ newDensity: Float) {
        os_unfair_lock_lock(&lock)
        density = min(max(newDensity, 0.0), 1.0)
        os_unfair_lock_unlock(&lock)
    }

    var activeEffect: ParticleEffect {
        os_unfair_lock_lock(&lock)
        defer { os_unfair_lock_unlock(&lock) }
        return currentEffect
    }

    var activeDensity: Float {
        os_unfair_lock_lock(&lock)
        defer { os_unfair_lock_unlock(&lock) }
        return density
    }

    /// Avanza la simulazione fisica di `dt` e scrive le istanze visibili nel buffer GPU di output.
    /// Restituisce `(instanceCount, globalUniforms)` pronti per il draw instanziato Metal.
    func stepAndSnapshot(
        timestamp: CFTimeInterval,
        into outputBuffer: inout [ParticleInstance],
        outputScale: Float = 1.0
    ) -> (count: Int, globals: ParticleGlobalUniforms) {
        os_unfair_lock_lock(&lock)
        defer { os_unfair_lock_unlock(&lock) }

        let dt: Float
        if lastUpdateTimestamp == 0 {
            dt = 1.0 / 60.0
        } else {
            let rawDelta = Float(max(0.0, timestamp - lastUpdateTimestamp))
            dt = min(rawDelta, 1.0 / 15.0)
        }
        lastUpdateTimestamp = timestamp
        elapsedTime += dt

        let globals = ParticleGlobalUniforms(
            time: elapsedTime,
            density: density,
            blendMode: currentEffect.blendMode.rawValue,
            outputScale: outputScale
        )

        outputBuffer.removeAll(keepingCapacity: true)
        guard currentEffect != .none, density > 0.005, !particles.isEmpty else {
            return (0, globals)
        }

        let maxCount = Float(max(currentEffect.maxCount, 1))
        let effect = currentEffect

        for i in 0..<particles.count {
            updateParticle(&particles[i], effect: effect, dt: dt)

            // Modulazione continua tramite slider densità (docs/SPEC.md §6.1)
            let ti = Float(i) / maxCount
            let densityAlpha = smoothstep(edge0: ti - 0.06, edge1: ti + 0.06, x: density)
            if densityAlpha <= 0.003 {
                continue
            }

            let p = particles[i]
            // Fade morbido ai bordi NDC e all'inizio/fine vita
            let lifeFrac = p.life / max(p.maxLife, 0.01)
            let lifeFade = smoothstep(edge0: 0.0, edge1: 0.12, x: lifeFrac)
                * (1.0 - smoothstep(edge0: 0.88, edge1: 1.0, x: lifeFrac))
            let edgeFadeX = 1.0 - smoothstep(edge0: 0.92, edge1: 1.18, x: abs(p.position.x))
            let edgeFadeY = 1.0 - smoothstep(edge0: 0.92, edge1: 1.18, x: abs(p.position.y))
            let finalAlpha = densityAlpha * lifeFade * edgeFadeX * edgeFadeY

            if finalAlpha <= 0.003 {
                continue
            }

            outputBuffer.append(
                ParticleInstance(
                    position: p.position,
                    size: p.baseSize,
                    rotation: p.rotation,
                    color: p.color,
                    alpha: finalAlpha,
                    phase: p.phase,
                    particleType: effect.rawValue,
                    seed: p.seed
                )
            )
        }

        return (outputBuffer.count, globals)
    }

    /// Cattura uno snapshot istantaneo senza avanzare `dt` (usato per scatto foto ad alta risoluzione).
    func snapshotCurrentState(
        into outputBuffer: inout [ParticleInstance],
        outputScale: Float = 1.0
    ) -> (count: Int, globals: ParticleGlobalUniforms) {
        os_unfair_lock_lock(&lock)
        defer { os_unfair_lock_unlock(&lock) }

        let globals = ParticleGlobalUniforms(
            time: elapsedTime,
            density: density,
            blendMode: currentEffect.blendMode.rawValue,
            outputScale: outputScale
        )

        outputBuffer.removeAll(keepingCapacity: true)
        guard currentEffect != .none, density > 0.005, !particles.isEmpty else {
            return (0, globals)
        }

        let maxCount = Float(max(currentEffect.maxCount, 1))
        for i in 0..<particles.count {
            let ti = Float(i) / maxCount
            let densityAlpha = smoothstep(edge0: ti - 0.06, edge1: ti + 0.06, x: density)
            if densityAlpha <= 0.003 { continue }

            let p = particles[i]
            let lifeFrac = p.life / max(p.maxLife, 0.01)
            let lifeFade = smoothstep(edge0: 0.0, edge1: 0.12, x: lifeFrac)
                * (1.0 - smoothstep(edge0: 0.88, edge1: 1.0, x: lifeFrac))
            let edgeFadeX = 1.0 - smoothstep(edge0: 0.92, edge1: 1.18, x: abs(p.position.x))
            let edgeFadeY = 1.0 - smoothstep(edge0: 0.92, edge1: 1.18, x: abs(p.position.y))
            let finalAlpha = densityAlpha * lifeFade * edgeFadeX * edgeFadeY
            if finalAlpha <= 0.003 { continue }

            outputBuffer.append(
                ParticleInstance(
                    position: p.position,
                    size: p.baseSize,
                    rotation: p.rotation,
                    color: p.color,
                    alpha: finalAlpha,
                    phase: p.phase,
                    particleType: currentEffect.rawValue,
                    seed: p.seed
                )
            )
        }
        return (outputBuffer.count, globals)
    }

    // MARK: - Fisica per Effetto (docs/SPEC.md §6.2)

    private func updateParticle(_ p: inout ParticleState, effect: ParticleEffect, dt: Float) {
        p.life += dt
        p.phase += dt

        switch effect {
        case .none:
            return
        case .star:
            p.position += p.velocity * dt
            p.rotation += p.angularVelocity * dt
        case .snow:
            let wind = sin(p.phase * p.swayFrequency) * p.swayAmplitude
            p.position.x += (p.velocity.x + wind) * dt
            p.position.y += p.velocity.y * dt
            p.rotation += p.angularVelocity * dt
        case .light:
            let drift = cos(p.phase * p.swayFrequency) * p.swayAmplitude
            p.position.x += (p.velocity.x + drift) * dt
            p.position.y += p.velocity.y * dt
        case .mapleLeaf:
            let glide = sin(p.phase * p.swayFrequency) * p.swayAmplitude
            p.position.x += (p.velocity.x + glide) * dt
            p.position.y += p.velocity.y * dt
            p.rotation += p.angularVelocity * dt
        case .heart:
            let sway = sin(p.phase * p.swayFrequency) * p.swayAmplitude
            p.position.x += (p.velocity.x + sway) * dt
            p.position.y += p.velocity.y * dt
            p.rotation = sin(p.phase * 1.8) * 0.28
        case .butterfly:
            let waveX = sin(p.phase * p.swayFrequency) * p.swayAmplitude
            let waveY = cos(p.phase * p.swayFrequency * 0.7) * (p.swayAmplitude * 0.45)
            let vx = p.velocity.x + waveX
            let vy = p.velocity.y + waveY
            p.position.x += vx * dt
            p.position.y += vy * dt
            // Orienta la farfalla lungo la tangente del volo (+y = testa farfalla)
            p.rotation = atan2(vy, vx) - (.pi * 0.5)
        case .flower:
            let breeze = sin(p.phase * p.swayFrequency) * p.swayAmplitude
            p.position.x += (p.velocity.x + breeze) * dt
            p.position.y += p.velocity.y * dt
            p.rotation += p.angularVelocity * dt
        case .clover:
            let sway = sin(p.phase * p.swayFrequency) * p.swayAmplitude
            p.position.x += (p.velocity.x + sway) * dt
            p.position.y += p.velocity.y * dt
            p.rotation += p.angularVelocity * dt
        }

        // Respawn morbido quando esce dallo schermo o esaurisce la durata
        let outOfBounds = abs(p.position.x) > 1.24 || abs(p.position.y) > 1.24
        if outOfBounds || p.life >= p.maxLife {
            p = spawnParticle(for: effect, index: 0, initialSpread: false)
        }
    }

    private func spawnParticle(for effect: ParticleEffect, index: Int, initialSpread: Bool) -> ParticleState {
        let palette = effect.palette
        let color = palette.isEmpty
            ? SIMD4<Float>(1, 1, 1, 1)
            : palette[Int(nextUnitFloat() * Float(palette.count)) % palette.count]

        // Convertiamo la frazione del lato 1:1 in semi-lato NDC (lato schermo NDC = 2.0 -> semi-lato = frazione * 1.0)
        let sizeFrac = randomIn(effect.sizeRange)
        let halfNDC = sizeFrac
        let phase = randomIn(0.0...(Float.pi * 2.0))
        let seed = nextUnitFloat()

        switch effect {
        case .none:
            return ParticleState(
                position: .zero, velocity: .zero, baseSize: 0, rotation: 0,
                angularVelocity: 0, color: color, phase: 0, swayAmplitude: 0,
                swayFrequency: 0, seed: 0, life: 0, maxLife: 1
            )
        case .star:
            let pos = SIMD2<Float>(randomIn(-0.98...0.98), randomIn(-0.98...0.98))
            let vel = SIMD2<Float>(randomIn(-0.05...0.05), randomIn(-0.06...0.08))
            let maxLife = randomIn(4.5...9.0)
            return ParticleState(
                position: pos, velocity: vel, baseSize: halfNDC,
                rotation: randomIn(0...(Float.pi * 2)), angularVelocity: randomIn(-0.6...0.6),
                color: color, phase: phase, swayAmplitude: 0, swayFrequency: 0,
                seed: seed, life: initialSpread ? randomIn(0...maxLife) : 0, maxLife: maxLife
            )
        case .snow:
            let pos = SIMD2<Float>(
                randomIn(-1.05...1.05),
                initialSpread ? randomIn(-1.05...1.05) : randomIn(1.04...1.18)
            )
            let vel = SIMD2<Float>(randomIn(-0.04...0.04), -randomIn(0.28...0.72)) // scala NDC (2x UV)
            let maxLife = randomIn(5.0...10.0)
            return ParticleState(
                position: pos, velocity: vel, baseSize: halfNDC,
                rotation: randomIn(0...(Float.pi * 2)), angularVelocity: randomIn(-1.2...1.2),
                color: color, phase: phase, swayAmplitude: 0.12, swayFrequency: 1.4 * 2.0 * .pi * 0.25,
                seed: seed, life: initialSpread ? randomIn(0...(maxLife * 0.7)) : 0, maxLife: maxLife
            )
        case .light:
            let pos = SIMD2<Float>(
                randomIn(-0.95...0.95),
                initialSpread ? randomIn(-0.95...0.95) : randomIn(-1.14...(-0.95))
            )
            let vel = SIMD2<Float>(randomIn(-0.06...0.06), randomIn(0.06...0.24))
            let maxLife = randomIn(5.5...11.0)
            return ParticleState(
                position: pos, velocity: vel, baseSize: halfNDC,
                rotation: 0, angularVelocity: 0,
                color: color, phase: phase, swayAmplitude: 0.08, swayFrequency: 1.1,
                seed: seed, life: initialSpread ? randomIn(0...maxLife) : 0, maxLife: maxLife
            )
        case .mapleLeaf:
            let pos = SIMD2<Float>(
                randomIn(-1.05...1.05),
                initialSpread ? randomIn(-1.0...1.0) : randomIn(1.06...1.18)
            )
            let vel = SIMD2<Float>(randomIn(-0.06...0.06), -randomIn(0.32...0.60))
            let maxLife = randomIn(5.5...9.5)
            return ParticleState(
                position: pos, velocity: vel, baseSize: halfNDC,
                rotation: randomIn(0...(Float.pi * 2)), angularVelocity: randomIn(-1.8...1.8),
                color: color, phase: phase, swayAmplitude: 0.28, swayFrequency: 1.8,
                seed: seed, life: initialSpread ? randomIn(0...(maxLife * 0.7)) : 0, maxLife: maxLife
            )
        case .heart:
            let pos = SIMD2<Float>(
                randomIn(-0.98...0.98),
                initialSpread ? randomIn(-1.0...1.0) : randomIn(-1.16...(-1.02))
            )
            let vel = SIMD2<Float>(randomIn(-0.04...0.04), randomIn(0.24...0.56))
            let maxLife = randomIn(4.5...8.5)
            return ParticleState(
                position: pos, velocity: vel, baseSize: halfNDC,
                rotation: 0, angularVelocity: 0,
                color: color, phase: phase, swayAmplitude: 0.16, swayFrequency: 2.0,
                seed: seed, life: initialSpread ? randomIn(0...(maxLife * 0.7)) : 0, maxLife: maxLife
            )
        case .butterfly:
            let spawnLeft = nextUnitFloat() < 0.5
            let pos = SIMD2<Float>(
                initialSpread ? randomIn(-0.95...0.95) : (spawnLeft ? -1.12 : 1.12),
                initialSpread ? randomIn(-0.95...0.95) : randomIn(-0.95...0.25)
            )
            let dirX: Float = initialSpread ? (nextUnitFloat() < 0.5 ? 1 : -1) : (spawnLeft ? 1 : -1)
            let vel = SIMD2<Float>(dirX * randomIn(0.14...0.32), randomIn(0.16...0.44))
            let maxLife = randomIn(6.0...11.0)
            return ParticleState(
                position: pos, velocity: vel, baseSize: halfNDC,
                rotation: 0, angularVelocity: 0,
                color: color, phase: phase, swayAmplitude: 0.24, swayFrequency: 2.2,
                seed: seed, life: initialSpread ? randomIn(0...(maxLife * 0.6)) : 0, maxLife: maxLife
            )
        case .flower:
            let pos = SIMD2<Float>(
                initialSpread ? randomIn(-1.05...1.05) : randomIn(-1.15...0.85),
                initialSpread ? randomIn(-1.05...1.05) : randomIn(1.04...1.18)
            )
            let vel = SIMD2<Float>(randomIn(0.12...0.28), -randomIn(0.28...0.52))
            let maxLife = randomIn(5.0...9.0)
            return ParticleState(
                position: pos, velocity: vel, baseSize: halfNDC,
                rotation: randomIn(0...(Float.pi * 2)), angularVelocity: randomIn(-1.5...1.5),
                color: color, phase: phase, swayAmplitude: 0.14, swayFrequency: 1.6,
                seed: seed, life: initialSpread ? randomIn(0...(maxLife * 0.7)) : 0, maxLife: maxLife
            )
        case .clover:
            let pos = SIMD2<Float>(
                randomIn(-1.02...1.02),
                initialSpread ? randomIn(-1.0...1.0) : randomIn(1.05...1.18)
            )
            let vel = SIMD2<Float>(randomIn(-0.04...0.04), -randomIn(0.20...0.44))
            let maxLife = randomIn(6.0...10.5)
            return ParticleState(
                position: pos, velocity: vel, baseSize: halfNDC,
                rotation: randomIn(0...(Float.pi * 2)), angularVelocity: randomIn(-1.3...1.3),
                color: color, phase: phase, swayAmplitude: 0.20, swayFrequency: 1.5,
                seed: seed, life: initialSpread ? randomIn(0...(maxLife * 0.7)) : 0, maxLife: maxLife
            )
        }
    }

    // MARK: - Utilità Matematiche & PRNG XorShift64

    private func smoothstep(edge0: Float, edge1: Float, x: Float) -> Float {
        let denom = max(edge1 - edge0, 1e-5)
        let t = min(max((x - edge0) / denom, 0.0), 1.0)
        return t * t * (3.0 - 2.0 * t)
    }

    private func nextUnitFloat() -> Float {
        rngState ^= rngState << 13
        rngState ^= rngState >> 7
        rngState ^= rngState << 17
        let value = Double(rngState & 0x00FF_FFFF) / Double(0x0100_0000)
        return Float(value)
    }

    private func randomIn(_ range: ClosedRange<Float>) -> Float {
        range.lowerBound + nextUnitFloat() * (range.upperBound - range.lowerBound)
    }
}
