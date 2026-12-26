import Foundation
import ComposeCore

/// Layouts da pessoa: favoritos, rejeitados e os que ela criou. Valem para todos os projetos.
@Observable final class Shelf {
    static let shared = Shelf()
    struct Own: Codable, Identifiable, Hashable { var id = UUID(); var rects: [CGRect]; var seq: String; var W: CGFloat }
    struct Data: Codable { var own: [Own] = []; var fav: [String: [CGRect]] = [:]; var rejected: Set<String> = []; var uses: [String: Int] = [:] }
    private(set) var data = Data()
    private let url = Files.support.appendingPathComponent("layouts.json")

    init() { if let v = Safe.load(Data.self, url) { data = v; data.own.removeAll { $0.rects.isEmpty || $0.rects.count != $0.seq.count } } }
    private func save() { Safe.store(data, url) }

    static func seq(_ p: [Photo]) -> String { String(p.map(\.orientation)) }
    static func key(_ r: [CGRect], _ seq: String, _ W: CGFloat) -> String { "\(seq)|\(Int((W * 50).rounded()))|\(LayoutEngine.signature(r))" }

    func isFav(_ k: String) -> Bool { data.fav[k] != nil }
    func isRejected(_ k: String) -> Bool { data.rejected.contains(k) }
    func toggleFav(_ k: String, _ r: [CGRect]) { if data.fav.removeValue(forKey: k) == nil { data.fav[k] = r; data.rejected.remove(k) }; save() }
    func toggleReject(_ k: String) { if data.rejected.remove(k) == nil { data.rejected.insert(k); data.fav[k] = nil }; save() }
    func used(_ k: String) { data.uses[k, default: 0] += 1; save() }

    func addOwn(_ r: [CGRect], _ seq: String, _ W: CGFloat) -> Bool {
        let s = LayoutEngine.signature(r)
        guard !data.own.contains(where: { $0.seq == seq && LayoutEngine.signature($0.rects) == s }) else { return false }
        data.own.insert(Own(rects: r, seq: seq, W: W), at: 0); save(); return true
    }
    func removeOwn(_ id: UUID) { data.own.removeAll { $0.id == id }; save() }

    /// Favoritos e layouts próprios que servem para estas fotos nesta lâmina.
    func matching(_ p: [Photo], _ W: CGFloat) -> [PageLayout] {
        let q = Shelf.seq(p)
        let own = data.own.filter { $0.seq == q && abs($0.W - W) < 0.02 }.map { PageLayout(id: "proprio:\($0.id.uuidString)", rects: $0.rects, isOwn: true) }
        let pre = "\(q)|\(Int((W * 50).rounded()))|"
        let fav = data.fav.filter { $0.key.hasPrefix(pre) }.sorted { ((data.uses[$0.key] ?? 0), $1.key) > ((data.uses[$1.key] ?? 0), $0.key) }.map { PageLayout(id: "fav:" + $0.key, rects: $0.value) }
        return own + fav
    }
}

struct Recent: Codable, Identifiable, Hashable {
    var path: String, name: String, photos: Int, used: Int, spreads: Int, modified: Date, exported: Date?, cover: String?
    var id: String { path }
}

@Observable final class Recents {
    static let shared = Recents()
    private(set) var list: [Recent] = []
    private let url = Files.support.appendingPathComponent("recentes.json")
    init() { list = Safe.load([Recent].self, url) ?? [] }
    private func save() { Safe.store(list, url) }
    func put(_ r: Recent) { list.removeAll { $0.path == r.path }; list.insert(r, at: 0); save() }
    func remove(_ p: String) { list.removeAll { $0.path == p }; save() }
}
