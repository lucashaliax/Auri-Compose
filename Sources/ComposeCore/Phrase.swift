import Foundation
import AppKit

/// Uma frase com floreio, que entra na lâmina como se fosse uma foto.
public struct Phrase: Codable, Hashable, Sendable {
    /// Desenho da página: como o texto e o floreio se arrumam.
    public enum Model: String, Codable, CaseIterable, Sendable { case frase, abertura, capitulo, citacao, votos, monograma
        public var title: String { switch self { case .frase: tr("Frase"); case .abertura: tr("Abertura"); case .capitulo: tr("Capítulo"); case .citacao: tr("Citação"); case .votos: tr("Votos"); case .monograma: tr("Monograma") } }
    }
    public enum Face: String, Codable, CaseIterable, Sendable { case classica, elegante, manuscrita, moderna
        public var title: String { switch self { case .classica: tr("Clássica"); case .elegante: tr("Elegante"); case .manuscrita: tr("Manuscrita"); case .moderna: tr("Moderna") } }
        func font(_ size: CGFloat, italic: Bool) -> NSFont {
            let n: String = switch self { case .classica: italic ? "Baskerville-Italic" : "Baskerville"; case .elegante: italic ? "Didot-Italic" : "Didot"; case .manuscrita: "SnellRoundhand"; case .moderna: "InterTight-Regular_Light" }
            return NSFont(name: n, size: size) ?? NSFont(name: "Inter Tight", size: size) ?? .systemFont(ofSize: size, weight: .light)
        }
    }
    public var model = Model.frase
    public var text = ""
    public var small = ""
    public var flourish = Flourish.ramo
    public var face = Face.classica
    public var sizePt: CGFloat = 19
    public var flourishScale: CGFloat = 1
    public var hex = 0x2E2D2B
    public init() {}

    public static func make(_ m: Model) -> Phrase {
        var p = Phrase(); p.model = m
        switch m {
        case .frase: p.text = tr("e foi ali que tudo começou…")
        case .abertura: p.text = "Ana & Leo"; p.small = tr("28 de novembro de 2026"); p.sizePt = 38; p.flourish = .folhas; p.flourishScale = 0.8
        case .capitulo: p.text = tr("Cerimônia"); p.sizePt = 17; p.flourish = .fio; p.flourishScale = 0.7
        case .citacao: p.text = tr("Guardar é um jeito de continuar vivendo."); p.sizePt = 28; p.flourish = .duplo
        case .votos: p.text = tr("Prometo rir das mesmas histórias, dividir o último pedaço e escolher você nos dias fáceis e, principalmente, nos outros."); p.small = tr("Votos"); p.sizePt = 15; p.flourish = .coracao; p.flourishScale = 0.7
        case .monograma: p.text = "A & L"; p.small = "2026"; p.sizePt = 34; p.flourish = .guirlanda; p.flourishScale = 1.2
        }
        return p
    }
    public static var ideas: [String] { [tr("e foi ali que tudo começou…"), tr("um dia inteiro dentro de um olhar"), tr("o resto do mundo podia esperar"), tr("nós, para sempre"), tr("a casa agora tem dois nomes"), tr("guardar é um jeito de continuar vivendo"), tr("com quem a gente ama, o tempo é pouco"), tr("o melhor lugar é do seu lado")] }

    /// Desenha dentro de `r`, com o zero no alto. `pt` é quanto vale um ponto impresso nesta escala.
    public func draw(in c: CGContext, _ r: CGRect, pt: CGFloat) {
        guard r.width > 2, r.height > 2 else { return }
        let color = NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
        var k: CGFloat = 1
        // Diminui aos poucos se não couber no quadro.
        for _ in 0..<14 { if height(r.width * 0.86, pt * k) <= r.height * 0.92 && wordFits(r.width * 0.86, pt * k) { break }; k *= 0.88 }
        let s = pt * k, w = r.width * 0.86, x = r.minX + r.width * 0.07
        func put(_ a: NSAttributedString, _ y: CGFloat) {
            NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
            a.draw(with: CGRect(x: x, y: y, width: w, height: 10_000), options: [.usesLineFragmentOrigin, .usesFontLeading]); NSGraphicsContext.restoreGraphicsState()
        }
        if model == .monograma {
            let t = main(s, color), a = size(t, w), b = size(sub(s, color), w), d = max(a.width * 1.9, a.height * 3) * flourishScale / 1.2
            flourish.draw(in: c, CGRect(x: r.midX - d / 2, y: r.midY - d / 2, width: d, height: d), color: color.cgColor)
            let total = a.height + (small.isEmpty ? 0 : b.height); put(t, r.midY - total / 2); if !small.isEmpty { put(sub(s, color), r.midY - total / 2 + a.height) }
            return
        }
        var y = r.midY - height(w, s) / 2
        for p in parts(w, s, color) {
            switch p { case .text(let a, let h): put(a, y); y += h
            case .art(let z): flourish.draw(in: c, CGRect(x: r.midX - z.width / 2, y: y, width: z.width, height: z.height), color: color.cgColor); y += z.height
            case .space(let h): y += h }
        }
    }

    private enum Part { case text(NSAttributedString, CGFloat), art(CGSize), space(CGFloat) }
    private func parts(_ w: CGFloat, _ s: CGFloat, _ color: NSColor) -> [Part] {
        let t = main(s, color), m = Part.text(t, size(t, w).height), u = sub(s, color), n = Part.text(u, size(u, w).height), e = sizePt * s
        let aw = min(w, max(sizePt, 17) * s * 10 * flourishScale * (model == .abertura || model == .citacao ? 0.62 : 1)), art = Part.art(CGSize(width: aw, height: aw * flourish.ratio))
        let has = flourish != .nenhum
        var o: [Part] = []
        switch model {
        case .frase, .capitulo: o = [m] + (has ? [.space(e * 0.5), art] : []) + (small.isEmpty ? [] : [.space(e * 0.6), n])
        case .abertura: o = [m] + (has ? [.space(e * 0.25), art] : []) + (small.isEmpty ? [] : [.space(e * 0.35), n])
        case .citacao: o = (has ? [art, .space(e * 0.6)] : []) + [m] + (small.isEmpty ? [] : [.space(e * 0.6), n])
        case .votos: o = (small.isEmpty ? [] : [n, .space(e * 0.9)]) + [m] + (has ? [.space(e), art] : [])
        case .monograma: o = [m]
        }
        return o
    }
    private func height(_ w: CGFloat, _ s: CGFloat) -> CGFloat {
        if model == .monograma { let a = size(main(s, .black), w); return max(a.width * 1.9, a.height * 3) * flourishScale / 1.2 }
        return parts(w, s, .black).reduce(0) { switch $1 { case .text(_, let h): $0 + h; case .art(let z): $0 + z.height; case .space(let h): $0 + h } }
    }
    private func wordFits(_ w: CGFloat, _ s: CGFloat) -> Bool {
        let f = main(s, .black).attributes(at: 0, effectiveRange: nil)
        return shown.split(whereSeparator: \.isWhitespace).allSatisfy { NSAttributedString(string: String($0), attributes: f).size().width <= w }
    }
    private var shown: String { let t = text.isEmpty ? tr("Escreva a frase") : text; return model == .capitulo ? t.uppercased() : t }
    private func size(_ a: NSAttributedString, _ w: CGFloat) -> CGSize { let b = a.boundingRect(with: CGSize(width: w, height: 10_000), options: [.usesLineFragmentOrigin, .usesFontLeading]); return CGSize(width: ceil(b.width), height: ceil(b.height)) }
    private func style(_ line: CGFloat) -> NSParagraphStyle { let p = NSMutableParagraphStyle(); p.alignment = .center; p.lineHeightMultiple = line; return p }
    private func main(_ s: CGFloat, _ c: NSColor) -> NSAttributedString {
        let italic = model == .frase || model == .citacao || model == .votos, z = sizePt * s
        return NSAttributedString(string: shown, attributes: [.font: face.font(z, italic: italic), .foregroundColor: c, .paragraphStyle: style(model == .votos ? 1.25 : 1.1), .kern: model == .capitulo ? z * 0.32 : model == .monograma ? z * 0.04 : 0])
    }
    private func sub(_ s: CGFloat, _ c: NSColor) -> NSAttributedString {
        let z = max(8, min(sizePt * 0.42, 13)) * s
        return NSAttributedString(string: small.uppercased(), attributes: [.font: (face == .manuscrita ? Face.classica : face).font(z, italic: false), .foregroundColor: c.withAlphaComponent(0.85), .paragraphStyle: style(1.2), .kern: z * 0.22])
    }
}

/// Floreios desenhados pelo próprio app, em traço. Nenhum vem de banco de imagens.
public enum Flourish: String, Codable, CaseIterable, Sendable {
    case nenhum, ramo, duplo, oliveira, lavanda, folhas, fio, coracao, arabesco, aliancas, guirlanda
    public var title: String { switch self { case .nenhum: tr("Nenhum"); case .ramo: tr("Ramo"); case .duplo: tr("Ramo duplo"); case .oliveira: tr("Oliveira"); case .lavanda: tr("Lavanda"); case .folhas: tr("Folhas"); case .fio: tr("Fio"); case .coracao: tr("Coração"); case .arabesco: tr("Arabesco"); case .aliancas: tr("Alianças"); case .guirlanda: tr("Guirlanda") } }
    /// Altura dividida pela largura.
    public var ratio: CGFloat { switch self { case .nenhum: 0; case .ramo, .oliveira: 0.3; case .duplo: 0.2; case .lavanda: 0.26; case .folhas: 0.16; case .fio: 0.05; case .coracao: 0.12; case .arabesco: 0.2; case .aliancas: 0.24; case .guirlanda: 1 } }

    struct Stroke { var path: CGPath; var width: CGFloat; var fill = false }
    private static let cache: [Flourish: [Stroke]] = Dictionary(uniqueKeysWithValues: allCases.map { ($0, $0.make()) })

    public func draw(in c: CGContext, _ r: CGRect, color: CGColor) {
        guard self != .nenhum else { return }
        c.saveGState(); c.translateBy(x: r.minX, y: r.minY); c.scaleBy(x: r.width, y: r.width); c.setStrokeColor(color); c.setFillColor(color); c.setLineCap(.round); c.setLineJoin(.round)
        for s in Flourish.cache[self] ?? [] { c.addPath(s.path); if s.fill { c.fillPath() } else { c.setLineWidth(max(s.width, 0.35 / r.width)); c.strokePath() } }
        c.restoreGState()
    }

    // Sorteio sempre igual, para o desenho não mudar entre a tela e o papel.
    private struct Luck { var s: UInt64; mutating func next(_ a: CGFloat = 1) -> CGFloat { s = s &* 6364136223846793005 &+ 1442695040888963407; return (CGFloat(s >> 33) / CGFloat(1 << 31) * 2 - 1) * a } }
    private typealias P = CGPoint
    private static func bez(_ a: P, _ b: P, _ c: P, _ d: P, _ t: CGFloat) -> P { let u = 1 - t; return P(x: u*u*u*a.x + 3*u*u*t*b.x + 3*u*t*t*c.x + t*t*t*d.x, y: u*u*u*a.y + 3*u*u*t*b.y + 3*u*t*t*c.y + t*t*t*d.y) }

    /// Uma folha de contorno solto, com nervura, como feita a lápis.
    private static func leaf(_ o: P, _ ang: CGFloat, _ len: CGFloat, _ fat: CGFloat, _ l: inout Luck, _ out: inout [Stroke], w: CGFloat, vein: Bool = true, solid: Bool = false) {
        func at(_ x: CGFloat, _ y: CGFloat) -> P { P(x: o.x + (x * cos(ang) - y * sin(ang)) * len, y: o.y + (x * sin(ang) + y * cos(ang)) * len) }
        for pass in 0..<(solid ? 1 : 2) {
            let j: CGFloat = pass == 0 ? 0.015 : 0.05, p = CGMutablePath()
            p.move(to: at(0, 0)); p.addCurve(to: at(1 + l.next(j), l.next(j)), control1: at(0.28, -fat + l.next(j)), control2: at(0.72, -fat * 0.8 + l.next(j)))
            p.addCurve(to: at(0, 0), control1: at(0.7, fat * 0.8 + l.next(j)), control2: at(0.3, fat + l.next(j)))
            out.append(Stroke(path: p, width: pass == 0 ? w : w * 0.55, fill: solid))
        }
        if vein, !solid { let v = CGMutablePath(); v.move(to: at(0, 0)); v.addQuadCurve(to: at(0.86, l.next(0.03)), control: at(0.45, l.next(0.05))); out.append(Stroke(path: v, width: w * 0.6)) }
    }
    private static func sprig(_ a: P, _ b: P, _ c: P, _ d: P, count: Int, len: CGFloat, fat: CGFloat, spread: CGFloat, w: CGFloat, seed: UInt64, solid: Bool = false, berries: Bool = false) -> [Stroke] {
        var l = Luck(s: seed), out: [Stroke] = []
        for pass in 0..<2 { let p = CGMutablePath(); p.move(to: a); let j: CGFloat = pass == 0 ? 0 : 0.004; p.addCurve(to: d, control1: P(x: b.x + l.next(j), y: b.y + l.next(j)), control2: P(x: c.x + l.next(j), y: c.y + l.next(j))); out.append(Stroke(path: p, width: pass == 0 ? w * 1.35 : w * 0.5)); if solid { break } }
        for i in 0..<count {
            let t = 0.16 + 0.8 * CGFloat(i) / CGFloat(max(count - 1, 1)), o = bez(a, b, c, d, t), n = bez(a, b, c, d, min(1, t + 0.02)), m = bez(a, b, c, d, max(0, t - 0.02)), dir = atan2(n.y - m.y, n.x - m.x), side: CGFloat = i % 2 == 0 ? -1 : 1
            let z = len * (1 - 0.45 * abs(t - 0.45)) * (1 + l.next(0.14))
            leaf(o, dir + side * spread * (1 - t * 0.35) + l.next(0.1), z, fat, &l, &out, w: w, solid: solid)
            if berries, i % 3 == 1 { let q = P(x: o.x + cos(dir - side * 0.9) * len * 0.42, y: o.y + sin(dir - side * 0.9) * len * 0.42), s = CGMutablePath(); s.move(to: o); s.addLine(to: q); out.append(Stroke(path: s, width: w * 0.7)); out.append(Stroke(path: CGPath(ellipseIn: CGRect(x: q.x - len * 0.09, y: q.y - len * 0.09, width: len * 0.18, height: len * 0.18), transform: nil), width: w)) }
        }
        leaf(d, atan2(d.y - c.y, d.x - c.x), len * 0.8, fat, &l, &out, w: w, solid: solid)
        return out
    }
    private static func flip(_ s: [Stroke]) -> [Stroke] { var t = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 1, ty: 0); return s.map { Stroke(path: $0.path.copy(using: &t)!, width: $0.width, fill: $0.fill) } }

    private func make() -> [Stroke] {
        let w: CGFloat = 0.0042
        switch self {
        case .nenhum: return []
        case .ramo: return Self.sprig(P(x: 0.01, y: 0.05), P(x: 0.25, y: 0.3), P(x: 0.55, y: 0.14), P(x: 0.86, y: 0.06), count: 11, len: 0.19, fat: 0.13, spread: 0.52, w: w, seed: 11)
        case .oliveira: return Self.sprig(P(x: 0.02, y: 0.25), P(x: 0.3, y: 0.27), P(x: 0.6, y: 0.2), P(x: 0.87, y: 0.07), count: 13, len: 0.14, fat: 0.2, spread: 0.8, w: w, seed: 5, berries: true)
        case .duplo: let a = Self.sprig(P(x: 0.485, y: 0.13), P(x: 0.36, y: 0.17), P(x: 0.2, y: 0.12), P(x: 0.08, y: 0.06), count: 8, len: 0.1, fat: 0.15, spread: 0.55, w: w, seed: 21); return a + Self.flip(a) + [Stroke(path: CGPath(ellipseIn: CGRect(x: 0.494, y: 0.124, width: 0.012, height: 0.012), transform: nil), width: 0, fill: true)]
        case .folhas: let a = Self.sprig(P(x: 0.47, y: 0.08), P(x: 0.34, y: 0.08), P(x: 0.2, y: 0.08), P(x: 0.07, y: 0.08), count: 12, len: 0.062, fat: 0.17, spread: 0.7, w: w * 0.8, seed: 3, solid: true); return a + Self.flip(a)
        case .lavanda:
            var out: [Stroke] = [], l = Luck(s: 9)
            for (dy, x1) in [(CGFloat(0), CGFloat(0.97)), (0.07, 0.86), (-0.06, 0.8)] {
                let a = P(x: 0.03, y: 0.15), b = P(x: 0.3, y: 0.15 + dy * 0.3), c = P(x: 0.6, y: 0.13 + dy), d = P(x: x1, y: 0.12 + dy * 1.3), p = CGMutablePath()
                p.move(to: a); p.addCurve(to: d, control1: b, control2: c); out.append(Stroke(path: p, width: w))
                for i in 0..<9 { let t = 0.62 + 0.38 * CGFloat(i) / 8, o = Self.bez(a, b, c, d, t); for s in [CGFloat(-1), 1] { Self.leaf(o, s * 0.75 + l.next(0.15), 0.034 * (1.15 - 0.5 * (t - 0.62) / 0.38), 0.32, &l, &out, w: w * 0.75, vein: false) } }
            }
            return out
        case .fio:
            let p = CGMutablePath(); p.move(to: P(x: 0, y: 0.025)); p.addLine(to: P(x: 0.45, y: 0.025)); p.move(to: P(x: 0.55, y: 0.025)); p.addLine(to: P(x: 1, y: 0.025))
            let d = CGMutablePath(); d.move(to: P(x: 0.5, y: 0.004)); d.addLine(to: P(x: 0.521, y: 0.025)); d.addLine(to: P(x: 0.5, y: 0.046)); d.addLine(to: P(x: 0.479, y: 0.025)); d.closeSubpath()
            return [Stroke(path: p, width: w * 0.8), Stroke(path: d, width: w * 0.9)]
        case .coracao:
            var out: [Stroke] = []
            for j in [CGFloat(0), 0.004] { let p = CGMutablePath(); p.move(to: P(x: 0, y: 0.07 + j)); p.addCurve(to: P(x: 0.5, y: 0.108), control1: P(x: 0.22, y: 0.03), control2: P(x: 0.36, y: 0.12 - j))
                p.addCurve(to: P(x: 0.5, y: 0.034 + j), control1: P(x: 0.4 - j, y: 0.045), control2: P(x: 0.455, y: 0.0)); p.addCurve(to: P(x: 0.5, y: 0.108), control1: P(x: 0.545, y: 0.0), control2: P(x: 0.6 + j, y: 0.045)); p.addCurve(to: P(x: 1, y: 0.07 - j), control1: P(x: 0.64, y: 0.12), control2: P(x: 0.78, y: 0.03)); out.append(Stroke(path: p, width: j == 0 ? w : w * 0.5)) }
            return out
        case .arabesco:
            func swirl() -> [Stroke] {
                let p = CGMutablePath(); p.move(to: P(x: 0.5, y: 0.13)); p.addCurve(to: P(x: 0.17, y: 0.07), control1: P(x: 0.4, y: 0.19), control2: P(x: 0.27, y: 0.16)); p.addCurve(to: P(x: 0.1, y: 0.13), control1: P(x: 0.1, y: 0.0), control2: P(x: 0.03, y: 0.1)); p.addCurve(to: P(x: 0.145, y: 0.09), control1: P(x: 0.14, y: 0.15), control2: P(x: 0.17, y: 0.11))
                let q = CGMutablePath(); q.move(to: P(x: 0.44, y: 0.145)); q.addCurve(to: P(x: 0.33, y: 0.05), control1: P(x: 0.4, y: 0.09), control2: P(x: 0.37, y: 0.03)); q.addCurve(to: P(x: 0.355, y: 0.085), control1: P(x: 0.3, y: 0.07), control2: P(x: 0.33, y: 0.1))
                let e = CGMutablePath(); e.move(to: P(x: 0.17, y: 0.07)); e.addCurve(to: P(x: 0, y: 0.05), control1: P(x: 0.12, y: 0.02), control2: P(x: 0.06, y: 0.02))
                return [Stroke(path: p, width: w * 1.3), Stroke(path: q, width: w), Stroke(path: e, width: w * 0.7)]
            }
            let a = swirl(); return a + Self.flip(a)
        case .aliancas:
            let r: CGFloat = 0.1; var out: [Stroke] = []
            for x in [CGFloat(0.435), 0.565] { for k in [r, r - 0.012] { out.append(Stroke(path: CGPath(ellipseIn: CGRect(x: x - k, y: 0.125 - k, width: 2 * k, height: 2 * k), transform: nil), width: w * 0.9)) } }
            let p = CGMutablePath(); p.move(to: P(x: 0, y: 0.125)); p.addLine(to: P(x: 0.29, y: 0.125)); p.move(to: P(x: 0.71, y: 0.125)); p.addLine(to: P(x: 1, y: 0.125)); return out + [Stroke(path: p, width: w * 0.7)]
        case .guirlanda:
            var out: [Stroke] = [], l = Luck(s: 31)
            for j in [CGFloat(0), 0.006] { out.append(Stroke(path: CGPath(ellipseIn: CGRect(x: 0.12 + j, y: 0.12, width: 0.76, height: 0.76 - j), transform: nil), width: j == 0 ? w * 0.8 : w * 0.4)) }
            for i in 0..<34 { let t = CGFloat(i) / 34 * 2 * .pi, o = P(x: 0.5 + 0.38 * cos(t), y: 0.5 + 0.38 * sin(t)), s: CGFloat = i % 2 == 0 ? 1 : -1; Self.leaf(o, t + .pi / 2 + s * 0.6 + l.next(0.12), 0.11 * (1 + l.next(0.15)), 0.17, &l, &out, w: w * 0.7) }
            return out
        }
    }
}
