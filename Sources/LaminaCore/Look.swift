import Foundation
import CoreGraphics
import Vision

/// O que o Mac enxerga numa foto: onde está o assunto e uma "impressão visual" para comparar fotos.
/// Tudo acontece no próprio computador. Não identifica quem é a pessoa.
public struct Look: Codable, Sendable {
    public var faces: [CGRect]
    public var subject: CGRect?
    public var vector: [Float]
}

public enum Looker {
    public static func look(_ url: URL) -> Look? {
        guard let im = Reader.image(url, maxPixels: 1024) else { return nil }
        let print = VNGenerateImageFeaturePrintRequest()
        print.imageCropAndScaleOption = .scaleFill; print.revision = VNGenerateImageFeaturePrintRequestRevision2
        let face = VNDetectFaceRectanglesRequest(), sal = VNGenerateAttentionBasedSaliencyImageRequest()
        try? VNImageRequestHandler(cgImage: im).perform([print, face, sal])
        func flip(_ b: CGRect) -> CGRect { CGRect(x: b.minX, y: 1 - b.maxY, width: b.width, height: b.height) }
        var v = print.results?.first.map { r in r.data.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) } } ?? []
        let n = v.reduce(0) { $0 + $1 * $1 }.squareRoot()
        if n > 0 { v = v.map { $0 / n } }
        let found = (face.results ?? []).filter { $0.confidence > 0.5 }.map { flip($0.boundingBox) }
        // Rosto minúsculo no fundo não é o assunto.
        let big = found.map(\.height).max() ?? 0, faces = found.filter { $0.height > 0.018 && $0.height > big * 0.4 }
        let area = (sal.results?.first?.salientObjects ?? []).map { flip($0.boundingBox) }
        let subject = faces.isEmpty ? area.dropFirst().reduce(area.first) { a, b in a.map { $0.union(b) } } : faces.dropFirst().reduce(faces[0]) { $0.union($1) }
        return Look(faces: faces, subject: subject, vector: v)
    }
    public static func likeness(_ a: [Float], _ b: [Float]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        var s: Float = 0; for i in a.indices { s += a[i] * b[i] }; return Double(s)
    }
}
