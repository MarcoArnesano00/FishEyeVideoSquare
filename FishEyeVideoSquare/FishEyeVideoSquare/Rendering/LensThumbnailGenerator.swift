import Foundation
import MetalKit
import UIKit

/// Genera al volo via Metal le 9 miniature quadrate WYSIWYG per il carosello lenti (docs/SPEC.md §4.2).
final class LensThumbnailGenerator {
    static func generateThumbnails(
        using renderer: MetalCameraRenderer,
        sideLength: Int = 180
    ) async -> [String: UIImage] {
        await Task.detached(priority: .userInitiated) {
            guard let refCGImage = loadReferenceCGImage() else { return [:] }
            let loader = MTKTextureLoader(device: renderer.device)
            let options: [MTKTextureLoader.Option: Any] = [
                .SRGB: false,
                .textureUsage: NSNumber(value: MTLTextureUsage.shaderRead.rawValue),
                .textureStorageMode: NSNumber(value: MTLStorageMode.shared.rawValue)
            ]
            guard let refTexture = try? loader.newTexture(cgImage: refCGImage, options: options) else {
                return [:]
            }

            var results: [String: UIImage] = [:]
            for lens in FisheyeLens.allLenses {
                if let thumb = renderer.renderLensThumbnail(
                    referenceTexture: refTexture,
                    lens: lens,
                    sideLength: sideLength
                ) {
                    results[lens.id] = thumb
                }
            }
            return results
        }.value
    }

    private static func loadReferenceCGImage() -> CGImage? {
        if let assetImage = UIImage(named: "LensThumbReference")?.cgImage {
            return assetImage
        }
        return makeProceduralBeachReferenceImage(size: 256)
    }

    /// Fallback procedurale ad alto contrasto (cielo azzurro + mare + spiaggia + cocco) se l'asset non è caricato.
    private static func makeProceduralBeachReferenceImage(size: Int) -> CGImage? {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        let image = renderer.image { ctx in
            let cg = ctx.cgContext
            let w = CGFloat(size)
            let h = CGFloat(size)

            // Cielo azzurro brillante
            let skyColors = [
                UIColor(red: 0.14, green: 0.56, blue: 0.88, alpha: 1.0).cgColor,
                UIColor(red: 0.52, green: 0.82, blue: 0.96, alpha: 1.0).cgColor
            ] as CFArray
            if let skyGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: skyColors, locations: [0, 1]) {
                cg.drawLinearGradient(skyGrad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: h * 0.52), options: [])
            }

            // Mare turchese
            UIColor(red: 0.08, green: 0.52, blue: 0.68, alpha: 1.0).setFill()
            cg.fill(CGRect(x: 0, y: h * 0.46, width: w, height: h * 0.10))

            // Spiaggia chiara
            let sandColors = [
                UIColor(red: 0.94, green: 0.88, blue: 0.76, alpha: 1.0).cgColor,
                UIColor(red: 0.86, green: 0.78, blue: 0.64, alpha: 1.0).cgColor
            ] as CFArray
            if let sandGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: sandColors, locations: [0, 1]) {
                cg.drawLinearGradient(sandGrad, start: CGPoint(x: 0, y: h * 0.54), end: CGPoint(x: 0, y: h), options: [])
            }

            // Nuvola bianca luminosa
            UIColor.white.withAlphaComponent(0.92).setFill()
            cg.fillEllipse(in: CGRect(x: w * 0.30, y: h * 0.12, width: w * 0.36, height: h * 0.18))
            cg.fillEllipse(in: CGRect(x: w * 0.50, y: h * 0.18, width: w * 0.28, height: h * 0.14))

            // Cocco marrone al centro-basso + germoglio verde
            UIColor(red: 0.36, green: 0.24, blue: 0.17, alpha: 1.0).setFill()
            cg.fillEllipse(in: CGRect(x: w * 0.34, y: h * 0.56, width: w * 0.32, height: h * 0.24))

            UIColor(red: 0.18, green: 0.52, blue: 0.16, alpha: 1.0).setStroke()
            cg.setLineWidth(w * 0.03)
            cg.move(to: CGPoint(x: w * 0.56, y: h * 0.62))
            cg.addQuadCurve(to: CGPoint(x: w * 0.72, y: h * 0.26), control: CGPoint(x: w * 0.74, y: h * 0.50))
            cg.strokePath()
        }
        return image.cgImage
    }
}
