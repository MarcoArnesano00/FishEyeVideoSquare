import AVFoundation
import CoreMedia
import CoreVideo
import Foundation
import Metal
import MetalKit
import os
import QuartzCore
import UIKit

/// Renderer Metal unificato 60 fps (zero-copy `CVMetalTextureCache` + triple buffering).
/// Lo stesso pipeline shader alimenta preview live `MTKView`, registrazione video offscreen `AVAssetWriter`,
/// cattura foto (standalone e durante registrazione) ed editing/export foto importate da `PhotosPicker`.
final class MetalCameraRenderer: NSObject, MTKViewDelegate {
    let device: MTLDevice
    let commandQueue: MTLCommandQueue
    let particleSystem = ParticleSystem()

    private let fisheyePipelineState: MTLRenderPipelineState
    private let particlePremultPipelineState: MTLRenderPipelineState
    private let particleAdditivePipelineState: MTLRenderPipelineState
    private let dummyTexture1x1: MTLTexture
    private var textureCache: CVMetalTextureCache?

    /// Ring di MTLBuffer (6 slot * 5760 byte) per le istanze particellari: evita il limite 4 KB di `setVertexBytes`
    /// e previene data-race tra preview live, offscreen video e scatto foto concorrenti.
    private let particleRingBuffers: [MTLBuffer]
    private var particleRingIndex: Int = 0
    private var ringLock = os_unfair_lock()

    /// Triple buffering semaphore per evitare stalli GPU e picchi VRAM (Governance §3.2).
    private let inFlightSemaphore = DispatchSemaphore(value: 3)

    private var stateLock = os_unfair_lock()
    private var activeLens: FisheyeLens = .defaultLens
    private var activeFilter: ColorFilter = .none
    private var previewRotationSteps: UInt32 = 1
    private var isFrontCameraMirrored: Bool = false

    /// Frame camera corrente (zero-copy CVPixelBuffer 420f)
    private var latestCameraPixelBuffer: CVPixelBuffer?
    private var latestSourceAspect: Float = 16.0 / 9.0

    /// Modalità foto importata (se valorizzata, la preview mostra la foto importata live nello stesso shader)
    private var importedTexture: MTLTexture?
    private var importedSourceAspect: Float = 1.0

    /// Buffer riutilizzabile CPU -> GPU per le istanze particellari
    private var particleScratch: [ParticleInstance] = []
    private var startTime: CFTimeInterval = CACurrentMediaTime()
    private var frameCounter: UInt64 = 0

    /// Flag atomico per scatto foto istantaneo durante registrazione video attiva (zero drop frame)
    private var pendingInRecordingPhotoHandler: ((Data?) -> Void)?
    private let snapshotEncodeQueue = DispatchQueue(label: "com.fisheyevideo.snapshotEncode", qos: .userInitiated)

    init?() {
        FisheyeFilterUniforms.verifyLayout()
        ParticleInstance.verifyLayout()
        ParticleGlobalUniforms.verifyLayout()

        guard let device = MTLCreateSystemDefaultDevice(),
              let commandQueue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else {
            return nil
        }

        self.device = device
        self.commandQueue = commandQueue
        self.particleScratch.reserveCapacity(ParticleSystem.maxPoolCapacity)

        // Crea cache zero-copy CVMetalTextureCache
        var cache: CVMetalTextureCache?
        CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &cache)
        self.textureCache = cache

        // Texture placeholder 1x1 (per garantire slot texture sempre legati in modo valido)
        let dummyDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm,
            width: 1,
            height: 1,
            mipmapped: false
        )
        dummyDesc.usage = .shaderRead
        dummyDesc.storageMode = .shared
        guard let dummy = device.makeTexture(descriptor: dummyDesc) else { return nil }
        var blackPixel: UInt32 = 0xFF00_0000
        dummy.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &blackPixel, bytesPerRow: 4)
        self.dummyTexture1x1 = dummy

        // Pre-alloca ring di 6 buffer particellari GPU (6 * 120 * 48 B = 34.5 KB)
        let particleBufferSize = ParticleSystem.maxPoolCapacity * MemoryLayout<ParticleInstance>.stride
        var ring: [MTLBuffer] = []
        ring.reserveCapacity(6)
        for _ in 0..<6 {
            guard let buf = device.makeBuffer(length: particleBufferSize, options: .storageModeShared) else {
                return nil
            }
            ring.append(buf)
        }
        self.particleRingBuffers = ring

        // Pipeline 1: Fisheye + 9 Filtri Colore
        guard let fisheyeVert = library.makeFunction(name: "fisheyeVertexShader"),
              let fisheyeFrag = library.makeFunction(name: "fisheyeFragmentShader"),
              let particleVert = library.makeFunction(name: "particleVertexShader"),
              let particleFrag = library.makeFunction(name: "particleFragmentShader") else {
            return nil
        }

        let fisheyeDesc = MTLRenderPipelineDescriptor()
        fisheyeDesc.vertexFunction = fisheyeVert
        fisheyeDesc.fragmentFunction = fisheyeFrag
        fisheyeDesc.colorAttachments[0].pixelFormat = .bgra8Unorm

        // Pipeline 2a: Particelle Premultiplied Alpha
        let premultDesc = MTLRenderPipelineDescriptor()
        premultDesc.vertexFunction = particleVert
        premultDesc.fragmentFunction = particleFrag
        premultDesc.colorAttachments[0].pixelFormat = .bgra8Unorm
        premultDesc.colorAttachments[0].isBlendingEnabled = true
        premultDesc.colorAttachments[0].rgbBlendOperation = .add
        premultDesc.colorAttachments[0].alphaBlendOperation = .add
        premultDesc.colorAttachments[0].sourceRGBBlendFactor = .one
        premultDesc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        premultDesc.colorAttachments[0].sourceAlphaBlendFactor = .one
        premultDesc.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha

        // Pipeline 2b: Particelle Additive (Star, Light)
        let additiveDesc = MTLRenderPipelineDescriptor()
        additiveDesc.vertexFunction = particleVert
        additiveDesc.fragmentFunction = particleFrag
        additiveDesc.colorAttachments[0].pixelFormat = .bgra8Unorm
        additiveDesc.colorAttachments[0].isBlendingEnabled = true
        additiveDesc.colorAttachments[0].rgbBlendOperation = .add
        additiveDesc.colorAttachments[0].alphaBlendOperation = .add
        additiveDesc.colorAttachments[0].sourceRGBBlendFactor = .one
        additiveDesc.colorAttachments[0].destinationRGBBlendFactor = .one
        additiveDesc.colorAttachments[0].sourceAlphaBlendFactor = .zero
        additiveDesc.colorAttachments[0].destinationAlphaBlendFactor = .one

        do {
            self.fisheyePipelineState = try device.makeRenderPipelineState(descriptor: fisheyeDesc)
            self.particlePremultPipelineState = try device.makeRenderPipelineState(descriptor: premultDesc)
            self.particleAdditivePipelineState = try device.makeRenderPipelineState(descriptor: additiveDesc)
        } catch {
            return nil
        }

        super.init()
    }

    // MARK: - Configurazione Stato Ottico & Input

    func updateOpticalState(
        lens: FisheyeLens,
        filter: ColorFilter,
        particleEffect: ParticleEffect,
        particleDensity: Float
    ) {
        os_unfair_lock_lock(&stateLock)
        activeLens = lens
        activeFilter = filter
        os_unfair_lock_unlock(&stateLock)

        particleSystem.setEffect(particleEffect)
        particleSystem.setDensity(particleDensity)
    }

    func updateCameraGeometry(previewRotationSteps: UInt32, isMirrored: Bool) {
        os_unfair_lock_lock(&stateLock)
        self.previewRotationSteps = previewRotationSteps % 4
        self.isFrontCameraMirrored = isMirrored
        os_unfair_lock_unlock(&stateLock)
    }

    /// Riceve il pixel buffer `420f` direttamente da `cameraQueue` (zero copie CPU).
    func ingestCameraFrame(_ pixelBuffer: CVPixelBuffer) {
        let width = Float(CVPixelBufferGetWidth(pixelBuffer))
        let height = Float(max(CVPixelBufferGetHeight(pixelBuffer), 1))
        os_unfair_lock_lock(&stateLock)
        latestCameraPixelBuffer = pixelBuffer
        latestSourceAspect = width / height
        os_unfair_lock_unlock(&stateLock)
    }

    /// Imposta o rimuove una foto importata per l'anteprima live nell'editor `ImportedPhotoEditorView`.
    func setImportedImage(_ uiImage: UIImage?) {
        guard let uiImage = uiImage, let cgImage = uiImage.cgImage else {
            os_unfair_lock_lock(&stateLock)
            importedTexture = nil
            importedSourceAspect = 1.0
            os_unfair_lock_unlock(&stateLock)
            return
        }

        let loader = MTKTextureLoader(device: device)
        let options: [MTKTextureLoader.Option: Any] = [
            .SRGB: false,
            .textureUsage: NSNumber(value: MTLTextureUsage.shaderRead.rawValue),
            .textureStorageMode: NSNumber(value: MTLStorageMode.shared.rawValue)
        ]

        if let texture = try? loader.newTexture(cgImage: cgImage, options: options) {
            let aspect = Float(texture.width) / Float(max(texture.height, 1))
            os_unfair_lock_lock(&stateLock)
            importedTexture = texture
            importedSourceAspect = aspect
            os_unfair_lock_unlock(&stateLock)
        }
    }

    /// Prenota uno scatto foto istantaneo al frame GPU immediatamente successivo durante la registrazione video.
    func requestInRecordingPhotoSnapshot(completion: @escaping (Data?) -> Void) {
        os_unfair_lock_lock(&stateLock)
        pendingInRecordingPhotoHandler = completion
        os_unfair_lock_unlock(&stateLock)
    }

    /// Svuota esplicitamente la cache texture (es. su memory warning o passaggio in background).
    func flushTextureCache() {
        if let cache = textureCache {
            CVMetalTextureCacheFlush(cache, 0)
        }
    }

    // MARK: - MTKViewDelegate (Preview Live 60 fps)

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        // Il mirino 1:1 usa dimensioni drawable dinamiche direttamente in draw(in:).
    }

    func draw(in view: MTKView) {
        // Non bloccare il Main Thread se la GPU è satura: salta pulitamente il frame preview
        guard inFlightSemaphore.wait(timeout: .now()) == .success else { return }

        guard let drawable = view.currentDrawable,
              let renderPassDesc = view.currentRenderPassDescriptor,
              let commandBuffer = commandQueue.makeCommandBuffer() else {
            inFlightSemaphore.signal()
            return
        }

        let now = CACurrentMediaTime()
        let elapsed = Float(now - startTime)

        os_unfair_lock_lock(&stateLock)
        let lens = activeLens
        let filter = activeFilter
        let rotSteps = previewRotationSteps
        let mirrored = isFrontCameraMirrored
        let cameraPB = latestCameraPixelBuffer
        let cameraAspect = latestSourceAspect
        let importedTex = importedTexture
        let importedAspect = importedSourceAspect
        os_unfair_lock_unlock(&stateLock)

        let drawableSide = Float(max(view.drawableSize.width, view.drawableSize.height))

        // Se è caricata una foto importata, renderizza quella nello stesso shader; altrimenti feed camera live
        var retainedCVTextures: [CVMetalTexture] = []
        let texY: MTLTexture
        let texCbCr: MTLTexture
        let texRGBA: MTLTexture
        let isYUV: Bool
        let uniforms: FisheyeFilterUniforms

        if let importedTex = importedTex {
            isYUV = false
            texY = dummyTexture1x1
            texCbCr = dummyTexture1x1
            texRGBA = importedTex
            uniforms = FisheyeFilterUniforms.make(
                lens: lens,
                filter: filter,
                sourceAspect: importedAspect,
                rotationSteps: 0,
                mirrorHorizontal: false,
                isYUV: false,
                outputSide: drawableSide,
                time: elapsed
            )
        } else if let cameraPB = cameraPB,
                  let (yTex, cbcrTex, cvRefs) = makeYUVTextures(from: cameraPB) {
            isYUV = true
            texY = yTex
            texCbCr = cbcrTex
            texRGBA = dummyTexture1x1
            retainedCVTextures = cvRefs
            uniforms = FisheyeFilterUniforms.make(
                lens: lens,
                filter: filter,
                sourceAspect: cameraAspect,
                rotationSteps: rotSteps,
                mirrorHorizontal: mirrored,
                isYUV: isYUV,
                outputSide: drawableSide,
                time: elapsed
            )
        } else {
            inFlightSemaphore.signal()
            return
        }

        var localUniforms = uniforms
        let (particleCount, particleGlobals) = particleSystem.stepAndSnapshot(
            timestamp: now,
            into: &particleScratch,
            outputScale: 1.0
        )

        renderPassDesc.colorAttachments[0].loadAction = .clear
        renderPassDesc.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 1)
        renderPassDesc.colorAttachments[0].storeAction = .store

        encodeUnifiedPass(
            commandBuffer: commandBuffer,
            renderPassDescriptor: renderPassDesc,
            texY: texY,
            texCbCr: texCbCr,
            texRGBA: texRGBA,
            uniforms: &localUniforms,
            particles: particleScratch,
            particleCount: particleCount,
            particleGlobals: particleGlobals
        )

        commandBuffer.present(drawable)

        frameCounter &+= 1
        let shouldFlush = (frameCounter % 30 == 0)

        commandBuffer.addCompletedHandler { [weak self] _ in
            // Mantiene vivi i riferimenti CVMetalTexture fino al termine effettivo della GPU
            _ = retainedCVTextures.count
            if shouldFlush {
                self?.flushTextureCache()
            }
            self?.inFlightSemaphore.signal()
        }

        commandBuffer.commit()
    }

    // MARK: - Offscreen Render per Registrazione Video 1:1 Zero-Copy + In-Recording Photo

    /// Renderizza il frame camera corrente direttamente in un `CVPixelBuffer` del `CVPixelBufferPool`
    /// e invia il buffer a `VideoRecorder` ESCLUSIVAMENTE dentro `commandBuffer.addCompletedHandler`.
    func renderOffscreenVideoFrame(
        cameraPixelBuffer: CVPixelBuffer,
        presentationTime: CMTime,
        captureRotationSteps: UInt32,
        isMirrored: Bool,
        recorder: VideoRecorder
    ) {
        guard let outputPixelBuffer = recorder.dequeuePixelBuffer() else { return }

        guard let (yTex, cbcrTex, inputCVRefs) = makeYUVTextures(from: cameraPixelBuffer),
              let (destTex, outputCVRef) = makeBGRATexture(from: outputPixelBuffer),
              let commandBuffer = commandQueue.makeCommandBuffer() else {
            return
        }

        let now = CACurrentMediaTime()
        let elapsed = Float(now - startTime)
        let width = Float(CVPixelBufferGetWidth(cameraPixelBuffer))
        let height = Float(max(CVPixelBufferGetHeight(cameraPixelBuffer), 1))
        let outSide = Float(CVPixelBufferGetWidth(outputPixelBuffer))

        os_unfair_lock_lock(&stateLock)
        let lens = activeLens
        let filter = activeFilter
        let inRecPhotoHandler = pendingInRecordingPhotoHandler
        pendingInRecordingPhotoHandler = nil
        os_unfair_lock_unlock(&stateLock)

        var uniforms = FisheyeFilterUniforms.make(
            lens: lens,
            filter: filter,
            sourceAspect: width / height,
            rotationSteps: captureRotationSteps,
            mirrorHorizontal: isMirrored,
            isYUV: true,
            outputSide: outSide,
            time: elapsed
        )

        var snapshotParticles: [ParticleInstance] = []
        snapshotParticles.reserveCapacity(ParticleSystem.maxPoolCapacity)
        let (particleCount, particleGlobals) = particleSystem.snapshotCurrentState(
            into: &snapshotParticles,
            outputScale: outSide / 1080.0
        )

        let passDesc = MTLRenderPassDescriptor()
        passDesc.colorAttachments[0].texture = destTex
        passDesc.colorAttachments[0].loadAction = .clear
        passDesc.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 1)
        passDesc.colorAttachments[0].storeAction = .store

        encodeUnifiedPass(
            commandBuffer: commandBuffer,
            renderPassDescriptor: passDesc,
            texY: yTex,
            texCbCr: texCbCr,
            texRGBA: dummyTexture1x1,
            uniforms: &uniforms,
            particles: snapshotParticles,
            particleCount: particleCount,
            particleGlobals: particleGlobals
        )

        // Regola d'Oro Sync Audio/Video (Governance §3.3): append SOLO a completamento GPU!
        commandBuffer.addCompletedHandler { [weak self, weak recorder] _ in
            _ = inputCVRefs.count
            _ = outputCVRef

            // Se l'utente ha premuto Scatto Foto durante la registrazione, copia velocemente i byte BGRA
            // e codifica il JPEG su coda background senza bloccare l'append video (0 drop frame!)
            if let photoHandler = inRecPhotoHandler,
               let rawSnapshot = Self.copyBGRAPixelBufferBytes(outputPixelBuffer) {
                self?.snapshotEncodeQueue.async {
                    let jpegData = Self.encodeJPEG(fromBGRAData: rawSnapshot.data,
                                                   width: rawSnapshot.width,
                                                   height: rawSnapshot.height,
                                                   bytesPerRow: rawSnapshot.bytesPerRow,
                                                   quality: 0.94)
                    photoHandler(jpegData)
                }
            }

            recorder?.appendRenderedPixelBuffer(outputPixelBuffer, presentationTime: presentationTime)
        }

        commandBuffer.commit()
    }

    // MARK: - Offscreen Render per Foto Standalone (Alta Risoluzione) & Foto Importata

    /// Renderizza un `CVPixelBuffer` (da `AVCapturePhotoOutput` o live feed) alla risoluzione quadrata `sideLength`
    /// applicando esattamente lente, filtro e stato particellare correnti.
    func renderStillPhotoJPEG(
        from pixelBuffer: CVPixelBuffer,
        sideLength: Int,
        rotationSteps: UInt32,
        isMirrored: Bool,
        completion: @escaping (Data?) -> Void
    ) {
        snapshotEncodeQueue.async { [weak self] in
            guard let self = self else {
                completion(nil)
                return
            }

            let pixelFormat = CVPixelBufferGetPixelFormatType(pixelBuffer)
            let isYUV = (pixelFormat == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange ||
                         pixelFormat == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange)

            var retainedRefs: [CVMetalTexture] = []
            let texY: MTLTexture
            let texCbCr: MTLTexture
            let texRGBA: MTLTexture

            if isYUV {
                guard let (y, cbcr, refs) = self.makeYUVTextures(from: pixelBuffer) else {
                    completion(nil)
                    return
                }
                texY = y
                texCbCr = cbcr
                texRGBA = self.dummyTexture1x1
                retainedRefs = refs
            } else {
                guard let (bgra, ref) = self.makeBGRATexture(from: pixelBuffer) else {
                    completion(nil)
                    return
                }
                texY = self.dummyTexture1x1
                texCbCr = self.dummyTexture1x1
                texRGBA = bgra
                retainedRefs = [ref]
            }

            let srcW = Float(CVPixelBufferGetWidth(pixelBuffer))
            let srcH = Float(max(CVPixelBufferGetHeight(pixelBuffer), 1))

            let jpeg = self.renderOffscreenToJPEG(
                texY: texY,
                texCbCr: texCbCr,
                texRGBA: texRGBA,
                isYUV: isYUV,
                sourceAspect: srcW / srcH,
                rotationSteps: rotationSteps,
                isMirrored: isMirrored,
                sideLength: sideLength,
                includeParticles: true
            )
            _ = retainedRefs.count
            completion(jpeg)
        }
    }

    /// Cattura un fermo immagine sincrono dall'ultimo frame live della fotocamera (modalità zero-shutter-lag).
    func captureLatestLiveFrameJPEG(
        sideLength: Int,
        rotationSteps: UInt32,
        isMirrored: Bool,
        completion: @escaping (Data?) -> Void
    ) {
        os_unfair_lock_lock(&stateLock)
        let pb = latestCameraPixelBuffer
        os_unfair_lock_unlock(&stateLock)

        guard let pixelBuffer = pb else {
            completion(nil)
            return
        }
        renderStillPhotoJPEG(
            from: pixelBuffer,
            sideLength: sideLength,
            rotationSteps: rotationSteps,
            isMirrored: isMirrored,
            completion: completion
        )
    }

    /// Esporta la foto importata attualmente caricata con lente, filtro e particelle applicate dallo stesso shader.
    func exportImportedPhotoJPEG(sideLength: Int, completion: @escaping (Data?) -> Void) {
        os_unfair_lock_lock(&stateLock)
        let tex = importedTexture
        let aspect = importedSourceAspect
        os_unfair_lock_unlock(&stateLock)

        guard let texture = tex else {
            completion(nil)
            return
        }

        snapshotEncodeQueue.async { [weak self] in
            guard let self = self else {
                completion(nil)
                return
            }
            let targetSide = min(sideLength, max(min(texture.width, texture.height), 480))
            let finalSide = max(targetSide, min(sideLength, 2048))
            let jpeg = self.renderOffscreenToJPEG(
                texY: self.dummyTexture1x1,
                texCbCr: self.dummyTexture1x1,
                texRGBA: texture,
                isYUV: false,
                sourceAspect: aspect,
                rotationSteps: 0,
                isMirrored: false,
                sideLength: finalSide,
                includeParticles: true
            )
            completion(jpeg)
        }
    }

    /// Renderizza una miniatura quadrata WYSIWYG per una lente specifica usando l'immagine di riferimento.
    func renderLensThumbnail(referenceTexture: MTLTexture, lens: FisheyeLens, sideLength: Int = 180) -> UIImage? {
        let outDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm,
            width: sideLength,
            height: sideLength,
            mipmapped: false
        )
        outDesc.usage = [.renderTarget, .shaderRead]
        outDesc.storageMode = .shared

        guard let outTex = device.makeTexture(descriptor: outDesc),
              let commandBuffer = commandQueue.makeCommandBuffer() else {
            return nil
        }

        let aspect = Float(referenceTexture.width) / Float(max(referenceTexture.height, 1))
        var uniforms = FisheyeFilterUniforms.make(
            lens: lens,
            filter: .none,
            sourceAspect: aspect,
            rotationSteps: 0,
            mirrorHorizontal: false,
            isYUV: false,
            outputSide: Float(sideLength),
            time: 0
        )

        let passDesc = MTLRenderPassDescriptor()
        passDesc.colorAttachments[0].texture = outTex
        passDesc.colorAttachments[0].loadAction = .clear
        passDesc.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 1)
        passDesc.colorAttachments[0].storeAction = .store

        encodeUnifiedPass(
            commandBuffer: commandBuffer,
            renderPassDescriptor: passDesc,
            texY: dummyTexture1x1,
            texCbCr: dummyTexture1x1,
            texRGBA: referenceTexture,
            uniforms: &uniforms,
            particles: [],
            particleCount: 0,
            particleGlobals: ParticleGlobalUniforms()
        )

        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        return Self.makeUIImage(fromSharedBGRATexture: outTex)
    }

    // MARK: - Core Render Pass Encoder

    private func encodeUnifiedPass(
        commandBuffer: MTLCommandBuffer,
        renderPassDescriptor: MTLRenderPassDescriptor,
        texY: MTLTexture,
        texCbCr: MTLTexture,
        texRGBA: MTLTexture,
        uniforms: inout FisheyeFilterUniforms,
        particles: [ParticleInstance],
        particleCount: Int,
        particleGlobals: ParticleGlobalUniforms
    ) {
        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDescriptor) else {
            return
        }

        // Sub-pass 1: Quad full-screen Fisheye + Filtri Colore
        encoder.setRenderPipelineState(fisheyePipelineState)
        encoder.setFragmentTexture(texY, index: 0)
        encoder.setFragmentTexture(texCbCr, index: 1)
        encoder.setFragmentTexture(texRGBA, index: 2)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<FisheyeFilterUniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)

        // Sub-pass 2: Particelle GPU Instanced nello stesso render pass (0 render target extra)
        if particleCount > 0 {
            let clampedCount = min(particleCount, ParticleSystem.maxPoolCapacity)
            let pipeline = (particleGlobals.blendMode == ParticleBlendMode.additive.rawValue)
                ? particleAdditivePipelineState
                : particlePremultPipelineState

            let particleBuffer = nextParticleRingBuffer()
            let byteCount = clampedCount * MemoryLayout<ParticleInstance>.stride
            particles.withUnsafeBytes { rawPtr in
                if let baseAddress = rawPtr.baseAddress {
                    memcpy(particleBuffer.contents(), baseAddress, byteCount)
                }
            }

            var globals = particleGlobals
            encoder.setRenderPipelineState(pipeline)
            encoder.setVertexBuffer(particleBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&globals, length: MemoryLayout<ParticleGlobalUniforms>.stride, index: 1)
            encoder.setFragmentBytes(&globals, length: MemoryLayout<ParticleGlobalUniforms>.stride, index: 1)
            encoder.drawPrimitives(
                type: .triangleStrip,
                vertexStart: 0,
                vertexCount: 4,
                instanceCount: clampedCount
            )
        }

        encoder.endEncoding()
    }

    private func nextParticleRingBuffer() -> MTLBuffer {
        os_unfair_lock_lock(&ringLock)
        let buffer = particleRingBuffers[particleRingIndex]
        particleRingIndex = (particleRingIndex + 1) % particleRingBuffers.count
        os_unfair_lock_unlock(&ringLock)
        return buffer
    }

    // MARK: - Helper Zero-Copy Texture & Readback JPEG

    private func renderOffscreenToJPEG(
        texY: MTLTexture,
        texCbCr: MTLTexture,
        texRGBA: MTLTexture,
        isYUV: Bool,
        sourceAspect: Float,
        rotationSteps: UInt32,
        isMirrored: Bool,
        sideLength: Int,
        includeParticles: Bool
    ) -> Data? {
        let clampedSide = max(min(sideLength, 4096), 256)
        let outDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm,
            width: clampedSide,
            height: clampedSide,
            mipmapped: false
        )
        outDesc.usage = [.renderTarget, .shaderRead]
        outDesc.storageMode = .shared

        guard let outTex = device.makeTexture(descriptor: outDesc),
              let commandBuffer = commandQueue.makeCommandBuffer() else {
            return nil
        }

        os_unfair_lock_lock(&stateLock)
        let lens = activeLens
        let filter = activeFilter
        os_unfair_lock_unlock(&stateLock)

        let elapsed = Float(CACurrentMediaTime() - startTime)
        var uniforms = FisheyeFilterUniforms.make(
            lens: lens,
            filter: filter,
            sourceAspect: sourceAspect,
            rotationSteps: rotationSteps,
            mirrorHorizontal: isMirrored,
            isYUV: isYUV,
            outputSide: Float(clampedSide),
            time: elapsed
        )

        var snapshotParticles: [ParticleInstance] = []
        var particleCount = 0
        var particleGlobals = ParticleGlobalUniforms()
        if includeParticles {
            snapshotParticles.reserveCapacity(ParticleSystem.maxPoolCapacity)
            let snap = particleSystem.snapshotCurrentState(
                into: &snapshotParticles,
                outputScale: Float(clampedSide) / 1080.0
            )
            particleCount = snap.count
            particleGlobals = snap.globals
        }

        let passDesc = MTLRenderPassDescriptor()
        passDesc.colorAttachments[0].texture = outTex
        passDesc.colorAttachments[0].loadAction = .clear
        passDesc.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 1)
        passDesc.colorAttachments[0].storeAction = .store

        encodeUnifiedPass(
            commandBuffer: commandBuffer,
            renderPassDescriptor: passDesc,
            texY: texY,
            texCbCr: texCbCr,
            texRGBA: texRGBA,
            uniforms: &uniforms,
            particles: snapshotParticles,
            particleCount: particleCount,
            particleGlobals: particleGlobals
        )

        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        guard let image = Self.makeUIImage(fromSharedBGRATexture: outTex) else { return nil }
        return image.jpegData(compressionQuality: 0.94)
    }

    private func makeYUVTextures(from pixelBuffer: CVPixelBuffer) -> (MTLTexture, MTLTexture, [CVMetalTexture])? {
        guard let cache = textureCache else { return nil }
        guard CVPixelBufferGetPlaneCount(pixelBuffer) >= 2 else { return nil }

        let yWidth = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
        let yHeight = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
        var cvY: CVMetalTexture?
        let yStatus = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault, cache, pixelBuffer, nil,
            .r8Unorm, yWidth, yHeight, 0, &cvY
        )

        let uvWidth = CVPixelBufferGetWidthOfPlane(pixelBuffer, 1)
        let uvHeight = CVPixelBufferGetHeightOfPlane(pixelBuffer, 1)
        var cvUV: CVMetalTexture?
        let uvStatus = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault, cache, pixelBuffer, nil,
            .rg8Unorm, uvWidth, uvHeight, 1, &cvUV
        )

        guard yStatus == kCVReturnSuccess, uvStatus == kCVReturnSuccess,
              let cvY = cvY, let cvUV = cvUV,
              let texY = CVMetalTextureGetTexture(cvY),
              let texUV = CVMetalTextureGetTexture(cvUV) else {
            return nil
        }

        return (texY, texUV, [cvY, cvUV])
    }

    private func makeBGRATexture(from pixelBuffer: CVPixelBuffer) -> (MTLTexture, CVMetalTexture)? {
        guard let cache = textureCache else { return nil }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)

        var cvTex: CVMetalTexture?
        let status = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault, cache, pixelBuffer, nil,
            .bgra8Unorm, width, height, 0, &cvTex
        )

        guard status == kCVReturnSuccess,
              let cvTex = cvTex,
              let texture = CVMetalTextureGetTexture(cvTex) else {
            return nil
        }
        return (texture, cvTex)
    }

    private static func makeUIImage(fromSharedBGRATexture texture: MTLTexture) -> UIImage? {
        let width = texture.width
        let height = texture.height
        let bytesPerRow = width * 4
        let byteCount = bytesPerRow * height
        var rawData = Data(count: byteCount)

        rawData.withUnsafeMutableBytes { ptr in
            if let baseAddress = ptr.baseAddress {
                texture.getBytes(
                    baseAddress,
                    bytesPerRow: bytesPerRow,
                    from: MTLRegionMake2D(0, 0, width, height),
                    mipmapLevel: 0
                )
            }
        }

        let bitmapInfo = CGBitmapInfo(
            rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        )
        guard let provider = CGDataProvider(data: rawData as CFData),
              let cgImage = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: bitmapInfo,
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
              ) else {
            return nil
        }
        return UIImage(cgImage: cgImage, scale: 1.0, orientation: .up)
    }

    private static func copyBGRAPixelBufferBytes(
        _ pixelBuffer: CVPixelBuffer
    ) -> (data: Data, width: Int, height: Int, bytesPerRow: Int)? {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let copiedData = Data(bytes: baseAddress, count: bytesPerRow * height)
        return (copiedData, width, height, bytesPerRow)
    }

    private static func encodeJPEG(
        fromBGRAData data: Data,
        width: Int,
        height: Int,
        bytesPerRow: Int,
        quality: CGFloat
    ) -> Data? {
        let bitmapInfo = CGBitmapInfo(
            rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        )
        guard let provider = CGDataProvider(data: data as CFData),
              let cgImage = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: bitmapInfo,
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
              ) else {
            return nil
        }
        return UIImage(cgImage: cgImage, scale: 1.0, orientation: .up).jpegData(compressionQuality: quality)
    }
}
