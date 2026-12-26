import Testing
import Foundation
import AppKit
@testable import ComposeCore

// Estraga tudo de propósito: arquivos cortados, bytes trocados, fotos esquisitas e discos que falham.

let ruim = FileManager.default.temporaryDirectory.appendingPathComponent("compose-ruim-\(ProcessInfo.processInfo.processIdentifier)")
struct Sorte: RandomNumberGenerator { var s: UInt64; mutating func next() -> UInt64 { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s } }
func pasta(_ n: String) -> URL { let u = ruim.appendingPathComponent(n); try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u }

/// Usa o projeto como o app usaria. Se algo estiver errado aqui, o teste cai.
func usar(_ p: Project) {
    _ = p.spec.pixelWidth; _ = p.spec.pixelHeight
    let m = Dictionary(p.photos.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    #expect(m.count == p.photos.count)
    #expect(Set(p.spreads.flatMap { $0.items.map(\.id) }).count == p.spreads.reduce(0) { $0 + $1.items.count })
    for s in p.spreads {
        let f = s.items.map { m[$0.photoID]! }
        if !f.isEmpty, f.count <= LayoutEngine.maxPhotos { _ = LayoutEngine(spec: p.spec, gapPt: s.gapPt).layouts(for: f, limit: 12) }
        for i in s.items { let k = PhotoFit(frame: i.rect.size, aspect: m[i.photoID]!.aspect, crop: i.crop, subject: m[i.photoID]!.subject); #expect(k.size.width.isFinite && k.offset.width.isFinite) }
    }
    #expect((try? p.data()) != nil)
}

@Test func projetoEstragadoNuncaDerruba() throws {
    let d = pasta("projeto"), u = d.appendingPathComponent("a.lamina"); try projeto().save(u)
    let bom = try Data(contentsOf: u); var g = Sorte(s: 42), abriu = 0, recusou = 0
    let digits = Set("0123456789".utf8)
    let nums = bom.indices.filter { digits.contains(bom[$0]) }
    for k in 0..<1200 {
        var x = bom
        switch k % 4 {
        case 0: x = x.prefix(Int.random(in: 0..<x.count, using: &g))
        case 1: for _ in 0..<Int.random(in: 1...6, using: &g) { x[Int.random(in: 0..<x.count, using: &g)] = UInt8.random(in: 0...255, using: &g) }
        case 2: // Continua sendo um arquivo legível, mas com números absurdos: é o que mais exige do conserto.
            var t = String(data: bom, encoding: .utf8)!; for _ in 0..<Int.random(in: 1...8, using: &g) { let campo = ["opacity", "scale", "angle", "borderPt", "gapPt", "dpi", "heightCM", "widthCM", "sizePt", "trimCM", "backgroundOpacity", "radiusPt"].randomElement(using: &g)!; t = t.replacingOccurrences(of: "\"\(campo)\":[-0-9.e+]+", with: "\"\(campo)\":\(["0", "-1", "1e300", "-1e300", "1e-300", "99999", "0.0001"].randomElement(using: &g)!)", options: .regularExpression) }
            if Bool.random(using: &g) { t = t.replacingOccurrences(of: "\"rect\":\\[\\[[^]]*\\],\\[[^]]*\\]\\]", with: "\"rect\":[[1e300,-5],[0,-1e9]]", options: .regularExpression) }
            x = Data(t.utf8)
        default: let a = Int.random(in: 0..<x.count - 900, using: &g); x.replaceSubrange(a..<(a + Int.random(in: 1...800, using: &g)), with: Data(count: 300))
        }
        try x.write(to: u)
        if let p = try? Project.load(u) { abriu += 1; usar(p) } else { recusou += 1 }
    }
    print("prova: 1200 projetos estragados, \(abriu) abertos e consertados, \(recusou) recusados sem cair"); #expect(abriu > 100 && recusou > 100)
}

@Test func valoresAbsurdosSaoConsertados() throws {
    var p = projeto(); p.photos.append(p.photos[0]); p.photos[3].width = 0; p.photos[4].subject = CGRect(x: 5, y: -3, width: 9, height: 1)
    p.spec.heightCM = 0; p.spec.dpi = 9e9; p.spreads.append(p.spreads[1])
    p.spreads[0].items[0].rect = CGRect(x: 1e300, y: 0, width: -4, height: .infinity); p.spreads[1].items[0].crop.scale = .nan; p.spreads[1].items[1].photoID = UUID()
    p.spreads[2].backgroundPhoto = p.photos.first { $0.phrase != nil }!.id; p.spreads[2].items[1].opacity = -8
    let mudou = p.heal(); #expect(mudou); usar(p); #expect(p.spreads[2].backgroundPhoto == nil && p.spec == { var s = p.spec; s.heightCM = AlbumSpec.standard.heightCM; return s }())
    let deNovo = p.heal(); #expect(!deNovo, "consertar de novo não muda nada")
    var q = projeto(); let mexeu = q.heal(); #expect(!mexeu, "projeto bom não é mexido")
}

@Test func versaoMaisNovaERecusada() throws {
    let u = pasta("novo").appendingPathComponent("a.lamina"); var p = projeto(); p.version = 9; try p.data().write(to: u)
    #expect(throws: ProjectError.self) { try Project.load(u) }
}

func jpg(_ w: Int, _ h: Int, _ u: URL, tipo: String = "public.jpeg", espaco: CFString = CGColorSpace.sRGB, giro: Int = 1) {
    let gray = espaco == CGColorSpace.genericGrayGamma2_2, cmyk = espaco == CGColorSpace.genericCMYK
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: espaco)!, bitmapInfo: gray || cmyk ? CGImageAlphaInfo.none.rawValue : tipo == "public.png" ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.setFillColor(CGColor(srgbRed: 0.8, green: 0.3, blue: 0.2, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: w, height: h / 2 + 1))
    let d = CGImageDestinationCreateWithURL(u as CFURL, tipo as CFString, 1, nil)!; CGImageDestinationAddImage(d, c.makeImage()!, [kCGImagePropertyOrientation: giro] as CFDictionary); CGImageDestinationFinalize(d)
}
func lamina(_ f: [Photo]) -> Project {
    var p = Project(name: "Ruim", spec: AlbumSpec(name: "p", widthCM: 20, heightCM: 10)); p.spec.dpi = 100; p.photos = f
    var s = Spread(); s.items = f.map { Item(photoID: $0.id) }; let l = LayoutEngine(spec: p.spec).layouts(for: f)[0]; for k in s.items.indices { s.items[k].rect = l.rects[k] }; p.spreads = [s]; return p
}

@Test func fotosEsquisitas() throws {
    let d = pasta("fotos")
    jpg(1, 1, d.appendingPathComponent("um pixel.jpg")); jpg(6000, 300, d.appendingPathComponent("panorama.jpg")); jpg(300, 5000, d.appendingPathComponent("torre.jpg"))
    jpg(900, 600, d.appendingPathComponent("cinza.jpg"), espaco: CGColorSpace.genericGrayGamma2_2); jpg(900, 600, d.appendingPathComponent("cmyk.jpg"), espaco: CGColorSpace.genericCMYK)
    jpg(900, 600, d.appendingPathComponent("transparente.png"), tipo: "public.png"); jpg(900, 600, d.appendingPathComponent("tiff.tif"), tipo: "public.tiff"); jpg(900, 600, d.appendingPathComponent("deitada.jpg"), giro: 6)
    jpg(900, 600, d.appendingPathComponent("noiva 👰 ação 'aspas' #1%.jpg")); jpg(900, 600, d.appendingPathComponent("adobe.jpg"), espaco: CGColorSpace.adobeRGB1998)
    try Data().write(to: d.appendingPathComponent("vazia.jpg")); try Data("isto não é uma foto".utf8).write(to: d.appendingPathComponent("texto.jpg")); try FileManager.default.createDirectory(at: d.appendingPathComponent("pasta.jpg"), withIntermediateDirectories: true)
    try Data(contentsOf: d.appendingPathComponent("tiff.tif")).write(to: d.appendingPathComponent("trocada.jpg"))
    let all = Reader.collect([d]); let ok = all.compactMap(Reader.photo); print("prova: \(all.count) arquivos esquisitos, \(ok.count) lidos")
    #expect(!ok.contains { ["vazia", "texto"].contains($0.name) }); #expect(ok.first { $0.name == "deitada" }?.orientation == "V")
    for f in ok { var p = lamina([f]); var t = Tone(); t.bw = .suave; t.contrast = 0.3; p.spreads[0].items[0].tone = t; #expect(try Exporter.run(p, to: d.appendingPathComponent("s \(f.name)"), options: ExportOptions()) { _, _ in true }.count == 1, "\(f.name)"); _ = Looker.look(f.url) }
    _ = try Exporter.run(lamina(ok), to: d.appendingPathComponent("todas"), options: ExportOptions()) { _, _ in true }
}

@Test func fotoCortadaEAvisada() throws {
    let d = pasta("cortada"), u = d.appendingPathComponent("foto.jpg"); try FileManager.default.copyItem(at: Reader.collect([URL(fileURLWithPath: ProcessInfo.processInfo.environment["COMPOSE_FOTOS"]!)])[0], to: u)
    let f = Reader.photo(u)!, bom = try Data(contentsOf: u); #expect(Reader.complete(u))
    for k in [0.3, 0.6, 0.95] {
        try bom.prefix(Int(Double(bom.count) * k)).write(to: u); #expect(!Reader.complete(u))
        #expect(throws: (any Error).self) { try Exporter.run(lamina([f]), to: d.appendingPathComponent("x\(k)"), options: ExportOptions()) { _, _ in true } }
    }
    // Dados extras depois do fim, como alguns programas gravam, não são defeito.
    try (bom + Data(repeating: 7, count: 40000)).write(to: u); #expect(Reader.complete(u))
    // Foto trocada por outra de proporção diferente: não estica.
    jpg(600, 900, u); let i = try Exporter.render(lamina([f]), 0, width: 400, height: 200, options: ExportOptions()); #expect(i.width == 400)
    try FileManager.default.removeItem(at: u); #expect(throws: ExportError.self) { try Exporter.run(lamina([f]), to: d.appendingPathComponent("y"), options: ExportOptions()) { _, _ in true } }
}

@Test func gravacaoSegura() throws {
    let d = pasta("gravar"), u = d.appendingPathComponent("a.lamina"), p = projeto(); try p.save(u); let antes = try Data(contentsOf: u)
    // Pasta sem permissão: dá erro e o arquivo antigo continua inteiro.
    try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: d.path); defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: d.path) }
    var q = p; q.name = "Outro"; #expect(throws: (any Error).self) { try q.save(u) }; #expect(try Data(contentsOf: u) == antes)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: d.path)
    let t = Date(); for _ in 0..<20 { try q.save(u) }; print("prova: gravar um projeto leva \(Int(Date().timeIntervalSince(t) * 50)) ms"); #expect(try Project.load(u).name == "Outro")
    #expect(try FileManager.default.contentsOfDirectory(atPath: d.path) == ["a.lamina"], "sobrou arquivo temporário")
    // Várias gravações ao mesmo tempo nunca deixam o arquivo pela metade.
    DispatchQueue.concurrentPerform(iterations: 60) { k in var x = p; x.name = String(repeating: "\(k % 10)", count: k * 40); try? x.save(u); #expect((try? Project.load(u)) != nil) }
}

@Test func listasVoltamDaCopia() throws {
    let u = pasta("listas").appendingPathComponent("l.json"); Safe.store([1, 2], u); Safe.store([1, 2, 3], u); #expect(Safe.load([Int].self, u) == [1, 2, 3])
    try Data("lixo".utf8).write(to: u); #expect(Safe.load([Int].self, u) == [1, 2]); Safe.store([9], u); #expect(Safe.load([Int].self, u) == [9])
}

@discardableResult func rodar(_ a: String...) -> Int32 { let p = Process(); p.executableURL = URL(fileURLWithPath: a[0]); p.arguments = Array(a.dropFirst()); p.standardOutput = nil; p.standardError = nil; try? p.run(); p.waitUntilExit(); return p.terminationStatus }

/// Um disco pequeno de mentira, criado neste Mac, para encher e arrancar.
@Test func discoCheioEDiscoArrancado() throws {
    let d = pasta("disco"), im = d.appendingPathComponent("d.dmg").path, m = d.appendingPathComponent("m").path
    #expect(rodar("/usr/bin/hdiutil", "create", "-size", "24m", "-fs", "HFS+", "-volname", "LaminaTeste", im) == 0)
    try FileManager.default.createDirectory(atPath: m, withIntermediateDirectories: true); #expect(rodar("/usr/bin/hdiutil", "attach", im, "-nobrowse", "-mountpoint", m) == 0)
    defer { rodar("/usr/bin/hdiutil", "detach", "-force", m) }
    let v = URL(fileURLWithPath: m), u = v.appendingPathComponent("a.lamina"), p = projeto(); try p.save(u)
    try Data(count: 1 << 20).write(to: v.appendingPathComponent("cheio0")); var k = 1; while (try? Data(count: 1 << 20).write(to: v.appendingPathComponent("cheio\(k)"))) != nil { k += 1 }
    k = 0; while (try? Data(count: 1 << 12).write(to: v.appendingPathComponent("resto\(k)"))) != nil { k += 1 }
    var g = p; g.name = String(repeating: "x", count: 300_000); #expect(throws: (any Error).self) { try g.save(u) }; #expect(try Project.load(u).spreads.count == p.spreads.count, "o projeto antigo sobreviveu ao disco cheio")
    #expect(throws: (any Error).self) { try Exporter.run(p, to: v.appendingPathComponent("saida"), options: ExportOptions()) { _, _ in true } }
    for i in 0..<12 { try? FileManager.default.removeItem(at: v.appendingPathComponent("cheio\(i)")) }
    // Arranca o disco enquanto grava sem parar, depois liga de novo e confere.
    let fim = DispatchSemaphore(value: 0); Thread.detachNewThread { for i in 0..<400 { var x = p; x.name = "v\(i)"; try? x.save(u) }; fim.signal() }
    Thread.sleep(forTimeInterval: 0.25); rodar("/usr/bin/hdiutil", "detach", "-force", m); fim.wait()
    #expect(rodar("/usr/bin/hdiutil", "attach", im, "-nobrowse", "-mountpoint", m) == 0); let r = try Project.load(u); print("prova: disco arrancado durante a gravação; o projeto voltou inteiro, na versão \(r.name)"); #expect(r.spreads.count == p.spreads.count)
}

/// Um PDF/X grande não pode ser lido inteiro para a memória.
@Test func pdfGrande() throws {
    var p = projeto(); let s = p.spreads; for _ in 0..<7 { p.spreads += s.map { var x = $0; x.id = UUID(); return x } }
    var o = ExportOptions(); o.format = .pdfx; let t = Date(), u = try Exporter.run(p, to: pasta("pdf").appendingPathComponent("s"), options: o) { _, _ in true }[0]
    let z = (try FileManager.default.attributesOfItem(atPath: u.path)[.size] as! Int) / 1_000_000; print("prova: PDF/X-3 de \(p.spreads.count) lâminas, \(z) MB, em \(Int(Date().timeIntervalSince(t))) s"); #expect(CGPDFDocument(u as CFURL)?.numberOfPages == p.spreads.count)
    #expect(CGPDFDocument(u as CFURL)?.info != nil)
}
