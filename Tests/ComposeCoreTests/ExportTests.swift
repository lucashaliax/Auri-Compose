import Testing
import Foundation
import AppKit
@testable import ComposeCore

let saida = FileManager.default.temporaryDirectory.appendingPathComponent("compose-testes")
let base = saida
func projeto() -> Project {
    var p = Project(name: "Teste", spec: album)
    p.photos = Reader.collect([URL(fileURLWithPath: ProcessInfo.processInfo.environment["COMPOSE_FOTOS"]!)]).compactMap(Reader.photo)
    var i = 0
    for n in [1, 4, 3, 6, 5] {
        var s = Spread(); let f = Array(p.photos[i..<(i + n)]); i += n
        s.items = f.map { Item(photoID: $0.id) }
        let l = LayoutEngine(spec: album).layouts(for: f)[0]
        for k in s.items.indices { s.items[k].rect = l.rects[k] }
        p.spreads.append(s)
    }
    p.spreads[1].items[0].crop.angle = 5; p.spreads[1].items[0].borderPt = 6
    var t = TextItem(rect: CGRect(x: 0.2, y: 0.9, width: 1.6, height: 0.08)); t.text = "Marília, 18h40 — ção"; p.spreads[1].texts = [t]
    let f = Photo(phrase: .make(.frase)); p.photos.append(f); p.spreads[2].items[0].photoID = f.id; p.spreads[2].items[1].radiusPt = 20; p.spreads[2].items[2].tone = { var t = Tone(); t.bw = .contraste; return t }()
    return p
}

@Test func leTodasAsFotos() {
    let p = projeto(); #expect(p.photos.count == 101)
    #expect(p.photos[1].orientation == "V" && p.photos[0].orientation == "H")
    #expect(Reader.label("Vermelho") == "vermelho" && Reader.label("Red") == "vermelho")
    #expect(Reader.date("2026:08:08 09:23:05", sub: "50") != nil)
    #expect(Exporter.range("1, 3-4", count: 5) == [0, 2, 3]); #expect(Exporter.range("9", count: 5) == nil)
}

@Test func exportaEConfere() throws {
    let p = projeto(), d = base.appendingPathComponent("testes")
    var o = ExportOptions()
    let t = Date()
    let a = try Exporter.run(p, to: d.appendingPathComponent("jpg"), options: o) { _, _ in true }
    print("5 lâminas em \(Date().timeIntervalSince(t)) s"); #expect(a.count == 5)
    o.format = .pdf; o.singlePages = true
    #expect(try Exporter.run(p, to: d.appendingPathComponent("pdf"), options: o) { _, _ in true }.count == 1)
    o.format = .pdfx; o.singlePages = false; o.only = [1, 2]
    let x = try Exporter.run(p, to: d.appendingPathComponent("pdfx"), options: o) { _, _ in true }[0], raw = String(data: try Data(contentsOf: x), encoding: .isoLatin1)!
    for k in ["GTS_PDFXVersion (PDF/X-3:2002)", "/GTS_PDFX", "/TrimBox", "/DestOutputProfile", "/Trapped /False"] { #expect(raw.contains(k), "falta \(k)") }
    print("versão do PDF: \(raw.prefix(8))"); o.format = .psd; o.only = [2]
    #expect(try Exporter.run(p, to: d.appendingPathComponent("psd"), options: o) { _, _ in true }.count == 1); o.only = nil
    o.format = .jpg; o.singlePages = false; o.proof = true; o.watermark = "Auri"
    #expect(try Exporter.run(p, to: d.appendingPathComponent("prova"), options: o) { _, _ in true }.count == 5)
    #expect(throws: CancellationError.self) { try Exporter.run(p, to: d.appendingPathComponent("cancelado"), options: o) { i, _ in i < 2 } }
    #expect(try FileManager.default.contentsOfDirectory(atPath: d.appendingPathComponent("cancelado").path).isEmpty)
    let j = d.appendingPathComponent("p.lamina"); try p.save(j); #expect(try Project.load(j).spreads.count == 5)
}

@Test func folhaDeLayouts() throws {
    // Folha para olhar os layouts de uma vez.
    let cw = 240, ch = 120, cols = 10
    let sets = ["H", "VHV", "HVHV", "VHHVVH", "HVHHVVHV", "HHHHHHHH"]
    let H = sets.count * 2 * (ch + 12) + 20
    let c = CGContext(data: nil, width: cols * (cw + 12), height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.setFillColor(gray: 0.15, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: 4000, height: 4000)); c.translateBy(x: 0, y: CGFloat(H)); c.scaleBy(x: 1, y: -1)
    for (row, s) in sets.enumerated() {
        for (k, l) in LayoutEngine(spec: album).layouts(for: fotos(s)).prefix(cols * 2).enumerated() {
            let x = CGFloat(k % cols * (cw + 12) + 6), y = CGFloat((row * 2 + k / cols) * (ch + 12) + 6 + row * 2)
            c.setFillColor(gray: 1, alpha: 1); c.fill(CGRect(x: x, y: y, width: CGFloat(cw), height: CGFloat(ch)))
            for (i, r) in l.rects.enumerated() {
                c.setFillColor(CGColor(red: 0.3 + 0.1 * CGFloat(i % 4), green: Array(s)[i] == "V" ? 0.4 : 0.6, blue: Array(s)[i] == "V" ? 0.75 : 0.45, alpha: 1))
                c.fill(CGRect(x: x + r.minX * 120, y: y + r.minY * 120, width: r.width * 120, height: r.height * 120))
            }
            c.setFillColor(gray: 0, alpha: 0.4); c.fill(CGRect(x: x + 120, y: y, width: 0.7, height: 120))
        }
    }
    try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
    try Exporter.jpeg(c.makeImage()!, quality: 0.9, dpi: 72).write(to: base.appendingPathComponent("layouts.jpg"))
}

@Test func folhaDeFloreios() throws {
    let cw = 420, ch = 300, c = CGContext(data: nil, width: cw * 4, height: ch * 5, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.setFillColor(gray: 1, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: 9000, height: 9000)); c.translateBy(x: 0, y: CGFloat(ch * 5)); c.scaleBy(x: 1, y: -1)
    var k = 0; func next() -> CGRect { defer { k += 1 }; return CGRect(x: k % 4 * cw, y: k / 4 * ch, width: cw, height: ch).insetBy(dx: 8, dy: 8) }
    for f in Flourish.allCases where f != .nenhum { let r = next(), w = f == .guirlanda ? 230.0 : 330.0; f.draw(in: c, CGRect(x: r.midX - w / 2, y: r.midY - w * f.ratio / 2, width: w, height: w * f.ratio), color: CGColor(gray: 0.18, alpha: 1)) }
    for m in Phrase.Model.allCases { var p = Phrase.make(m); p.draw(in: c, next(), pt: 0.95); if m == .frase { p.face = .manuscrita; p.draw(in: c, next(), pt: 0.95); p.face = .elegante; p.draw(in: c, next(), pt: 0.95) } }
    try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true); try Exporter.jpeg(c.makeImage()!, quality: 0.92, dpi: 72).write(to: base.appendingPathComponent("floreios.jpg"))
}
