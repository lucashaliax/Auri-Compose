import SwiftUI
import ComposeCore

/// Edição livre: mover e redimensionar os quadros à mão, com linhas-guia que puxam para o lugar certo.
struct FreeEdit: View {
    var e: Editor
    var body: some View {
        GeometryReader { g in
            let W = e.spec.W, h = max(60, min(g.size.height - 56, (g.size.width - 80) / W)), w = h * W
            ZStack {
                // Dois cliques fora da lâmina também concluem.
                Mira.lcd.contentShape(Rectangle()).onTapGesture { if NSApp.currentEvent?.clickCount == 2 { e.enter(.montar); return }; withAnimation(Motion.dim) { e.selection = []; e.textSelection = nil } }
                if let s = e.current {
                    ZStack(alignment: .topLeading) {
                        Paper(e: e, s: s, height: h).id(s.id).allowsHitTesting(false)
                        if e.spec.safeCM > 0 { let m = e.spec.units(cm: e.spec.safeCM) * h; Rectangle().strokeBorder(Color(hex: 0x5F9F5C).opacity(0.7), lineWidth: 1).frame(width: w - 2 * m, height: h - 2 * m).offset(x: m, y: m).allowsHitTesting(false) }
                        Color.clear.contentShape(Rectangle()).onTapGesture { withAnimation(Motion.dim) { e.selection = []; e.textSelection = nil } }
                        ForEach(s.items) { it in Handle(e: e, id: it.id, rect: it.rect, h: h, isText: false, name: e.photoMap[it.photoID]?.name ?? "Foto") }
                        ForEach(s.texts) { t in Handle(e: e, id: t.id, rect: t.rect, h: h, isText: true, name: t.text) }
                        ForEach(e.guides, id: \.self) { q in Rectangle().fill(Mira.red).frame(width: q.vertical ? 1 : w, height: q.vertical ? h : 1).offset(x: q.vertical ? q.at * h - 0.5 : 0, y: q.vertical ? 0 : q.at * h - 0.5).allowsHitTesting(false) }
                    }.frame(width: w, height: h).track(\.free)
                } else { Text("Escolha uma lâmina para editar.").font(.ui(13)).foregroundStyle(Mira.mute) }
                if e.current != nil {
                    HStack(spacing: 6) {
                        IconButton(icon: "chevron.left", name: "Lâmina anterior", key: "←", framed: false) { e.go(e.active - 1) }.disabled(e.active == 0)
                        Text("Lâmina \(e.active + 1)").font(.mono(11)).foregroundStyle(Mira.dim).lineLimit(1).frame(width: 84)
                        IconButton(icon: "chevron.right", name: "Próxima lâmina", key: "→", framed: false) { e.go(e.active + 1) }.disabled(e.active + 1 >= e.spreads.count)
                    }.frame(maxHeight: .infinity, alignment: .bottom)
                }
            }
        }
    }
}

struct Handle: View {
    var e: Editor, id: UUID, rect: CGRect, h: CGFloat, isText: Bool, name: String
    @State private var from: [UUID: CGRect] = [:]
    private var on: Bool { isText ? e.textSelection == id : e.selection.contains(id) }

    var body: some View {
        let r = CGRect(x: rect.minX * h, y: rect.minY * h, width: rect.width * h, height: rect.height * h)
        ZStack {
            Rectangle().fill(.clear).contentShape(Rectangle())
            if on { Rectangle().strokeBorder(Mira.red, lineWidth: 1.5) }
            if on { ForEach(0..<8, id: \.self) { k in knob(k, r.size) } }
        }.frame(width: r.width, height: r.height)
            .rightMenu {
                isText ? [PopItem("Apagar texto", icon: "trash", key: "Del") { e.removeText(id) }]
                    : [PopItem("Trazer para a frente", icon: "square.3.layers.3d.top.filled") { e.selection = [id]; e.arrange(front: true) }, PopItem("Enviar para trás", icon: "square.3.layers.3d.bottom.filled") { e.selection = [id]; e.arrange(front: false) }, PopItem("Tirar da lâmina", icon: "minus.circle", key: "Del", line: true) { e.remove([id]) }]
            }
            .offset(x: r.minX, y: r.minY)
            .onTapGesture { select(Mods.now.contains(.shift) || Mods.now.contains(.command)) }
            .gesture(DragGesture(minimumDistance: 2, coordinateSpace: .named("root")).onChanged { d in
                if from.isEmpty { if !on { select(false) }; from = rects() }
                move(CGSize(width: d.translation.width / h, height: d.translation.height / h))
            }.onEnded { _ in finish() })
            .accessibilityElement().accessibilityLabel(name)
    }

    private func select(_ add: Bool) {
        withAnimation(Motion.dim) {
            if isText { e.textSelection = id; e.selection = [] } else { e.textSelection = nil; if add { if e.selection.remove(id) == nil { e.selection.insert(id) } } else { e.selection = [id] } }
        }
    }
    private func rects() -> [UUID: CGRect] {
        guard let s = e.current else { return [:] }
        if isText { return [id: rect] }
        return Dictionary(s.items.filter { e.selection.contains($0.id) }.map { ($0.id, $0.rect) }, uniquingKeysWith: { a, _ in a })
    }
    private func finish() { from = [:]; e.endGesture(); withAnimation(Motion.dim) { e.guides = [] } }

    /// Linhas em que um quadro pode encaixar: as outras fotos, a borda, a dobra, o centro e a margem de segurança.
    private func lines(_ skip: Set<UUID>) -> (x: [CGFloat], y: [CGFloat]) {
        let W = e.spec.W, m = e.spec.units(cm: e.spec.safeCM), g = e.spec.units(pt: e.current?.gapPt ?? e.spec.gapPt)
        var x = [0, m, W / 2, W - m, W], y = [0, m, 0.5, 1 - m, 1]
        for i in e.current?.items ?? [] where !skip.contains(i.id) {
            x += [i.rect.minX, i.rect.midX, i.rect.maxX, i.rect.maxX + g, i.rect.minX - g]; y += [i.rect.minY, i.rect.midY, i.rect.maxY, i.rect.maxY + g, i.rect.minY - g]
        }
        return (x, y)
    }
    private func snap(_ edges: [CGFloat], _ l: [CGFloat]) -> (CGFloat, CGFloat)? {
        let tol = 6 / h; var best: (CGFloat, CGFloat)?
        for a in edges { for b in l where abs(b - a) < tol && abs(b - a) < abs(best?.0 ?? tol) { best = (b - a, b) } }
        return best
    }
    private func move(_ d: CGSize) {
        guard let f = from.values.first else { return }
        let u = from.values.dropFirst().reduce(f) { $0.union($1) }
        var dx = d.width, dy = d.height
        if Mods.now.contains(.shift) { if abs(dx) > abs(dy) { dy = 0 } else { dx = 0 } }
        var gs: [Editor.Guide] = []
        if !Mods.now.contains(.command) {
            let l = lines(Set(from.keys)), b = u.offsetBy(dx: dx, dy: dy)
            if let s = snap([b.minX, b.midX, b.maxX], l.x) { dx += s.0; gs.append(.init(vertical: true, at: s.1)) }
            if let s = snap([b.minY, b.midY, b.maxY], l.y) { dy += s.0; gs.append(.init(vertical: false, at: s.1)) }
        }
        e.guides = gs; e.setRects(from.mapValues { $0.offsetBy(dx: dx, dy: dy) }, key: "mover")
    }

    /// 0 a 7: cantos e lados, a partir do canto de cima à esquerda, no sentido do relógio.
    private static let dirs: [(CGFloat, CGFloat)] = [(-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0)]
    private func knob(_ k: Int, _ s: CGSize) -> some View {
        let v = Self.dirs[k]
        return RoundedRectangle(cornerRadius: 1.5).fill(.white).overlay(RoundedRectangle(cornerRadius: 1.5).strokeBorder(Mira.red, lineWidth: 1.2)).frame(width: 8, height: 8).padding(5).contentShape(Rectangle())
            .pointerStyle(.frameResize(position: v.0 < 0 ? (v.1 < 0 ? .topLeading : v.1 > 0 ? .bottomLeading : .leading) : v.0 > 0 ? (v.1 < 0 ? .topTrailing : v.1 > 0 ? .bottomTrailing : .trailing) : (v.1 < 0 ? .top : .bottom)))
            .position(x: s.width / 2 * (1 + v.0), y: s.height / 2 * (1 + v.1))
            .highPriorityGesture(DragGesture(minimumDistance: 1, coordinateSpace: .named("root")).onChanged { d in
                if from.isEmpty { from = [id: rect] }
                resize(v, CGSize(width: d.translation.width / h, height: d.translation.height / h))
            }.onEnded { _ in finish() })
    }
    /// Quadro novo ao puxar um lado ou um canto. `keep` mantém a proporção, em qualquer um deles; `center` cresce a partir do meio.
    static func sized(_ o: CGRect, _ v: (CGFloat, CGFloat), _ dx: CGFloat, _ dy: CGFloat, keep: Bool, center: Bool) -> CGRect {
        let both: CGFloat = center ? 2 : 1, small: CGFloat = 0.03
        var w = max(small, o.width + v.0 * dx * both), t = max(small, o.height + v.1 * dy * both)
        if keep {
            let k = max(v.0 != 0 && v.1 != 0 ? max(w / o.width, t / o.height) : v.0 != 0 ? w / o.width : t / o.height, small / min(o.width, o.height))
            w = o.width * k; t = o.height * k
        }
        // O lado oposto fica parado. Puxando uma aresta com a proporção travada, o outro sentido cresce por igual para os dois lados.
        return CGRect(x: center || v.0 == 0 ? o.midX - w / 2 : v.0 < 0 ? o.maxX - w : o.minX, y: center || v.1 == 0 ? o.midY - t / 2 : v.1 < 0 ? o.maxY - t : o.minY, width: w, height: t)
    }
    private func resize(_ v: (CGFloat, CGFloat), _ d: CGSize) {
        guard let o = from[id] else { return }
        let f = Mods.now, both: CGFloat = f.contains(.option) ? 2 : 1
        var gs: [Editor.Guide] = [], dx = d.width, dy = d.height
        let l = lines([id])
        if v.0 != 0, let s = snap([(v.0 < 0 ? o.minX : o.maxX) + dx], l.x), !f.contains(.command) { dx += s.0; gs.append(.init(vertical: true, at: s.1)) }
        if v.1 != 0, let s = snap([(v.1 < 0 ? o.minY : o.maxY) + dy], l.y), !f.contains(.command) { dy += s.0; gs.append(.init(vertical: false, at: s.1)) }
        let keep = f.contains(.shift)
        // Com a proporção travada, a linha-guia só vale no lado que está sendo puxado.
        if keep, v.0 != 0, v.1 != 0 { gs = [] }
        let r = Self.sized(o, v, dx, dy, keep: keep, center: both == 2)
        e.guides = gs; e.setRects([id: r], key: "medir")
    }
}
