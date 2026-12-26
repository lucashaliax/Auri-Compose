import Testing
import Foundation
import AppKit
import CoreImage
@testable import ComposeCore

// A cor que sai para a gráfica, medida: 24 cores conhecidas entram e são lidas de volta no arquivo exportado.

private let cores: [(Int, Int, Int)] = [(255,255,255),(0,0,0),(128,128,128),(64,64,64),(200,200,200),(245,240,230),(224,172,140),(198,134,102),(141,85,54),(90,56,37),(255,219,192),(235,190,170),
    (255,0,0),(0,255,0),(0,0,255),(0,255,255),(255,0,255),(255,255,0),(30,60,40),(70,110,60),(110,160,220),(20,30,60),(150,30,45),(230,120,150)]
private func amostras(_ nome: CFString?, _ u: URL, tipo: String = "public.jpeg") {
    let w = 1800, h = 1200, cs = nome.map { CGColorSpace(name: $0)! } ?? CGColorSpaceCreateDeviceRGB(); var px = [UInt8](repeating: 255, count: w * h * 4)
    for y in 0..<h { for x in 0..<w { let c = cores[y / 300 * 6 + x / 300], i = (y * w + x) * 4; (px[i], px[i + 1], px[i + 2]) = (UInt8(c.0), UInt8(c.1), UInt8(c.2)) } }
    let c = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let d = CGImageDestinationCreateWithURL(u as CFURL, tipo as CFString, 1, nil)!; CGImageDestinationAddImage(d, c.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 1] as CFDictionary); CGImageDestinationFinalize(d)
}
/// Lê os números gravados, sem converter nada.
private func ler(_ im: CGImage) -> [(Int, Int, Int)] {
    var px = [UInt8](repeating: 0, count: im.width * im.height * 4)
    let c = CGContext(data: &px, width: im.width, height: im.height, bitsPerComponent: 8, bytesPerRow: im.width * 4, space: im.colorSpace!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!; c.draw(im, in: CGRect(x: 0, y: 0, width: im.width, height: im.height))
    return cores.indices.map { k in
        let cx = Int((Double(k % 6) + 0.5) / 6 * Double(im.width)), cy = Int((Double(k / 6) + 0.5) / 4 * Double(im.height)); var s = (0, 0, 0)
        for y in -4..<4 { for x in -4..<4 { let i = ((cy + y) * im.width + cx + x) * 4; s = (s.0 + Int(px[i]), s.1 + Int(px[i + 1]), s.2 + Int(px[i + 2])) } }
        return (Int((Double(s.0) / 64).rounded()), Int((Double(s.1) / 64).rounded()), Int((Double(s.2) / 64).rounded()))
    }
}
/// O que a cor deveria ser no espaço de saída, calculado à parte, pela matemática do perfil.
private func certo(_ de: CFString, _ para: CFString) -> [(Int, Int, Int)] {
    cores.map { c in
        let o = CGColor(colorSpace: CGColorSpace(name: de)!, components: [CGFloat(c.0) / 255, CGFloat(c.1) / 255, CGFloat(c.2) / 255, 1])!.converted(to: CGColorSpace(name: para)!, intent: .relativeColorimetric, options: nil)!.components!
        return (Int((min(1, max(0, o[0])) * 255).rounded()), Int((min(1, max(0, o[1])) * 255).rounded()), Int((min(1, max(0, o[2])) * 255).rounded()))
    }
}
private func pior(_ a: [(Int, Int, Int)], _ b: [(Int, Int, Int)]) -> Int { zip(a, b).map { max(abs($0.0 - $1.0), abs($0.1 - $1.1), abs($0.2 - $1.2)) }.max()! }

@Test func corSaiIgual() throws {
    let d = pasta("cor"); var falhas: [String] = []
    let perfis: [(String, CFString?)] = [("sRGB", CGColorSpace.sRGB), ("Adobe RGB", CGColorSpace.adobeRGB1998), ("Display P3", CGColorSpace.displayP3), ("ProPhoto", CGColorSpace.rommrgb), ("sem perfil", nil)]
    for (nome, cs) in perfis {
        let u = d.appendingPathComponent(nome + ".tif"); amostras(cs, u, tipo: "public.tiff"); let f = try #require(Reader.photo(u))
        var p = Project(name: nome, spec: AlbumSpec(name: "c", widthCM: 30, heightCM: 20)); p.spec.dpi = 150; p.photos = [f]
        var s = Spread(), i = Item(photoID: f.id); i.rect = CGRect(x: 0, y: 0, width: p.spec.W, height: 1); s.items = [i]; p.spreads = [s]
        for (perfil, alvo) in [(ExportOptions.Profile.sRGB, CGColorSpace.sRGB), (.adobeRGB, CGColorSpace.adobeRGB1998)] {
            let ok = certo(cs ?? CGColorSpace.sRGB, alvo)
            for fmt in ExportOptions.Format.allCases { for nit in [0, 2, 3] {
                var o = ExportOptions(); o.profile = perfil; o.format = fmt; o.sharpness = nit
                let a = try Exporter.run(p, to: d.appendingPathComponent("\(nome) \(perfil) \(fmt) \(nit)"), options: o) { _, _ in true }[0]
                let im: CGImage
                if fmt == .pdf || fmt == .pdfx {
                    // Tira do PDF a própria imagem gravada, com o perfil dela.
                    let pg = try #require(CGPDFDocument(a as CFURL)?.page(at: 1)); var r: CGPDFDictionaryRef?, x: CGPDFDictionaryRef?, st: CGPDFStreamRef?
                    CGPDFDictionaryGetDictionary(pg.dictionary!, "Resources", &r); CGPDFDictionaryGetDictionary(r!, "XObject", &x)
                    CGPDFDictionaryApplyBlock(x!, { _, v, _ in var t: CGPDFStreamRef?; if CGPDFObjectGetValue(v, .stream, &t) { st = t }; return true }, nil)
                    var tipo = CGPDFDataFormat.raw; let dt = try #require(CGPDFStreamCopyData(st!, &tipo)); #expect(tipo == .jpegEncoded)
                    im = CGImage(jpegDataProviderSource: CGDataProvider(data: dt)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
                    var espaco: CGPDFArrayRef?; let sd = CGPDFStreamGetDictionary(st!)!; let icc = CGPDFDictionaryGetArray(sd, "ColorSpace", &espaco); if !icc { falhas.append("\(nome) \(perfil) \(fmt): PDF sem perfil") }
                } else {
                    let src = CGImageSourceCreateWithURL(a as CFURL, nil)!; im = CGImageSourceCreateImageAtIndex(src, 0, nil)!
                    let n = (CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any])?[kCGImagePropertyProfileName] as? String ?? "nenhum"
                    if !n.contains(perfil == .sRGB ? "sRGB" : "Adobe RGB") { falhas.append("\(nome) \(perfil) \(fmt): perfil gravado \(n)") }
                }
                let dif = pior(ler(im), ok); if nit == 2 { let l = ler(im); print("prova: cor \(nome) para \(perfil) em \(fmt): pele e cinzas \(pior(Array(l[0..<12]), Array(ok[0..<12]))), cores fortes \(pior(Array(l[12...]), Array(ok[12...])))") }
                if dif > 2 { let l = ler(im), k = l.indices.max { pior([l[$0]], [ok[$0]]) < pior([l[$1]], [ok[$1]]) }!; falhas.append("\(nome) para \(perfil) \(fmt) nitidez \(nit): \(cores[k]) saiu \(l[k]), certo \(ok[k])") }
            } }
        }
    }
    falhas.prefix(30).forEach { print("prova: ERRO \($0)") }; #expect(falhas.isEmpty)
}
