import Foundation
import CoreImage
import CoreGraphics

/// Brilho, contraste, preto e branco e nitidez. O mesmo cálculo na tela e no papel.
public enum Toner {
    private static let ctx = CIContext(options: [.cacheIntermediates: false])
    /// Sem gestão de cor: a nitidez mexe só no contraste das bordas e devolve os mesmos números, no mesmo perfil.
    private static let raw = CIContext(options: [.cacheIntermediates: false, .workingColorSpace: NSNull(), .outputColorSpace: NSNull()])

    public static func apply(_ i: CGImage, _ t: Tone) -> CGImage {
        guard !t.isNeutral else { return i }
        var c = CIImage(cgImage: i)
        if t.bw != .original {
            // Quanto cada cor pesa no cinza. O suave clareia a pele; o contrastado escurece verdes e céu.
            let k: (CGFloat, CGFloat, CGFloat) = switch t.bw { case .suave: (0.5, 0.4, 0.1); case .contraste: (0.42, 0.34, 0.24); default: (0.3, 0.55, 0.15) }
            let v = CIVector(x: k.0, y: k.1, z: k.2, w: 0)
            c = c.applyingFilter("CIColorMatrix", parameters: ["inputRVector": v, "inputGVector": v, "inputBVector": v])
            if t.bw == .contraste { c = c.applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 1.18]) }
            if t.bw == .suave { c = c.applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 0.93, kCIInputBrightnessKey: 0.015]) }
            if t.bw == .quente { c = c.applyingFilter("CIColorMatrix", parameters: ["inputRVector": CIVector(x: 1.03, y: 0, z: 0, w: 0), "inputBVector": CIVector(x: 0, y: 0, z: 0.93, w: 0)]) }
        }
        if t.brightness != 0 { c = c.applyingFilter("CIExposureAdjust", parameters: [kCIInputEVKey: t.brightness * 1.2]) }
        if t.contrast != 0 { c = c.applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 1 + t.contrast * 0.35]) }
        return ctx.createCGImage(c, from: CIImage(cgImage: i).extent, format: .RGBA8, colorSpace: i.colorSpace?.model == .rgb ? i.colorSpace! : CGColorSpace(name: CGColorSpace.sRGB)!) ?? i
    }

    /// Nitidez de saída: 0 nenhuma, 1 baixa, 2 média, 3 alta.
    public static func sharpen(_ i: CGImage, _ level: Int, space: CGColorSpace) -> CGImage {
        guard level > 0 else { return i }
        let c = CIImage(cgImage: i, options: [.colorSpace: NSNull()]), k = [0, 0.25, 0.45, 0.8][min(level, 3)]
        let s = c.clampedToExtent().applyingFilter("CIUnsharpMask", parameters: [kCIInputRadiusKey: 1.1, kCIInputIntensityKey: k])
        return raw.createCGImage(s, from: c.extent, format: .RGBA8, colorSpace: space) ?? i
    }
}
