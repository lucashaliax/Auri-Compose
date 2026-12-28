// Cenas ilustradas para o álbum de exemplo das imagens promocionais. Nenhuma foto de cliente. Uso: cenas pasta
import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
let out = CommandLine.arguments[1]; try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
let ci = CIContext(), sp = CGColorSpace(name: CGColorSpace.sRGB)!
struct Rnd { var s: UInt64; mutating func n() -> Double { s = s &* 6364136223846793005 &+ 1442695040888963407; var x = s; x ^= x >> 33; x = x &* 0xff51afd7ed558ccd; x ^= x >> 33; return Double(x >> 11) / Double(1 << 53) }
    mutating func r(_ a: Double, _ b: Double) -> Double { a + (b - a) * n() } }
var rnd = Rnd(s: 7)
func col(_ h: Int, _ a: Double = 1) -> CGColor { CGColor(colorSpace: sp, components: [Double(h >> 16 & 255) / 255, Double(h >> 8 & 255) / 255, Double(h & 255) / 255, a])! }
func mix(_ a: Int, _ b: Int, _ t: Double) -> Int { var o = 0; for s in [16, 8, 0] { let x = Double(a >> s & 255), y = Double(b >> s & 255); o |= Int((x + (y - x) * min(1, max(0, t))).rounded()) << s }; return o }
func grad(_ c: CGContext, _ r: CGRect, _ l: [Int], horizontal: Bool = false) {
    let g = CGGradient(colorsSpace: sp, colors: l.map { col($0) } as CFArray, locations: nil)!
    c.saveGState(); c.clip(to: r); c.drawLinearGradient(g, start: CGPoint(x: r.minX, y: r.maxY), end: horizontal ? CGPoint(x: r.maxX, y: r.maxY) : CGPoint(x: r.minX, y: r.minY), options: []); c.restoreGState()
}
func glow(_ c: CGContext, _ x: Double, _ y: Double, _ r: Double, _ h: Int, _ a: Double) {
    let g = CGGradient(colorsSpace: sp, colors: [col(h, a), col(h, a * 0.35), col(h, 0)] as CFArray, locations: [0, 0.35, 1])!
    c.drawRadialGradient(g, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: [])
}
func layer(_ w: Int, _ h: Int, blur: Double = 0, _ f: (CGContext) -> Void) -> CGImage {
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: sp, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    f(c); let i = c.makeImage()!; guard blur > 0 else { return i }
    let x = CIImage(cgImage: i).clampedToExtent().applyingGaussianBlur(sigma: blur).cropped(to: CGRect(x: 0, y: 0, width: w, height: h)); return ci.createCGImage(x, from: x.extent)!
}
func ridge(_ c: CGContext, _ W: Double, _ y: Double, _ amp: Double, _ h: Int, _ to: Int) {
    let p = CGMutablePath(); p.move(to: .zero); let a = rnd.r(0, 6), b = rnd.r(0, 6), k = rnd.r(0.8, 1.6)
    for x in stride(from: 0, through: W, by: 6) { let t = x / W * 6.28 * k; p.addLine(to: CGPoint(x: x, y: y + amp * (sin(t + a) * 0.6 + sin(t * 2.3 + b) * 0.28 + sin(t * 5.1 + a * b) * 0.08))) }
    p.addLine(to: CGPoint(x: W, y: 0)); p.closeSubpath(); c.saveGState(); c.addPath(p); c.clip(); grad(c, CGRect(x: 0, y: 0, width: W, height: y + amp), [h, to]); c.restoreGState()
}
func full(_ W: Double, _ H: Double) -> CGRect { CGRect(x: 0, y: 0, width: W, height: H) }

func hills(_ c: CGContext, _ W: Double, _ H: Double, _ sky: [Int], _ far: Int, _ near: Int, sun: (Double, Double)?) {
    grad(c, full(W, H), sky); let u = min(W, H)
    if let s = sun { glow(c, W * s.0, H * s.1, u * 0.9, 0xFFE9C4, 0.75); glow(c, W * s.0, H * s.1, u * 0.09, 0xFFFBEF, 1) }
    for k in 0..<5 { let t = Double(k) / 4; ridge(c, W, H * (0.47 - 0.095 * Double(k)), u * (0.05 + 0.02 * t), mix(far, near, t), mix(mix(far, near, t), sky.last!, 0.35 * (1 - t))) }
}
/// Um casal pequeno, ao longe, contra a luz.
func pair(_ c: CGContext, _ x: Double, _ y: Double, _ h: Double, _ k: Int, dress: Int) {
    func head(_ x: Double, _ y: Double) { c.fillEllipse(in: CGRect(x: x - h * 0.062, y: y, width: h * 0.124, height: h * 0.15)) }
    c.setFillColor(col(k)); head(x - h * 0.12, y + h * 0.86)
    let m = CGMutablePath(); m.move(to: CGPoint(x: x - h * 0.21, y: y)); m.addCurve(to: CGPoint(x: x - h * 0.2, y: y + h * 0.84), control1: CGPoint(x: x - h * 0.2, y: y + h * 0.4), control2: CGPoint(x: x - h * 0.29, y: y + h * 0.72)); m.addLine(to: CGPoint(x: x - h * 0.05, y: y + h * 0.84)); m.addCurve(to: CGPoint(x: x - h * 0.04, y: y), control1: CGPoint(x: x + h * 0.02, y: y + h * 0.7), control2: CGPoint(x: x - h * 0.05, y: y + h * 0.4)); m.closeSubpath(); c.addPath(m); c.fillPath()
    head(x + h * 0.08, y + h * 0.78)
    c.setFillColor(col(dress)); let d = CGMutablePath(); d.move(to: CGPoint(x: x + h * 0.02, y: y + h * 0.77)); d.addLine(to: CGPoint(x: x + h * 0.14, y: y + h * 0.77)); d.addCurve(to: CGPoint(x: x + h * 0.42, y: y - h * 0.02), control1: CGPoint(x: x + h * 0.12, y: y + h * 0.45), control2: CGPoint(x: x + h * 0.26, y: y + h * 0.12)); d.addLine(to: CGPoint(x: x - h * 0.02, y: y - h * 0.02)); d.addCurve(to: CGPoint(x: x + h * 0.02, y: y + h * 0.77), control1: CGPoint(x: x, y: y + h * 0.2), control2: CGPoint(x: x + h * 0.05, y: y + h * 0.5)); d.closeSubpath(); c.addPath(d); c.fillPath()
}
func sea(_ c: CGContext, _ W: Double, _ H: Double, _ sky: [Int], _ water: [Int], _ sx: Double) {
    let y = H * 0.42; grad(c, CGRect(x: 0, y: y, width: W, height: H - y), sky); glow(c, W * sx, y + H * 0.13, H * 0.7, 0xFFE3BC, 0.8); glow(c, W * sx, y + H * 0.13, H * 0.06, 0xFFFAF0, 1)
    grad(c, CGRect(x: 0, y: 0, width: W, height: y), water)
    for k in 0..<240 { let t = pow(rnd.n(), 1.6), yy = y * (1 - t), w = W * (0.01 + 0.12 * t) * rnd.r(0.4, 1.4), s = W * (0.03 + 0.17 * t); let x = W * sx + rnd.r(-1, 1) * s * rnd.n(); c.setFillColor(col(k % 3 == 0 ? 0xFFF3DC : 0xF2CFA0, rnd.r(0.12, 0.5))); c.fillEllipse(in: CGRect(x: x - w / 2, y: yy, width: w, height: H * (0.001 + 0.006 * t))) }
}
func bokeh(_ c: CGContext, _ W: Double, _ H: Double, _ bg: [Int], _ l: [Int], _ n: Int) {
    grad(c, full(W, H), bg); c.setBlendMode(.screen)
    for _ in 0..<n { let r = min(W, H) * rnd.r(0.015, 0.075), x = rnd.r(0, W), y = H * (0.25 + 0.7 * rnd.n()), k = l[Int(rnd.n() * Double(l.count))], a = rnd.r(0.12, 0.6); c.setFillColor(col(k, a)); c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)); c.setStrokeColor(col(k, a * 0.7)); c.setLineWidth(r * 0.07); c.strokeEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
    c.setBlendMode(.normal)
}
func flower(_ c: CGContext, _ x: Double, _ y: Double, _ R: Double, _ a: Int, _ b: Int) {
    for ring in 0..<6 { let t = Double(ring) / 5, r = R * (1 - t * 0.8), n = 9 - ring; let o = rnd.r(0, 6)
        for k in 0..<n { let g = o + Double(k) / Double(n) * 6.283 + rnd.r(-0.12, 0.12); c.saveGState(); c.translateBy(x: x + cos(g) * r * 0.42, y: y + sin(g) * r * 0.42); c.rotate(by: g)
            let e = CGRect(x: -r * 0.46, y: -r * 0.4, width: r * 0.98, height: r * 0.8); c.setShadow(offset: CGSize(width: 0, height: -R * 0.02), blur: R * 0.09, color: col(mix(a, 0x2A1A14, 0.6), 0.35)); c.setFillColor(col(mix(a, b, t * 0.75 + rnd.r(-0.12, 0.12)))); c.fillEllipse(in: e); c.restoreGState() } }
}
func leaf(_ c: CGContext, _ x: Double, _ y: Double, _ L: Double, _ g: Double, _ k: Int, _ w: Double = 0.36) {
    c.saveGState(); c.translateBy(x: x, y: y); c.rotate(by: g); let p = CGMutablePath(); p.move(to: .zero); p.addQuadCurve(to: CGPoint(x: L, y: 0), control: CGPoint(x: L * 0.45, y: L * w)); p.addQuadCurve(to: .zero, control: CGPoint(x: L * 0.45, y: -L * w)); c.setFillColor(col(k)); c.addPath(p); c.fillPath(); c.setStrokeColor(col(mix(k, 0xFFFFFF, 0.3), 0.6)); c.setLineWidth(L * 0.012); c.move(to: .zero); c.addLine(to: CGPoint(x: L * 0.94, y: 0)); c.strokePath(); c.restoreGState()
}
func branch(_ c: CGContext, _ x: Double, _ y: Double, _ len: Double, _ g: Double, _ size: Double, _ k: [Int]) {
    var p = CGPoint(x: x, y: y), a = g; let n = 13; c.setLineCap(.round)
    for i in 0..<n { let q = CGPoint(x: p.x + cos(a) * len / Double(n), y: p.y + sin(a) * len / Double(n)); c.setStrokeColor(col(mix(k[0], 0x3A3326, 0.4))); c.setLineWidth(size * 0.05); c.move(to: p); c.addLine(to: q); c.strokePath(); let L = size * (1 - Double(i) / Double(n) * 0.55); for s in [-1.0, 1] { leaf(c, q.x, q.y, L * rnd.r(0.85, 1.1), a + s * rnd.r(0.7, 1.05), k[Int(rnd.n() * Double(k.count))]) }; p = q; a += rnd.r(-0.09, 0.11) }
}
func stamp(_ c: CGContext, _ i: CGImage, _ a: Double = 1) { c.saveGState(); c.setAlpha(a); c.draw(i, in: CGRect(x: 0, y: 0, width: c.width, height: c.height)); c.restoreGState() }
func garden(_ c: CGContext, _ W: Double, _ H: Double, _ bg: [Int], _ f: [(Double, Double, Double)], _ tones: [(Int, Int)], _ green: [Int]) {
    let u = min(W, H); grad(c, full(W, H), bg)
    stamp(c, layer(Int(W), Int(H), blur: u * 0.03) { z in for _ in 0..<26 { z.setFillColor(col(green[Int(rnd.n() * Double(green.count))], 0.5)); let r = u * rnd.r(0.06, 0.2); z.fillEllipse(in: CGRect(x: rnd.r(0, W), y: rnd.r(0, H * 0.9), width: r, height: r)) } })
    for q in f { for _ in 0..<7 { leaf(c, W * q.0, H * q.1, u * q.2 * rnd.r(1.3, 1.9), rnd.r(0, 6.28), green[Int(rnd.n() * Double(green.count))]) } }
    for (i, q) in f.enumerated() { let t = tones[i % tones.count]; flower(c, W * q.0, H * q.1, u * q.2, t.0, t.1) }
}
func window(_ c: CGContext, _ W: Double, _ H: Double, _ wall: [Int], _ light: Int) {
    grad(c, full(W, H), wall, horizontal: true); let u = min(W, H)
    stamp(c, layer(Int(W), Int(H), blur: u * 0.012) { z in z.setFillColor(col(light, 0.8)); for i in 0..<2 { for j in 0..<3 { let x = W * 0.2 + Double(i) * W * 0.27, y = H * 0.12 + Double(j) * H * 0.25, w = W * 0.24, h = H * 0.22, k = u * 0.16; z.move(to: CGPoint(x: x + k * (y / H), y: y)); z.addLine(to: CGPoint(x: x + w + k * (y / H), y: y)); z.addLine(to: CGPoint(x: x + w + k * ((y + h) / H), y: y + h)); z.addLine(to: CGPoint(x: x + k * ((y + h) / H), y: y + h)); z.fillPath() } } })
    stamp(c, layer(Int(W), Int(H), blur: u * 0.016) { z in branch(z, W * 0.95, H * 0.98, u * 1.0, 3.7, u * 0.17, [wall[1], wall[1]]); branch(z, W * 0.02, H * 0.05, u * 0.8, 0.9, u * 0.15, [wall[1], wall[1]]) }, 0.72)
}
func veil(_ c: CGContext, _ W: Double, _ H: Double, _ a: Int, _ b: Int) {
    let p1 = rnd.r(0, 6), p2 = rnd.r(0, 6)
    for x in stride(from: -H * 0.3, to: W + H * 0.3, by: 2) { let t = x / W * 6.28, v = 0.5 + 0.27 * sin(t * 2.1 + p1) + 0.16 * sin(t * 5.3 + p2) + 0.09 * sin(t * 11.7 + p1 * p2); c.setFillColor(col(mix(a, b, v))); c.saveGState(); c.translateBy(x: x, y: 0); c.concatenate(CGAffineTransform(a: 1, b: 0, c: 0.22, d: 1, tx: 0, ty: 0)); c.fill(CGRect(x: 0, y: 0, width: 3.5, height: H)); c.restoreGState() }
}
func ring(_ c: CGContext, _ x: Double, _ y: Double, _ R: Double, _ sq: Double, _ g: Double) {
    for (w, k, d) in [(0.2, 0x7A5522, -0.02), (0.17, 0xC79A4F, 0), (0.09, 0xE9C987, 0.02), (0.03, 0xFFF3D2, 0.035)] { c.saveGState(); if w == 0.2 { c.setShadow(offset: CGSize(width: R * 0.1, height: -R * 0.16), blur: R * 0.3, color: col(0x3A2A18, 0.55)) }; c.translateBy(x: x, y: y + R * d); c.rotate(by: g); c.scaleBy(x: 1, y: sq); c.setStrokeColor(col(k)); c.setLineWidth(R * w); c.strokeEllipse(in: CGRect(x: -R, y: -R, width: 2 * R, height: 2 * R)); c.restoreGState() }
}
func forest(_ c: CGContext, _ W: Double, _ H: Double, _ fog: [Int], _ near: Int) {
    grad(c, full(W, H), fog); glow(c, W * 0.55, H * 0.62, min(W, H) * 0.8, 0xFFF6E0, 0.7)
    for k in 0..<4 { let t = Double(k) / 3; stamp(c, layer(Int(W), Int(H), blur: 6 * (1 - t) + 1) { z in z.setFillColor(col(mix(fog[1], near, 0.18 + 0.82 * t * t))); for _ in 0..<(16 - k * 4) { let w = W * (0.006 + 0.022 * t) * rnd.r(0.7, 1.3); var x = rnd.r(-0.02, 1) * W; if k > 1, abs(x / W - 0.55) < 0.16 { x += W * 0.3 }; z.move(to: CGPoint(x: x - w, y: 0)); z.addLine(to: CGPoint(x: x + w, y: 0)); z.addLine(to: CGPoint(x: x + w * 0.6 + rnd.r(-1, 1) * w, y: H)); z.addLine(to: CGPoint(x: x - w * 0.6, y: H)); z.fillPath() } }) }
    grad(c, CGRect(x: 0, y: 0, width: W, height: H * 0.1), [mix(near, fog[1], 0.35), near])
}
func lights(_ c: CGContext, _ W: Double, _ H: Double) {
    hills(c, W, H, [0x232B3F, 0x5B4F66, 0xC98A6B], 0x4B4256, 0x17161B, sun: nil)
    for k in 0..<4 { let y0 = H * (0.97 - Double(k) * 0.1), y1 = H * (0.9 - Double(k) * 0.07), sag = H * 0.14; var last = CGPoint(x: 0, y: y0); c.setStrokeColor(col(0x15131A, 0.8)); c.setLineWidth(H * 0.0025); for i in 1...60 { let t = Double(i) / 60, p = CGPoint(x: W * t, y: y0 + (y1 - y0) * t - sag * 4 * t * (1 - t)); c.move(to: last); c.addLine(to: p); c.strokePath(); if i % 6 == 3 { glow(c, p.x, p.y - H * 0.012, H * 0.06, 0xFFC878, 0.85); glow(c, p.x, p.y - H * 0.012, H * 0.014, 0xFFF6DF, 1) }; last = p } }
}
func candles(_ c: CGContext, _ W: Double, _ H: Double) {
    grad(c, full(W, H), [0x1B1512, 0x3A261A, 0x1A1310]); let u = min(W, H)
    stamp(c, layer(Int(W), Int(H), blur: u * 0.012) { z in bokeh2(z, W, H) })
    for (x, h) in [(0.2, 0.34), (0.38, 0.5), (0.56, 0.4), (0.76, 0.56)] { let X = W * x, w = u * 0.042, top = H * h; grad(c, CGRect(x: X - w, y: 0, width: 2 * w, height: top), [0xF3DDB4, 0xA9835A, 0x4A3322]); glow(c, X, top + u * 0.05, u * 0.4, 0xFFB65C, 0.6); c.saveGState(); c.translateBy(x: X, y: top + u * 0.012); leaf(c, 0, 0, u * 0.12, 1.57, 0xFFE9B0, 0.3); c.restoreGState(); glow(c, X, top + u * 0.05, u * 0.05, 0xFFFBEA, 0.9) }
}
func bokeh2(_ c: CGContext, _ W: Double, _ H: Double) { c.setBlendMode(.screen); for _ in 0..<40 { let r = min(W, H) * rnd.r(0.02, 0.06); c.setFillColor(col([0xE0964A, 0xC9763A, 0xF0C07A][Int(rnd.n() * 3)], rnd.r(0.1, 0.4))); c.fillEllipse(in: CGRect(x: rnd.r(0, W), y: rnd.r(H * 0.3, H), width: 2 * r, height: 2 * r)) }; c.setBlendMode(.normal) }
func arch(_ c: CGContext, _ W: Double, _ H: Double) {
    hills(c, W, H, [0xCFD9DA, 0xE9E2D2, 0xF4E3C6], 0xB9BFA6, 0x6F7A55, sun: (0.5, 0.62)); let u = min(W, H), x = W / 2, w = u * 0.24, y = H * 0.12, top = H * 0.12 + u * 0.42
    c.setStrokeColor(col(0x8A6B49)); c.setLineWidth(u * 0.014); c.move(to: CGPoint(x: x - w, y: y)); c.addLine(to: CGPoint(x: x - w, y: top)); c.addArc(center: CGPoint(x: x, y: top), radius: w, startAngle: .pi, endAngle: 0, clockwise: true); c.addLine(to: CGPoint(x: x + w, y: y)); c.strokePath()
    for k in 0..<34 { let g = .pi * (1.02 - Double(k) / 34 * 0.72), p = CGPoint(x: x + cos(g) * w, y: top + sin(g) * w); leaf(c, p.x, p.y, u * rnd.r(0.05, 0.09), rnd.r(0, 6.28), [0x5E6B48, 0x7C8A62, 0x93A07B][k % 3]); if k % 2 == 0 { flower(c, p.x + rnd.r(-1, 1) * u * 0.02, p.y + rnd.r(-1, 1) * u * 0.02, u * rnd.r(0.024, 0.042), [0xF3E6DA, 0xE4B9A6, 0xD98F7C][k / 2 % 3], 0xFFF7EE) } }
    pair(c, x, y - u * 0.01, u * 0.28, 0x2E2B28, dress: 0xF7F1E6)
}
func save(_ n: String, _ w: Int, _ h: Int, _ f: (CGContext, Double, Double) -> Void) {
    rnd = Rnd(s: UInt64(n.unicodeScalars.reduce(5) { $0 * 31 + Int($1.value) } & 0xFFFFFF))
    let i = layer(w, h) { c in
        f(c, Double(w), Double(h)); c.setBlendMode(.multiply)
        let g = CGGradient(colorsSpace: sp, colors: [col(0xFFFFFF), col(0xFFFFFF), col(0xB9AEA2)] as CFArray, locations: [0, 0.45, 1])!, m = CGPoint(x: Double(w) / 2, y: Double(h) / 2)
        c.drawRadialGradient(g, startCenter: m, startRadius: 0, endCenter: m, endRadius: hypot(Double(w), Double(h)) / 2, options: [])
    }
    // Grão fino e pretos um pouco levantados, como filme.
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: sp, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h)); let p = c.data!.bindMemory(to: UInt8.self, capacity: w * h * 4)
    for k in 0..<(w * h) { let d = Int(rnd.n() * 13) - 6; for z in 0..<3 { let v = 9 + Int(p[k * 4 + z]) * 244 / 255 + d; p[k * 4 + z] = UInt8(max(0, min(255, v))) } }
    let u = URL(fileURLWithPath: out + "/" + n + ".jpg"), t = CGImageDestinationCreateWithURL(u as CFURL, "public.jpeg" as CFString, 1, nil)!
    CGImageDestinationAddImage(t, c.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary); CGImageDestinationFinalize(t)
}
let gr = [0x5F6E4C, 0x7D8C66, 0x98A582, 0x4C5A3F], blush = [(0xE9BFAE, 0xFFF1E6), (0xF4E7DB, 0xFFFDF8), (0xD48D7B, 0xF6D3C2)], white = [(0xE9E1D2, 0xFFFFFF), (0xF3EBDD, 0xFFFDF6)]
save("01", 2400, 1600) { hills($0, $1, $2, [0x9DB4BE, 0xE7D6BC, 0xF5D2A0], 0xC6B49A, 0x3F4433, sun: (0.68, 0.58)); pair($0, $1 * 0.4, $2 * 0.17, $2 * 0.24, 0x24221E, dress: 0xF2E8D8) }
save("02", 1600, 2400) { window($0, $1, $2, [0xD9C6AC, 0x9C8468], 0xFFF1D6) }
save("03", 1600, 2400) { garden($0, $1, $2, [0xE9E2D3, 0xCBC7AF], [(0.45, 0.62, 0.26), (0.72, 0.42, 0.2), (0.26, 0.36, 0.19), (0.6, 0.2, 0.15), (0.78, 0.74, 0.13)], blush, gr) }
save("04", 2400, 1600) { veil($0, $1, $2, 0xCFC3B2, 0xFBF6EC); ring($0, $1 * 0.44, $2 * 0.5, $2 * 0.2, 0.62, 0.15); ring($0, $1 * 0.6, $2 * 0.46, $2 * 0.17, 0.62, -0.2) }
save("05", 2400, 1600) { forest($0, $1, $2, [0xDCE0D2, 0xC2CBB6], 0x2F392A); pair($0, $1 * 0.55, $2 * 0.085, $2 * 0.3, 0x23241F, dress: 0xF6F0E2) }
save("06", 1600, 2400) { grad($0, full($1, $2), [0xF0EADD, 0xDFD5C2]); branch($0, $1 * 0.5, $2 * 0.06, $2 * 0.8, 1.62, $1 * 0.22, gr); branch($0, $1 * 0.44, $2 * 0.08, $2 * 0.52, 2.05, $1 * 0.17, gr); branch($0, $1 * 0.56, $2 * 0.08, $2 * 0.5, 1.1, $1 * 0.17, gr) }
save("07", 1600, 2400) { arch($0, $1, $2) }
save("08", 2400, 1600) { arch($0, $1, $2) }
save("09", 2400, 1600) { sea($0, $1, $2, [0x7E98A8, 0xE2C6A8, 0xF7D7A6], [0xC79C74, 0x3B4B57], 0.6) }
save("10", 1600, 2400) { sea($0, $1, $2, [0x6D7F95, 0xD9A98B, 0xF6C98F], [0xC08A62, 0x2C3844], 0.5); ridge($0, $1, $2 * 0.15, $1 * 0.03, 0x8A6A50, 0x3E3029); pair($0, $1 * 0.5, $2 * 0.115, $1 * 0.42, 0x1F1D1D, dress: 0xEFE3D2) }
save("11", 2400, 1600) { garden($0, $1, $2, [0xDDE0D0, 0xB6BE9F], [(0.3, 0.52, 0.27), (0.55, 0.6, 0.22), (0.74, 0.44, 0.25), (0.48, 0.28, 0.17), (0.16, 0.27, 0.14), (0.88, 0.7, 0.13)], blush + white, gr) }
save("12", 1600, 2400) { candles($0, $1, $2) }
save("13", 2400, 1600) { lights($0, $1, $2); pair($0, $1 * 0.5, $2 * 0.09, $2 * 0.26, 0x100F12, dress: 0xD9C7B8) }
save("14", 2400, 1600) { bokeh($0, $1, $2, [0x15131A, 0x33232A, 0x5C3B2C], [0xF2B25E, 0xFFDDA0, 0xE28A4D, 0xFFF0CF], 90) }
save("15", 1600, 2400) { garden($0, $1, $2, [0xF1ECE1, 0xDAD3C0], [(0.5, 0.56, 0.3), (0.3, 0.34, 0.2), (0.72, 0.32, 0.22), (0.7, 0.78, 0.15)], white, gr) }
save("16", 2400, 1600) { hills($0, $1, $2, [0x4F5E78, 0xB08A90, 0xF0B68A], 0x8E7480, 0x1E1F26, sun: (0.32, 0.5)) }
save("17", 1600, 2400) { hills($0, $1, $2, [0xB9CCD3, 0xEBE3D0, 0xF6E3BD], 0xC2C6AE, 0x55603F, sun: (0.6, 0.6)); pair($0, $1 * 0.46, $2 * 0.13, $1 * 0.36, 0x2B2925, dress: 0xF9F3E7) }
save("18", 2400, 1600) { window($0, $1, $2, [0xC9BBA6, 0x8A7660], 0xFFEBC8) }
save("19", 2400, 1600) { grad($0, full($1, $2), [0xEDE6D8, 0xD9CDB8]); branch($0, $1 * 0.04, $2 * 0.3, $1 * 0.95, 0.12, $2 * 0.24, gr); flower($0, $1 * 0.3, $2 * 0.42, $2 * 0.2, 0xE9BFAE, 0xFFF1E6); flower($0, $1 * 0.55, $2 * 0.5, $2 * 0.24, 0xF4E7DB, 0xFFFDF8) }
save("20", 1600, 2400) { forest($0, $1, $2, [0xE6E1CF, 0xCDC9AE], 0x3B3D28) }
save("21", 2400, 1600) { candles($0, $1, $2) }
save("22", 1600, 2400) { lights($0, $1, $2) }
save("23", 2400, 1600) { sea($0, $1, $2, [0xA9BFC9, 0xE9DFCB, 0xF3E0BD], [0xAFBDBC, 0x5F7880], 0.35) }
save("24", 1600, 2400) { veil($0, $1, $2, 0xC9BBA8, 0xFAF4E8); flower($0, $1 * 0.52, $2 * 0.5, $1 * 0.27, 0xEBD0BF, 0xFFF8F0); for g in [0.4, 1.4, 2.6, 3.8, 5.0] { leaf($0, $1 * 0.52 + cos(g) * $1 * 0.25, $2 * 0.5 + sin(g) * $1 * 0.25, $1 * 0.24, g, 0x7D8C66) } }
