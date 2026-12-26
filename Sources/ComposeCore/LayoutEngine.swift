import Foundation
import CoreGraphics

/// Um layout pronto: onde vai cada foto, na ordem da Timeline.
public struct PageLayout: Identifiable, Hashable, Sendable {
    public var id: String
    public var rects: [CGRect]
    /// Nova ordem das fotos, quando o layout pede. `order[i]` é a foto que vai no quadro i.
    public var order: [Int]?
    /// Quanto se perde da foto mais cortada, de 0 a 1.
    public var loss: CGFloat
    public var score: CGFloat
    public var isOwn = false
    public init(id: String, rects: [CGRect], order: [Int]? = nil, loss: CGFloat = 0, score: CGFloat = 0, isOwn: Bool = false) {
        self.id = id; self.rects = rects; self.order = order; self.loss = loss; self.score = score; self.isOwn = isOwn
    }
}

/// Divisão de um espaço em linhas e colunas. As folhas são as fotos, sempre em ordem de leitura.
indirect enum Node {
    case leaf(Int)
    case row([Node])
    case col([Node])

    var key: String {
        switch self {
        case .leaf: "·"
        case .row(let n): "(" + n.map(\.key).joined() + ")"
        case .col(let n): "[" + n.map(\.key).joined() + "]"
        }
    }

    /// Uma linha simples ou uma grade perfeita, com o mesmo número de fotos em cada linha.
    var isGrid: Bool {
        func leaves(_ n: [Node]) -> Bool { n.allSatisfy { if case .leaf = $0 { true } else { false } } }
        switch self {
        case .leaf: return true
        case .row(let n): return leaves(n)
        case .col(let n):
            if leaves(n) { return n.count <= 4 }
            let c = n.map { x -> Int in if case .row(let r) = x, leaves(r) { r.count } else { -1 } }
            return c.allSatisfy { $0 == c[0] && $0 > 0 }
        }
    }

    /// Largura em função da altura: w = a·h + b. Assim nenhuma foto é cortada e o espaço fica exato.
    func solve(_ asp: [CGFloat], _ g: CGFloat) -> (a: CGFloat, b: CGFloat) {
        switch self {
        case .leaf(let i): return (asp[i], 0)
        case .row(let n):
            let s = n.map { $0.solve(asp, g) }
            return (s.reduce(0) { $0 + $1.a }, s.reduce(0) { $0 + $1.b } + g * CGFloat(n.count - 1))
        case .col(let n):
            let s = n.map { $0.solve(asp, g) }
            let inv = s.reduce(0) { $0 + 1 / $1.a }
            let k = s.reduce(0) { $0 + $1.b / $1.a } - g * CGFloat(n.count - 1)
            return (1 / inv, k / inv)
        }
    }

    /// Encaixa sem cortar.
    func place(_ r: CGRect, _ asp: [CGFloat], _ g: CGFloat, _ out: inout [Int: CGRect]) {
        switch self {
        case .leaf(let i): out[i] = r
        case .row(let n):
            var x = r.minX
            for c in n {
                let s = c.solve(asp, g), w = s.a * r.height + s.b
                c.place(CGRect(x: x, y: r.minY, width: w, height: r.height), asp, g, &out); x += w + g
            }
        case .col(let n):
            var y = r.minY
            for c in n {
                let s = c.solve(asp, g), h = (r.width - s.b) / s.a
                c.place(CGRect(x: r.minX, y: y, width: r.width, height: h), asp, g, &out); y += h + g
            }
        }
    }

    /// Preenche o espaço todo, cortando o que for preciso.
    func fill(_ r: CGRect, _ asp: [CGFloat], _ g: CGFloat, _ out: inout [Int: CGRect]) {
        switch self {
        case .leaf(let i): out[i] = r
        case .row(let n):
            let a = n.map { $0.solve(asp, 0).a }, t = a.reduce(0, +), free = r.width - g * CGFloat(n.count - 1)
            var x = r.minX
            for (c, v) in zip(n, a) {
                let w = free * v / t
                c.fill(CGRect(x: x, y: r.minY, width: w, height: r.height), asp, g, &out); x += w + g
            }
        case .col(let n):
            let a = n.map { 1 / $0.solve(asp, 0).a }, t = a.reduce(0, +), free = r.height - g * CGFloat(n.count - 1)
            var y = r.minY
            for (c, v) in zip(n, a) {
                let h = free * v / t
                c.fill(CGRect(x: r.minX, y: y, width: r.width, height: h), asp, g, &out); y += h + g
            }
        }
    }
}

public enum Side: Sendable { case left, right }

public struct LayoutEngine: Sendable {
    public var W: CGFloat
    public var gap: CGFloat
    public var allowCross: Bool
    public var filter: LayoutFilter
    public static let maxPhotos = 24

    public init(spec: AlbumSpec, gapPt: CGFloat? = nil) {
        W = spec.W; gap = spec.units(pt: gapPt ?? spec.gapPt); allowCross = spec.allowCross; filter = spec.filter
    }

    // MARK: Divisões possíveis

    static func parts(_ k: Int, _ r: Int) -> [[Int]] {
        // Partes parecidas: a diferença entre a maior e a menor é de no máximo 2.
        var res: [[Int]] = []
        func go(_ left: Int, _ n: Int, _ cur: [Int]) {
            if res.count > 14 { return }
            if n == 0 { if left == 0, cur.max()! - cur.min()! <= 2 { res.append(cur) }; return }
            let avg = left / n
            for v in [avg, avg + 1, avg - 1, avg + 2] where v >= 1 && v <= left - (n - 1) { go(left - v, n - 1, cur + [v]) }
        }
        go(k, r, [])
        return res.sorted { ($0.max()! - $0.min()!) < ($1.max()! - $1.min()!) }
    }

    static func grids(_ from: Int, _ k: Int) -> [Node] {
        if k == 1 { return [.leaf(from)] }
        var out: [Node] = []
        for r in 1...min(k, 5) {
            for p in parts(k, r).prefix(k > 9 ? 3 : 6) {
                var i = from
                let groups: [[Node]] = p.map { n in defer { i += n }; return (i..<(i + n)).map { .leaf($0) } }
                let rows = groups.map { $0.count == 1 ? $0[0] : Node.row($0) }
                let cols = groups.map { $0.count == 1 ? $0[0] : Node.col($0) }
                out.append(rows.count == 1 ? rows[0] : .col(rows))
                out.append(cols.count == 1 ? cols[0] : .row(cols))
            }
        }
        return out
    }

    /// Colunas de tamanhos diferentes lado a lado: uma foto só, duas, três, ou uma grande sobre duas pequenas.
    static func strips(_ from: Int, _ k: Int, limit: Int) -> [Node] {
        guard k >= 4, k <= 14 else { return [] }
        var plans: [[Int]] = []
        func go(_ left: Int, _ cur: [Int]) {
            if left == 0 { if cur.count >= 2, cur.count <= 7, Set(cur.map(abs)).count > 1 || cur.contains(-3) { plans.append(cur) }; return }
            guard cur.count < 7, plans.count < 4000 else { return }
            for p in [1, 2, 3, -3] where abs(p) <= left && (p != -3 || !cur.contains(-3)) { go(left - abs(p), cur + [p]) }
        }
        go(k, [])
        // Primeiro os simétricos e os de poucas colunas, que são os mais calmos.
        func calm(_ p: [Int]) -> Int { (p == p.reversed() ? 0 : 3) + abs(p.count - max(3, k / 2)) * 2 + (p.contains(-3) ? 1 : 0) + (p.contains(1) ? 0 : 2) }
        let best = plans.enumerated().sorted { (calm($0.element), $0.offset) < (calm($1.element), $1.offset) }.prefix(limit)
        return best.map { _, p in
            var i = from
            func leaves(_ n: Int) -> [Node] { defer { i += n }; return (i..<(i + n)).map { .leaf($0) } }
            return .row(p.map { x in
                if x == 1 { return leaves(1)[0] }
                if x == -3 { let l = leaves(3); return .col([l[0], .row([l[1], l[2]])]) }
                return .col(leaves(x))
            })
        }
    }

    static func trees(_ from: Int, _ k: Int, page: Bool = false) -> [Node] {
        var out = grids(from, k) + strips(from, k, limit: page ? 14 : 34)
        if k >= 3 {
            for g in grids(from + 1, k - 1).prefix(8) { out += [.row([.leaf(from), g]), .col([.leaf(from), g])] }
            for g in grids(from, k - 1).prefix(8) { out += [.row([g, .leaf(from + k - 1)]), .col([g, .leaf(from + k - 1)])] }
        }
        if k >= 5 {
            // Uma foto grande no meio, com as outras dos dois lados.
            let l = (k - 1) / 2
            let a = (from..<(from + l)).map { Node.leaf($0) }, b = ((from + l + 1)..<(from + k)).map { Node.leaf($0) }
            out.append(.row([a.count == 1 ? a[0] : .col(a), .leaf(from + l), b.count == 1 ? b[0] : .col(b)]))
        }
        var seen = Set<String>()
        return out.filter { seen.insert($0.key).inserted }
    }

    // MARK: Um bloco de fotos numa área

    struct Block { var id: String; var rects: [CGRect]; var score: CGFloat }

    private func fit(_ n: Node, area: CGRect, asp: [CGFloat], from: Int, k: Int) -> [CGRect]? {
        let s = n.solve(asp, gap)
        guard s.a > 0 else { return nil }
        let h = min(area.height, (area.width - s.b) / s.a), w = s.a * h + s.b
        guard h > 0.02, w > 0.02 else { return nil }
        var o: [Int: CGRect] = [:]
        n.place(CGRect(x: area.midX - w / 2, y: area.midY - h / 2, width: w, height: h), asp, gap, &o)
        return collect(o, from, k)
    }

    private func collect(_ o: [Int: CGRect], _ from: Int, _ k: Int) -> [CGRect]? {
        let r = (from..<(from + k)).compactMap { o[$0] }
        return r.count == k && r.allSatisfy({ $0.width > 0.03 && $0.height > 0.03 }) ? r : nil
    }

    /// Margens de página que o Lucas já conhece: bloco de 86%, 79% e 60% da altura.
    static let margins: [CGFloat] = [0.0675, 0.103, 0.2]

    private func filled(_ t: Node, _ r: CGRect, _ asp: [CGFloat], _ from: Int, _ k: Int) -> [CGRect]? {
        var o: [Int: CGRect] = [:]
        t.fill(r, asp, gap, &o)
        return collect(o, from, k)
    }

    private func pageBlocks(_ photos: [Photo], from: Int, k: Int, side: Side, limit: Int) -> [Block] {
        guard k > 0 else { return [Block(id: "vazia", rects: [], score: 0)] }
        let page = CGRect(x: side == .left ? 0 : W / 2, y: 0, width: W / 2, height: 1)
        let asp = photos.map(\.aspect), one = asp.map { _ in CGFloat(1) }
        var out: [Block] = []
        func add(_ id: String, _ r: [CGRect]?, _ bias: CGFloat) {
            if let r, passes(r, photos[from..<(from + k)]) { out.append(Block(id: id, rects: r, score: rate(r, photos, from, in: page) + bias)) }
        }
        for t in LayoutEngine.trees(from, k, page: true) {
            for (n, m) in LayoutEngine.margins.enumerated() {
                let area = page.insetBy(dx: m, dy: m), small: CGFloat = n == 2 ? 0.03 : 0
                add("n\(n)" + t.key, fit(t, area: area, asp: asp, from: from, k: k), -small)
                // Quadrados do mesmo tamanho.
                if k == 1 || n != 1 { add("q\(n)" + t.key, fit(t, area: area, asp: one, from: from, k: k), (t.isGrid && k > 1 ? 0.3 : 0.06) - small) }
                // Bloco quadrado, com as fotos preenchendo por dentro.
                if k >= 2, k <= 6, n > 0 {
                    let q = min(area.width, area.height)
                    add("e\(n)" + t.key, filled(t, CGRect(x: area.midX - q / 2, y: area.midY - q / 2, width: q, height: q), asp, from, k), 0.04 - small)
                }
            }
            if k >= 3, k <= 8 {
                // Bloco 4:3 deitado, com as fotos preenchendo por dentro.
                let w = W / 2 - 0.206, h = min(0.794, w * 0.752)
                add("r·" + t.key, filled(t, CGRect(x: page.midX - w / 2, y: 0.5 - h / 2, width: w, height: h), asp, from, k), 0.02)
            }
            if k == 1 {
                let r = page.insetBy(dx: 0.103, dy: 0.103), a: CGFloat = asp[from] >= 1 ? 4 / 3 : 3 / 4, h = min(r.height, r.width / a)
                add("t·", [CGRect(x: r.midX - h * a / 2, y: r.midY - h / 2, width: h * a, height: h)], 0.02)
            }
            if k <= 4 { add("b" + t.key, filled(t, page, asp, from, k), k == 1 ? 0.06 : -0.02) }
        }
        var seen = Set<String>(), per: [Character: Int] = [:], res: [Block] = []
        for b in out.filter({ $0.score > -0.5 }).sorted(by: { ($0.score, $1.id) > ($1.score, $0.id) }) where res.count < limit {
            // Não deixa um estilo só tomar a lista.
            let c = b.id.first ?? " "
            guard per[c, default: 0] < max(2, limit / 3), seen.insert(LayoutEngine.signature(b.rects)).inserted else { continue }
            per[c, default: 0] += 1; res.append(b)
        }
        return res
    }

    // MARK: Nota

    static func loss(_ r: CGRect, _ a: CGFloat) -> CGFloat {
        let f = r.width / max(r.height, 1e-9); return 1 - min(f / a, a / f)
    }

    private func rate(_ rects: [CGRect], _ photos: [Photo], _ from: Int, in area: CGRect) -> CGFloat {
        guard !rects.isEmpty else { return 0 }
        let areas = rects.map { $0.width * $0.height }
        let cover = areas.reduce(0, +) / (area.width * area.height)
        let mean = areas.reduce(0, +) / CGFloat(areas.count)
        var s = 1 - abs(cover - 0.66) * 0.9
        if areas.min()! < mean * 0.18 { s -= 0.35 }
        if areas.min()! < 0.012 * W { s -= 0.4 }
        var worst: CGFloat = 0
        for (i, r) in rects.enumerated() {
            let p = photos[from + i], l = p.phrase == nil ? LayoutEngine.loss(r, p.aspect) : 0
            worst = max(worst, l); s -= l * 0.28 / CGFloat(rects.count)
        }
        if worst > 0.5 { s -= 1 } else if worst > 0.36 { s -= 0.25 }
        return s
    }

    /// Foto pequena em cima da dobra atrapalha.
    private func foldPenalty(_ rects: [CGRect]) -> CGFloat {
        let f = W / 2
        return min(0.9, rects.filter { $0.minX < f - 0.01 && $0.maxX > f + 0.01 }.reduce(0) { $0 + ($1.width < 0.7 ? 0.16 : 0.03) })
    }

    /// Só entram molduras que o filtro do álbum permite. Frase pode ter qualquer formato.
    func passes(_ r: [CGRect], _ p: ArraySlice<Photo>) -> Bool {
        filter == .todos || zip(r, p).allSatisfy { $1.phrase != nil || filter.allows($0.width / max($0.height, 1e-9)) }
    }

    // MARK: Lista final

    /// Layouts que mantêm a ordem das fotos, do melhor para o pior e com variedade.
    /// Com `only`, devolve apenas o layout pedido, sem comparar com os outros: é o caminho rápido para mudar o espaço.
    public func layouts(for photos: [Photo], limit: Int = 160, only: String? = nil) -> [PageLayout] {
        let n = photos.count
        guard n > 0, n <= LayoutEngine.maxPhotos else { return [] }
        let asp = photos.map(\.aspect)
        let area = CGRect(x: 0, y: 0, width: W, height: 1)
        var pool: [(PageLayout, String)] = []
        func add(_ id: String, _ family: String, _ rects: [CGRect], _ score: CGFloat) {
            let worst = zip(rects, photos).map { $1.phrase == nil ? LayoutEngine.loss($0, $1.aspect) : 0 }.max() ?? 0
            guard only == nil || only == id, worst < 0.55, passes(rects, photos[...]) else { return }
            // Texto em cima da dobra some no papel, e num quadro muito pequeno não se lê.
            var score = score
            for (r, p) in zip(rects, photos) where p.phrase != nil { if r.minX < W / 2 - 0.01, r.maxX > W / 2 + 0.01 { score -= 0.6 }; if min(r.width, r.height) < 0.3 { score -= 0.35 } }
            pool.append((PageLayout(id: id, rects: rects, loss: worst, score: score), family))
        }
        let one = asp.map { _ in CGFloat(1) }
        // Nas faixas e grades, a vertical também pode virar um quadrado.
        let soft = asp.map { $0 < 0.95 ? CGFloat(1) : $0 }
        if allowCross {
            func whole(_ tag: String, _ t: Node, _ r: [CGRect]?, _ bias: CGFloat) {
                if let r { let grid = tag.hasPrefix("q") && n > 1 && t.isGrid
                add("L\(tag)|\(t.key)", (grid ? "G" : "L") + tag, r, rate(r, photos, 0, in: area) + bias - (grid ? -0.24 : foldPenalty(r))) }
            }
            for t in LayoutEngine.trees(0, n) {
                whole("faixa", t, fit(t, area: area, asp: asp, from: 0, k: n), 0.02)
                whole("faixaq", t, fit(t, area: area, asp: soft, from: 0, k: n), 0.02)
                for (k, m) in LayoutEngine.margins.enumerated() {
                    let r = area.insetBy(dx: m, dy: m), small: CGFloat = k == 2 ? 0.05 : 0
                    whole("n\(k)", t, fit(t, area: r, asp: asp, from: 0, k: n), 0.03 - small)
                    whole("q\(k)", t, fit(t, area: r, asp: one, from: 0, k: n), 0.03 - small)
                    if n <= 9, k < 2 { let q = r.height; whole("e\(k)", t, filled(t, CGRect(x: W / 2 - q / 2, y: r.minY, width: q, height: q), asp, 0, n), 0) }
                }
                if n <= 9 {
                    whole("b", t, filled(t, area, asp, 0, n), n <= 3 ? 0.08 : -0.03)
                    whole("i", t, filled(t, area.insetBy(dx: 0.103, dy: 0.103), asp, 0, n), 0)
                    for (k, h) in [CGFloat(0.444), 0.6, 0.66, 0.794].enumerated() { whole("h\(k)", t, filled(t, CGRect(x: 0, y: (1 - h) / 2, width: W, height: h), asp, 0, n), 0.02) }
                }
            }
            // Uma foto cheia, de cima a baixo, e as outras em coluna ao lado.
            for (a, name) in [(CGFloat(1.527), "x"), (1, "y"), (0.667, "z")] where a < W - 0.2 {
                for first in [true, false] where n >= 1 {
                    let hero = CGRect(x: first ? 0 : W - a, y: 0, width: a, height: 1), rest = CGRect(x: first ? a : 0, y: 0, width: W - a, height: 1)
                    if n == 1 { whole("s\(name)\(first)", .leaf(0), [hero], 0.05); whole("sc\(name)", .leaf(0), [CGRect(x: (W - a) / 2, y: 0, width: a, height: 1)], 0.02); continue }
                    let k = n - 1, f = first ? 1 : 0
                    for g in LayoutEngine.grids(f, k).prefix(4) {
                        for (tag, sh) in [("q", one), ("n", asp)] {
                            guard let r = fit(g, area: rest.insetBy(dx: min(0.103, rest.width * 0.2), dy: 0.103), asp: sh, from: f, k: k) else { continue }
                            whole("s\(name)\(first ? "e" : "d")\(tag)", g, first ? [hero] + r : r + [hero], 0.05)
                        }
                    }
                }
            }
        }
        for l in 0...n {
            let r = n - l
            if (l == 0 || r == 0) && n > 6 { continue }
            if n > 4 && l > 0 && r > 0 && min(l, r) < 1 { continue }
            if n > 12 && abs(l - r) > 4 { continue }
            let few = n > 8 ? 4 : 7
            let A = pageBlocks(photos, from: 0, k: l, side: .left, limit: few * 2)
            let B = pageBlocks(photos, from: l, k: r, side: .right, limit: few * 2)
            for (i, a) in A.enumerated() {
                for (j, b) in B.enumerated() where i + j < few + 3 {
                    let solo = l == 0 || r == 0
                    let s = solo ? max(a.score, b.score) - 0.22 : (a.score + b.score) / 2 - abs(CGFloat(l - r)) / CGFloat(n) * 0.16
                    // Duas páginas com margens iguais combinam mais.
                    // Uma frase e uma foto: uma página para cada.
                    let calm: CGFloat = n == 2 && !solo && photos.contains { $0.phrase != nil } ? 0.35 : 0
                    let match: CGFloat = !solo && a.id.prefix(2) == b.id.prefix(2) ? 0.07 : 0
                    add("P\(l)|\(a.id)|\(b.id)", "P\(l)" + String(a.id.prefix(2)) + String(b.id.prefix(2)), a.rects + b.rects, s + match + calm)
                }
            }
        }
        if only != nil { return pool.first.map { [$0.0] } ?? [] }
        // Escolhe sempre o melhor que sobrou, descontando o que já se repetiu.
        var out: [PageLayout] = [], seen = Set<String>()
        var left = pool.filter { $0.0.score > 0.05 }.sorted { ($0.0.score, $1.0.id) > ($1.0.score, $0.0.id) }
        if left.isEmpty { left = pool.sorted { $0.0.score > $1.0.score } }
        left = Array(left.prefix(700))
        // Família e tipo viram números: comparar textos aqui dentro custava quase todo o tempo.
        var names: [String: Int] = [:]
        func number(_ s: String) -> Int { if let n = names[s] { return n }; names[s] = names.count; return names.count - 1 }
        var fam = left.map { number($0.1) }, kind = left.map { number(String($0.0.id.prefix(2))) }, base = left.map(\.0.score)
        var times = [CGFloat](repeating: 0, count: names.count)
        while out.count < limit, !left.isEmpty {
            var bi = 0, bs = -CGFloat.infinity
            for i in base.indices {
                let s = base[i] - times[fam[i]] * 0.07 - times[kind[i]] * 0.012
                if s > bs { bs = s; bi = i }
            }
            let c = left.remove(at: bi), a = fam.remove(at: bi), b = kind.remove(at: bi); base.remove(at: bi)
            guard seen.insert(LayoutEngine.signature(c.0.rects)).inserted else { continue }
            out.append(c.0); times[a] += 1; times[b] += 1
        }
        return out
    }

    /// Layouts que pedem outra ordem: verticais juntas, horizontais juntas ou intercaladas.
    public func reordered(for photos: [Photo], limit: Int = 80) -> [PageLayout] {
        let n = photos.count
        guard n > 1, n <= LayoutEngine.maxPhotos else { return [] }
        let cur = String(photos.map(\.orientation))
        let v = photos.indices.filter { photos[$0].aspect < 1 }, h = photos.indices.filter { photos[$0].aspect >= 1 }
        guard !v.isEmpty, !h.isEmpty else { return [] }
        var mix: [Int] = []
        for i in 0..<max(v.count, h.count) { if i < h.count { mix.append(h[i]) }; if i < v.count { mix.append(v[i]) } }
        let half = h.count / 2
        var seen: Set<String> = [cur], lists: [[PageLayout]] = []
        let vh = v.count / 2, v1 = Array(v[..<vh]), v2 = Array(v[vh...]), h1 = Array(h[..<half]), h2 = Array(h[half...])
        for o in [v1 + h1 + v2 + h2, v + h, h1 + v + h2, h + v, v1 + h + v2, h1 + v1 + h2 + v2, mix] {
            let p = o.map { photos[$0] }
            guard seen.insert(String(p.map(\.orientation))).inserted else { continue }
            lists.append(layouts(for: p, limit: 60).map {
                PageLayout(id: "O" + o.map(String.init).joined(separator: ",") + "|" + $0.id, rects: $0.rects, order: o, loss: $0.loss, score: $0.score)
            })
        }
        // Uma grade igual em qualquer ordem não ajuda a escolher: cada desenho aparece uma vez só.
        var out: [PageLayout] = [], known = Set(layouts(for: photos).map { LayoutEngine.signature($0.rects) })
        for i in 0..<60 { for l in lists where i < l.count { if known.insert(LayoutEngine.signature(l[i].rects)).inserted { out.append(l[i]) } } }
        return Array(out.prefix(limit))
    }

    /// Layouts para uma página só.
    public func pageLayouts(for photos: [Photo], side: Side) -> [PageLayout] {
        pageBlocks(photos, from: 0, k: photos.count, side: side, limit: 60).map {
            PageLayout(id: $0.id, rects: $0.rects, score: $0.score)
        }
    }

    public static func signature(_ r: [CGRect]) -> String {
        r.map { "\(Int(($0.minX * 40).rounded())),\(Int(($0.minY * 40).rounded())),\(Int(($0.width * 40).rounded())),\(Int(($0.height * 40).rounded()))" }.joined(separator: ";")
    }
}

// MARK: Rascunho do álbum

public enum Draft {
    /// Divide as fotos, já em ordem, cortando nas maiores pausas de tempo.
    public static func split(_ photos: [Photo], spreads: Int) -> [[Photo]] {
        let n = photos.count
        guard n > 0 else { return [] }
        let k = min(max(spreads, 1), n), avg = Double(n) / Double(k)
        let lo = max(1, Int((avg * 0.5).rounded(.down))), hi = min(LayoutEngine.maxPhotos, max(lo + 1, Int((avg * 1.7).rounded(.up))))
        let gaps: [Double] = (0..<n).map { i in
            guard i > 0, let a = photos[i - 1].date, let b = photos[i].date else { return 0 }
            return log1p(max(0, b.timeIntervalSince(a)))
        }
        // Custo menor quando o corte cai numa pausa grande e o grupo fica perto da média.
        var cost = [[Double]](repeating: .init(repeating: .infinity, count: n + 1), count: k + 1)
        var from = [[Int]](repeating: .init(repeating: 0, count: n + 1), count: k + 1)
        cost[0][0] = 0
        for g in 1...k {
            for e in 1...n {
                for s in stride(from: min(lo, e), through: min(hi, e), by: 1) where cost[g - 1][e - s].isFinite {
                    let d = (Double(s) - avg) / avg
                    let c = cost[g - 1][e - s] + d * d * 4 - (e - s > 0 ? gaps[e - s] : 0)
                    if c < cost[g][e] { cost[g][e] = c; from[g][e] = e - s }
                }
            }
        }
        guard cost[k][n].isFinite else { return stride(from: 0, to: n, by: hi).map { Array(photos[$0..<min($0 + hi, n)]) } }
        var out: [[Photo]] = [], e = n
        for g in stride(from: k, to: 0, by: -1) { out.insert(Array(photos[from[g][e]..<e]), at: 0); e = from[g][e] }
        return out
    }
}
