import SwiftUI
import ComposeCore

/// Medidas da tela, usadas para saber em cima do que o mouse está.
@MainActor final class Geo {
    static let shared = Geo()
    var canvas: CGRect = .zero
    var timeline: CGRect = .zero
    var browser: CGRect = .zero
    var free: CGRect = .zero

    struct CanvasMetrics {
        var size: CGSize, W: CGFloat, scroll: CGFloat
        static let gap: CGFloat = 30
        var sw: CGFloat { max(80, min(size.width * 0.66, (size.height - 62) * W)) }
        var sh: CGFloat { sw / W }
        var top: CGFloat { max(8, (size.height - 26 - sh) / 2) }
        func x(_ i: Int) -> CGFloat { size.width / 2 + (CGFloat(i) - scroll) * (sw + Self.gap) - sw / 2 }
        func rect(_ i: Int) -> CGRect { CGRect(x: x(i), y: top, width: sw, height: sh) }
    }

    struct TimelineMetrics {
        struct Cell { var spread: Int; var index: Int; var id: UUID; var photo: UUID; var rect: CGRect }
        var cells: [Cell] = [], groups: [CGRect] = [], width: CGFloat = 0
        static let height: CGFloat = 56, pad: CGFloat = 10, space: CGFloat = 10, bar: CGFloat = 5, top: CGFloat = 16

        @MainActor init(_ e: Editor) {
            var x: CGFloat = 0
            for (i, s) in e.spreads.enumerated() {
                let x0 = x; x += Self.bar + Self.pad
                for (k, it) in s.items.enumerated() {
                    let a = min(max(e.photoMap[it.photoID]?.aspect ?? 1.5, 0.6), 1.8), w = a >= 1 ? 74 : 74 * max(a, 0.56) * 0.8, h = min(Self.height, w / a)
                    cells.append(Cell(spread: i, index: k, id: it.id, photo: it.photoID, rect: CGRect(x: x, y: Self.top + (Self.height - h) / 2, width: w, height: h)))
                    x += w + (k == s.items.count - 1 ? 0 : Self.space)
                }
                if s.items.isEmpty { x += 40 }
                x += Self.pad; groups.append(CGRect(x: x0 + Self.bar, y: 0, width: x - x0 - Self.bar, height: Self.height + Self.top * 2))
            }
            width = x + Self.bar
        }
        @MainActor func offset(_ e: Editor, _ w: CGFloat) -> CGFloat {
            let g = groups.indices.contains(e.active) ? groups[e.active].midX : (groups.last?.maxX ?? 0) + 40
            return w / 2 - g + e.timelineScroll
        }
        /// Onde uma foto entraria se fosse solta em `x`.
        func slot(_ x: CGFloat) -> (Int, Int, CGFloat)? {
            guard let g = groups.firstIndex(where: { x >= $0.minX - Self.bar && x <= $0.maxX }) else { return nil }
            let c = cells.filter { $0.spread == g }
            guard let f = c.first else { return (g, 0, groups[g].midX) }
            for y in c where x < y.rect.midX { return (g, y.index, y.index == 0 ? f.rect.minX - Self.space / 2 : (c[y.index - 1].rect.maxX + y.rect.minX) / 2) }
            return (g, c.count, c.last!.rect.maxX + Self.space / 2)
        }
        /// O espaço entre duas fotos da mesma lâmina, para cortar.
        func between(_ x: CGFloat) -> (Int, Int, CGFloat)? {
            for (a, b) in zip(cells, cells.dropFirst()) where a.spread == b.spread && x > a.rect.maxX - 1 && x < b.rect.minX + 1 { return (a.spread, b.index, (a.rect.maxX + b.rect.minX) / 2) }
            return nil
        }
    }
}

enum DropTarget: Equatable {
    case slot(UUID)
    case spread(Int)
    case background(Int)
    case newSpread(Int)
    case timeline(Int, Int, CGFloat)
    case out
    case free(CGPoint)
}

/// O arrasto em andamento.
@MainActor @Observable final class DragState {
    static let shared = DragState()
    enum Source { case browser, album }
    var photos: [UUID] = []
    var items: [UUID] = []
    var source = Source.browser
    var at: CGPoint = .zero
    private(set) var target: DropTarget?
    var on: Bool { !photos.isEmpty }

    var text: String? {
        guard on, let t = target else { return nil }
        let n = photos.count, w = n == 1 ? tr("a foto") : tr("\(n) fotos")
        return switch t {
        case .slot: source == .album ? tr("Trocar as duas fotos de lugar") : tr("Trocar por esta foto")
        case .spread(let i): tr("Juntar \(w) à lâmina \(i + 1)")
        case .background(let i): tr("Usar como fundo da lâmina \(i + 1)")
        case .newSpread(let i): tr("Criar a lâmina \(i + 1) com \(w)")
        case .timeline(let i, _, _): source == .album ? tr("Mover para a lâmina \(i + 1)") : tr("Juntar \(w) à lâmina \(i + 1)")
        case .out: tr("Tirar \(w) da lâmina")
        case .free: tr("Colocar \(w) aqui")
        }
    }

    func start(photos p: [UUID], items i: [UUID], source s: Source) { photos = p; items = i; source = s; target = nil }

    func moved(_ p: CGPoint, _ e: Editor) {
        at = p
        let t = find(p, e)
        if t != target { withAnimation(Motion.hover) { target = t } }
    }

    static func backgroundSpot(_ r: CGRect) -> CGRect { CGRect(x: r.midX - 20, y: r.maxY - 30, width: 40, height: 22) }

    private func find(_ p: CGPoint, _ e: Editor) -> DropTarget? {
        let g = Geo.shared, opt = Mods.now.contains(.option)
        if e.mode == .editar {
            guard g.free.contains(p), source == .browser else { return nil }
            let u = g.free.height
            return .free(CGPoint(x: (p.x - g.free.minX) / u, y: (p.y - g.free.minY) / u))
        }
        if g.canvas.contains(p) {
            let m = Geo.CanvasMetrics(size: g.canvas.size, W: e.spec.W, scroll: e.scroll), q = CGPoint(x: p.x - g.canvas.minX, y: p.y - g.canvas.minY)
            for i in 0...e.spreads.count {
                let r = m.rect(i)
                if i < e.spreads.count, q.x > r.maxX, q.x < r.maxX + Geo.CanvasMetrics.gap { return .newSpread(i + 1) }
                guard r.contains(q) else { continue }
                if i == e.spreads.count { return .newSpread(i) }
                if photos.count == 1, source == .browser, e.photoMap[photos[0]]?.phrase == nil, Self.backgroundSpot(r).insetBy(dx: -8, dy: -6).contains(q) { return .background(i) }
                let u = CGPoint(x: (q.x - r.minX) / r.height, y: (q.y - r.minY) / r.height)
                if photos.count == 1, opt == Prefs.shared.dropAdds, let hit = e.spreads[i].items.last(where: { $0.rect.contains(u) }) { return items.contains(hit.id) ? nil : .slot(hit.id) }
                if source == .album, items.allSatisfy({ id in e.spreads[i].items.contains { $0.id == id } }) { return nil }
                return .spread(i)
            }
            return q.x < m.x(0) ? .newSpread(0) : nil
        }
        if e.showTimeline, g.timeline.contains(p) {
            let t = Geo.TimelineMetrics(e), x = p.x - g.timeline.minX - t.offset(e, g.timeline.width)
            if let s = t.slot(x) { return .timeline(s.0, s.1, s.2) }
            return .newSpread(x < 0 ? 0 : e.spreads.count)
        }
        if e.showBrowser, g.browser.contains(p), source == .album { return .out }
        return nil
    }

    /// A frase entra na página em que foi solta: na esquerda vem antes das fotos, na direita vem depois.
    private func side(_ p: [UUID], _ n: Int, _ e: Editor) -> Int? {
        guard p.count == 1, let f = p.first, e.photoMap[f]?.phrase != nil else { return nil }
        let g = Geo.shared.canvas, m = Geo.CanvasMetrics(size: g.size, W: e.spec.W, scroll: e.scroll)
        return at.x - g.minX < m.rect(n).midX ? 0 : nil
    }

    func drop(_ e: Editor) {
        let (t, p, i, s) = (target, photos, items, source)
        withAnimation(Motion.hover) { photos = []; items = []; target = nil }
        switch t {
        case .slot(let id)?: if s == .album, let a = i.first { e.swap(a, id) } else if let a = p.first { e.replace(id, with: a) }
        case .spread(let n)?: let k = side(p, n, e); if s == .album { e.move(i, to: n, at: nil) } else { e.add(p, to: n, at: k) }
        case .background(let n)?: e.setBackground(p.first, n)
        case .newSpread(let n)?: if s == .album { e.moveToNew(i, at: n) } else { e.newSpread(at: n, photos: p) }
        case .timeline(let n, let k, _)?: if s == .album { e.move(i, to: n, at: k) } else { e.add(p, to: n, at: k) }
        case .out?: e.remove(Set(i))
        case .free(let c)?: e.dropFree(p, at: c)
        case nil: break
        }
    }
    func cancel() { photos = []; items = []; target = nil }
}
