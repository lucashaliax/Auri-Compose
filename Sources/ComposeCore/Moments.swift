import Foundation

public enum Moment: String, Codable, Sendable, CaseIterable {
    case making, decoration, ceremony, portraits, reception
    public var title: String {
        switch self { case .making: tr("Making of"); case .decoration: tr("Decoração"); case .ceremony: tr("Cerimônia"); case .portraits: tr("Retratos"); case .reception: tr("Recepção") }
    }
}

/// Um trecho do álbum: fotos seguidas do mesmo momento, já divididas em lâminas.
public struct Chapter: Identifiable, Sendable {
    public var id = UUID()
    public var moment: Moment?
    public var photos: [Photo]
    public var groups: [[Photo]] = []
    public init(moment: Moment?, photos: [Photo]) { self.moment = moment; self.photos = photos }
}

/// Separa as fotos escolhidas em momentos, com o mesmo modelo do Select, e distribui em lâminas sem misturar trechos.
public enum Moments {
    static let model: (w: [[Float]], b: [Double]) = {
        let d = Data(base64Encoded: momentModel) ?? Data(), n = Moment.allCases.count
        let all = d.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }, size = all.count / n - 1
        guard size > 0 else { return ([], []) }
        return ((0..<n).map { Array(all[$0 * size..<($0 + 1) * size]) }, all.suffix(n).map(Double.init))
    }()

    /// Quanto a foto fala contra cada momento; 0 é o mais provável.
    static func evidence(_ v: [Float]) -> [Double] {
        guard let f = model.w.first, f.count == v.count else { return Moment.allCases.map { _ in 0 } }
        let x = model.w.indices.map { Looker.likeness(model.w[$0], v) + model.b[$0] }, top = x.max()!
        return x.map { max($0 - top, -2.5) }
    }

    /// O momento de cada foto, seguindo a ordem em que elas estão. Trocar de momento custa; menos depois de uma pausa.
    static func label(_ p: [Photo], _ looks: [UUID: Look], change: Double = 4, favor: Double = 0) -> [Moment] {
        let all = Array(Moment.allCases), n = all.count
        guard !p.isEmpty else { return [] }
        var e = p.map { evidence(looks[$0.id]?.vector ?? []) }
        if favor > 0 { for k in e.indices { e[k][2] += favor } }
        var s = e[0], from: [[Int]] = []
        for k in p.indices.dropFirst() {
            var gap = 0.0
            if let a = p[k - 1].date, let b = p[k].date { gap = abs(b.timeIntervalSince(a)) }
            let ease = gap < 120 ? 1.2 : gap < 600 ? 1 : 0.6
            var next = s, back = Array(0..<n)
            for to in 0..<n {
                func v(_ f: Int) -> Double { s[f] - (f == to ? 0 : ease * change) }
                back[to] = (0..<n).max { v($0) < v($1) }!; next[to] = v(back[to]) + e[k][to]
            }
            s = next; from.append(back)
        }
        var path = [s.indices.max { s[$0] < s[$1] }!]
        for b in from.reversed() { path.append(b[path.last!]) }
        return path.reversed().map { all[$0] }
    }

    /// Divide em capítulos. Um casamento passa por três momentos ou mais; com menos que isso, valem as pausas longas.
    public static func chapters(_ p: [Photo], looks: [UUID: Look], byTime: Bool) -> [Chapter] {
        guard !p.isEmpty else { return [] }
        guard p.filter({ looks[$0.id]?.vector.isEmpty == false }).count * 10 >= p.count * 8 else { return pauses(p) }
        var tag = [UUID: Moment]()
        // Pela hora, cada câmera conta a sua história: o making of e a decoração acontecem ao mesmo tempo.
        let lists = byTime ? Array(Dictionary(grouping: p, by: { $0.camera ?? "" }).values) : [p]
        var count: [Moment: Int] = [:]
        // Todo casamento tem cerimônia. Se ela não aparece, é porque se parece com os retratos: procura de novo, com mais boa vontade.
        for favor in stride(from: 0.0, through: 1.2, by: 0.2) {
            for l in lists { for (x, m) in zip(l, label(l, looks, favor: favor)) { tag[x.id] = m } }
            count = Dictionary(grouping: tag.values, by: { $0 }).mapValues(\.count)
            if (count[.ceremony] ?? 0) * 20 >= p.count || (count[.making] ?? 0) + (count[.reception] ?? 0) == 0 { break }
        }
        guard count.values.filter({ $0 * 33 >= p.count }).count >= 3 else { return pauses(p) }
        var out: [Chapter] = []
        for x in p {
            let m = tag[x.id]!
            func near(_ c: Chapter) -> Bool { guard let a = c.photos.last?.date, let b = x.date else { return false }; return b.timeIntervalSince(a) < 30 * 60 }
            if let k = out.lastIndex(where: { $0.moment == m }), k == out.count - 1 || byTime && near(out[k]) { out[k].photos.append(x) } else { out.append(Chapter(moment: m, photos: [x])) }
        }
        // Uma ou duas fotos perdidas entre dois trechos iguais ficam com eles.
        var k = 1
        while k + 1 < out.count { if out[k].photos.count <= 2, out[k - 1].moment == out[k + 1].moment { out[k - 1].photos += out[k].photos + out[k + 1].photos; out.removeSubrange(k...(k + 1)) } else { k += 1 } }
        // Sobra de uma ou duas fotos não vira capítulo: vai para o trecho anterior.
        k = 1
        while k < out.count { if out[k].photos.count <= 2, out[k].moment != .decoration, out.count > 3 { out[k - 1].photos += out[k].photos; out.remove(at: k) } else { k += 1 } }
        return out
    }

    static func pauses(_ p: [Photo]) -> [Chapter] {
        var out = [Chapter(moment: nil, photos: [p[0]])]
        for (a, b) in zip(p, p.dropFirst()) {
            if let x = a.date, let y = b.date, abs(y.timeIntervalSince(x)) > 40 * 60 { out.append(Chapter(moment: nil, photos: [b])) } else { out[out.count - 1].photos.append(b) }
        }
        return out
    }

    /// Reparte as lâminas entre os capítulos, pela quantidade de fotos, com pelo menos uma para cada.
    public static func share(_ c: [Chapter], total: Int) -> [Int] {
        guard !c.isEmpty else { return [] }
        func load(_ k: Int, _ s: [Int]) -> Double { Double(c[k].photos.count) / Double(s[k]) }
        let n = c.reduce(0) { $0 + $1.photos.count }, t = min(max(total, c.count), n)
        var s = c.map { max(1, Int((Double($0.photos.count) / Double(n) * Double(t)).rounded(.down))) }
        while s.reduce(0, +) < t, let k = c.indices.filter({ s[$0] < c[$0].photos.count }).max(by: { load($0, s) < load($1, s) }) { s[k] += 1 }
        while s.reduce(0, +) > t, let k = c.indices.filter({ s[$0] > 1 }).min(by: { load($0, s) < load($1, s) }) { s[k] -= 1 }
        return s
    }

    /// Divide um capítulo em lâminas, juntando fotos parecidas e cortando onde a cena muda: outra pessoa, outro lugar ou uma pausa.
    public static func split(_ p: [Photo], looks: [UUID: Look], spreads: Int) -> [[Photo]] {
        let n = p.count, k = min(max(spreads, (n + LayoutEngine.maxPhotos - 1) / LayoutEngine.maxPhotos), n)
        guard k > 1 else { return n == 0 ? [] : [p] }
        let avg = Double(n) / Double(k), v = p.map { looks[$0.id]?.vector ?? [] }
        let hi = min(LayoutEngine.maxPhotos, max(Int((avg * 2.2).rounded(.up)), 2))
        func far(_ a: Int, _ b: Int) -> Double { v[a].isEmpty || v[b].isEmpty ? 0 : max(0, 1 - Looker.likeness(v[a], v[b])) }
        // Diferença entre as fotos de um mesmo grupo.
        var inner = [[Double]](repeating: .init(repeating: 0, count: hi + 1), count: n)
        for s in 0..<n { var t = 0.0; for l in 1...hi where s + l <= n { let j = s + l - 1; for i in s..<j { t += far(i, j) }; inner[s][l] = l > 1 ? t / Double(l) * 2 : 0 } }
        func bonus(_ i: Int) -> Double {
            guard i > 0 else { return 0 }
            var b = p[i - 1].camera != p[i].camera ? 0.15 : 0
            if let x = p[i - 1].date, let y = p[i].date { b += min(1.5, log1p(abs(y.timeIntervalSince(x)) / 60) * 0.3) }
            return b
        }
        var cost = [[Double]](repeating: .init(repeating: .infinity, count: n + 1), count: k + 1), from = [[Int]](repeating: .init(repeating: 0, count: n + 1), count: k + 1)
        cost[0][0] = 0
        for g in 1...k { for e in 1...n { for l in 1...min(hi, e) where cost[g - 1][e - l].isFinite {
            let d = (Double(l) - avg) / avg, c = cost[g - 1][e - l] + d * d * 0.9 + inner[e - l][l] - bonus(e - l)
            if c < cost[g][e] { cost[g][e] = c; from[g][e] = e - l }
        } } }
        guard cost[k][n].isFinite else { return stride(from: 0, to: n, by: hi).map { Array(p[$0..<min($0 + hi, n)]) } }
        var out: [[Photo]] = [], e = n
        for g in stride(from: k, to: 0, by: -1) { out.insert(Array(p[from[g][e]..<e]), at: 0); e = from[g][e] }
        return out
    }

    public static func fill(_ c: [Chapter], looks: [UUID: Look], counts: [Int]) -> [Chapter] {
        zip(c, counts).map { x, n in var y = x; y.groups = split(x.photos, looks: looks, spreads: n); return y }
    }
}
