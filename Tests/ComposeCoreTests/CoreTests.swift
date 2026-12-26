import Testing
import Foundation
import CoreGraphics
@testable import ComposeCore

func fotos(_ s: String) -> [Photo] { s.map { Photo(path: "/x/\($0).jpg", width: $0 == "V" ? 4000 : 6000, height: $0 == "V" ? 6000 : 4000) } }
let album = AlbumSpec.standard

@Test(arguments: ["H", "V", "HV", "VHV", "HVVH", "HHVVH", "HVHVHV", "VVVVVV", "HHHHHH", "VHHVVH", "HVHHVVHV", "VVVVVVVV", "HHHHVVVV", "VHHHHHH", "HHHHHHHHH", "HVHVHVHVHVHV", "HHHHHVVVVVHHHHHVVVVVHHHH"])
func layoutsCabemENaoSeCobrem(_ s: String) {
    let p = fotos(s), l = LayoutEngine(spec: album).layouts(for: p)
    #expect(l.count >= 8, "\(s): só \(l.count)")
    for x in l {
        #expect(x.rects.count == p.count)
        for (i, r) in x.rects.enumerated() {
            #expect(r.minX > -1e-6 && r.minY > -1e-6 && r.maxX < album.W + 1e-6 && r.maxY < 1 + 1e-6, "\(s) \(x.id)")
            for q in x.rects[(i + 1)...] { let k = r.intersection(q); #expect(k.isNull || k.width < 1e-6 || k.height < 1e-6, "\(s) \(x.id)") }
        }
    }
    #expect(Set(l.map(\.id)).count == l.count)
    #expect(l.contains { $0.loss < 0.001 }, "sem opção inteira")
}

@Test func espacoExato() {
    let e = LayoutEngine(spec: album)
    let l = e.layouts(for: fotos("HH")).first { $0.id.hasPrefix("Ln0|(") }
    if let r = l?.rects { #expect(abs(r[1].minX - r[0].maxX - e.gap) < 1e-9) }
}

@Test func fotoCobreOQuadro() {
    for a in [CGFloat(1.5), 0.667] { for t in [CGFloat(0), 7, -20] { for f in [CGSize(width: 1, height: 1), CGSize(width: 2, height: 0.5)] {
        let c = Crop(scale: 1.2, cx: 0, cy: 1, angle: t), k = PhotoFit(frame: f, aspect: a, crop: c)
        let r = -t * .pi / 180
        for (sx, sy) in [(-1.0, -1.0), (1, -1), (-1, 1), (1, 1)] {
            let x = sx * f.width / 2 - k.offset.width, y = sy * f.height / 2 - k.offset.height
            #expect(abs(x * cos(r) - y * sin(r)) <= k.size.width / 2 + 1e-6)
            #expect(abs(x * sin(r) + y * cos(r)) <= k.size.height / 2 + 1e-6)
        }
    } } }
}

@Test func reordenaSemPerderFoto() {
    for l in LayoutEngine(spec: album).reordered(for: fotos("HVHV")) { #expect(l.order!.sorted() == [0, 1, 2, 3]) }
    #expect(LayoutEngine(spec: album).reordered(for: fotos("HHH")).isEmpty)
}

@Test func rascunhoCortaNasPausas() {
    var p = fotos(String(repeating: "H", count: 30))
    for i in p.indices { p[i].date = Date(timeIntervalSince1970: Double(i) * 5 + (i >= 12 ? 4000 : 0) + (i >= 20 ? 9000 : 0)) }
    let s = Draft.split(p, spreads: 3).map(\.count)
    #expect(s == [12, 8, 10]); #expect(Draft.split(p, spreads: 7).flatMap { $0 }.map(\.id) == p.map(\.id))
}

@Test func velocidade() {
    for s in ["HVHV", "VHHVVH", "HVHHVVHV", "HVHVHVHVHVHV"] {
        let t = Date(), a = LayoutEngine(spec: album).layouts(for: fotos(s)), d = Date(), b = LayoutEngine(spec: album).reordered(for: fotos(s))
        print("tempo \(s): \(a.count) em \(Int(d.timeIntervalSince(t) * 1000)) ms, outra ordem \(b.count) em \(Int(Date().timeIntervalSince(d) * 1000)) ms")
    }
}

/// Arranjos vistos na tela do SmartAlbums, medidos em alturas de lâmina: x, y, largura, altura.
@Test func arranjosConhecidos() {
    typealias R = [(CGFloat, CGFloat, CGFloat, CGFloat)]
    let m: CGFloat = 0.0675, q: CGFloat = 0.8650, g = LayoutEngine(spec: album).gap, h = (q - g) / 2, t = (q - 2 * g) / 3
    let casos: [(String, String, R)] = [
        ("H", "lâmina cheia", [(0, 0, 2, 1)]), ("H", "página direita cheia", [(1, 0, 1, 1)]), ("H", "quadrado na página", [(1 + m, m, q, q)]),
        ("VHV", "faixa com margem", []), ("VVV", "três quadrados na página", [(1 + m, 0.5 - t / 2, t, t), (1 + m + t + g, 0.5 - t / 2, t, t), (1 + m + 2 * (t + g), 0.5 - t / 2, t, t)]),
        ("HVHV", "grade 2 x 2 no centro", [(1 - q / 2, m, h, h), (1 + g / 2, m, h, h), (1 - q / 2, 0.5 + g / 2, h, h), (1 + g / 2, 0.5 + g / 2, h, h)]),
        ("HVHV", "dois quadrados em cada página", [(m, 0.5 - h / 2, h, h), (m + h + g, 0.5 - h / 2, h, h), (1 + m, 0.5 - h / 2, h, h), (1 + m + h + g, 0.5 - h / 2, h, h)]),
        ("HVHV", "três quadrados e um grande", [(m, 0.5 - t / 2, t, t), (m + t + g, 0.5 - t / 2, t, t), (m + 2 * (t + g), 0.5 - t / 2, t, t), (1 + m, m, q, q)]),
        ("VHHVVH", "grade 3 x 2", (0..<6).map { k in (1 - (3 * h + 2 * g) / 2 + CGFloat(k % 3) * (h + g), m + CGFloat(k / 3) * (h + g), h, h) }),
        ("HVHHVVHV", "grade 4 x 2", (0..<8).map { k in (1 - (4 * h + 3 * g) / 2 + CGFloat(k % 4) * (h + g), m + CGFloat(k / 4) * (h + g), h, h) }),
    ]
    for (s, nome, r) in casos where !r.isEmpty {
        let l = LayoutEngine(spec: album).layouts(for: fotos(s))
        let k = l.firstIndex { x in zip(x.rects, r).allSatisfy { a, b in abs(a.minX - b.0) < 0.012 && abs(a.minY - b.1) < 0.012 && abs(a.width - b.2) < 0.012 && abs(a.height - b.3) < 0.012 } }
        print("arranjo \(s) \(nome): \(k.map { "posição \($0 + 1) de \(l.count)" } ?? "NÃO TEM")")
        #expect(k != nil, "\(s) \(nome)")
    }
}

@Test func assuntoFicaNoQuadro() {
    for (x, y) in [(CGFloat(0.1), CGFloat(0.2)), (0.45, 0.3), (0.8, 0.1)] {
        let s = CGRect(x: x, y: y, width: 0.12, height: 0.2)
        for f in [CGSize(width: 1, height: 1), CGSize(width: 0.5, height: 1), CGSize(width: 2, height: 1)] { let v = PhotoFit(frame: f, aspect: 1.5, crop: Crop(), subject: s).visible; #expect(v.insetBy(dx: -1e-6, dy: -1e-6).contains(s), "\(x) \(f)") }
    }
    // No terço da foto, continua no terço do quadro.
    let v = PhotoFit(frame: CGSize(width: 1, height: 1), aspect: 1.5, crop: Crop(), subject: CGRect(x: 0.28, y: 0.3, width: 0.1, height: 0.1)).visible
    #expect(abs((0.33 - v.minX) / v.width - 1.0 / 3) < 0.02)
}
@Test func filtrosDeMoldura() {
    var a = album; a.filter = .semQuadrados
    for s in ["HV", "HVHV", "VHHVVH"] { let l = LayoutEngine(spec: a).layouts(for: fotos(s)); print("filtro sem quadrados \(s): \(l.count)"); #expect(l.count > 20); #expect(l.allSatisfy { $0.rects.allSatisfy { LayoutFilter.semQuadrados.allows($0.width / $0.height) } }) }
    a.filter = .so32
    for s in ["HV", "HVHV", "VHHVVH"] { let l = LayoutEngine(spec: a).layouts(for: fotos(s)); print("filtro 3:2 \(s): \(l.count)"); #expect(l.count > 10); #expect(l.allSatisfy { $0.loss < 0.06 }) }
}
@Test func fraseGanhaUmaPagina() {
    let l = LayoutEngine(spec: album).layouts(for: [Photo(phrase: .make(.frase))] + fotos("V"))
    #expect(l[0].rects[0].maxX <= album.W / 2 + 1e-6 && l[0].rects[1].minX >= album.W / 2 - 1e-6)
}
