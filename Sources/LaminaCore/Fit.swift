import Foundation
import CoreGraphics

/// Onde a foto fica dentro do quadro: tamanho dela inteira e distância do centro dela ao centro do quadro.
public struct PhotoFit: Equatable, Sendable {
    public var size: CGSize
    public var offset: CGSize
    public var cx: CGFloat
    public var cy: CGFloat
    /// Parte da foto que aparece, em medidas de 0 a 1.
    public var visible: CGRect

    public init(frame: CGSize, aspect: CGFloat, crop: Crop, subject: CGRect? = nil) {
        let t = crop.angle * .pi / 180
        let c = abs(cos(t)), s = abs(sin(t))
        let needW = frame.width * c + frame.height * s
        let needH = frame.width * s + frame.height * c
        let h = max(needH, needW / aspect) * max(crop.scale, 1)
        let w = h * aspect
        let hw = min(0.5, needW / 2 / max(w, 1e-9)), hh = min(0.5, needH / 2 / max(h, 1e-9))
        // Sem ajuste à mão, quem manda é o assunto da foto.
        let auto = CGPoint(x: PhotoFit.place(subject.map { ($0.minX, $0.maxX) }, half: hw), y: PhotoFit.place(subject.map { ($0.minY, $0.maxY) }, half: hh))
        cx = min(max(crop.cx ?? auto.x, hw), 1 - hw)
        cy = min(max(crop.cy ?? auto.y, hh), 1 - hh)
        let dx = (0.5 - cx) * w, dy = (0.5 - cy) * h
        offset = CGSize(width: dx * cos(t) - dy * sin(t), height: dx * sin(t) + dy * cos(t))
        size = CGSize(width: w, height: h)
        visible = CGRect(x: cx - hw, y: cy - hh, width: hw * 2, height: hh * 2)
    }

    /// Centro do recorte num eixo. Respeita a composição original: se o assunto estava num terço da foto, continua num terço do quadro; se estava no meio, fica no meio.
    /// Depois confere se o assunto inteiro coube.
    static func place(_ s: (CGFloat, CGFloat)?, half: CGFloat) -> CGFloat {
        guard let (a, b) = s, half < 0.499 else { return 0.5 }
        let mid = (a + b) / 2, spot = [CGFloat(1) / 3, 0.5, CGFloat(2) / 3].min { abs($0 - mid) < abs($1 - mid) }!
        var c = min(max(mid + (0.5 - spot) * 2 * half, half), 1 - half)
        let air = min(half * 0.12, max(0, half - (b - a) / 2))
        if b - a >= 2 * half { return min(max(mid, half), 1 - half) }
        if a - air < c - half { c = a - air + half }
        if b + air > c + half { c = b + air - half }
        return min(max(c, half), 1 - half)
    }

    /// Novo enquadramento depois de arrastar a foto dentro do quadro.
    public func dragged(by d: CGSize, crop: Crop) -> Crop {
        let t = -crop.angle * .pi / 180
        let x = d.width * cos(t) - d.height * sin(t), y = d.width * sin(t) + d.height * cos(t)
        var n = crop
        n.cx = min(max(cx - x / size.width, visible.width / 2), 1 - visible.width / 2)
        n.cy = min(max(cy - y / size.height, visible.height / 2), 1 - visible.height / 2)
        return n
    }
}
