import SwiftUI
import AppKit
import ComposeCore

// Os menus do app, com o desenho e o comportamento dos do Select: painel próprio, linhas de 30, clicar fora ou Esc fecha.

struct PopItem {
    var title: String, icon: Glyph?, key = "", on = false
    /// Um traço antes desta linha.
    var line = false, disabled = false
    var action: () -> Void
    init(_ title: String, icon: Glyph? = nil, key: String = "", on: Bool = false, line: Bool = false, disabled: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.icon = icon; self.key = key; self.on = on; self.line = line; self.disabled = disabled; self.action = action
    }
}

struct Pop: Identifiable {
    enum Kind { case items([PopItem], checks: Bool), filters(Editor) }
    let id = UUID()
    /// O botão que abriu, ou um ponto sem tamanho no caso do botão direito.
    var spot: CGRect, owner: String, kind: Kind, width: CGFloat
}

@MainActor @Observable final class Pops {
    static let shared = Pops()
    private(set) var pop: Pop?
    /// Linha acesa, pelo mouse ou pelas setas.
    var hot: Int?
    @ObservationIgnored var frame = CGRect.zero
    static let row: CGFloat = 30, rule: CGFloat = 13, pad: CGFloat = 5

    static func height(_ l: [PopItem]) -> CGFloat { l.reduce(pad * 2) { $0 + row + ($1.line ? rule : 0) } }
    private static func text(_ s: String) -> CGFloat { ((s as NSString).size(withAttributes: [.font: NSFont(name: "InterTight-Regular", size: 12) ?? .systemFont(ofSize: 12)]).width).rounded(.up) }

    /// Escolha de um valor: o texto alinha com o do botão, e o sinal fica sempre à direita.
    func pick(_ l: [PopItem], under r: CGRect, owner: String) {
        let w = l.map { Self.text($0.title) }.max() ?? 0
        open(Pop(spot: r, owner: owner, kind: .items(l, checks: true), width: min(420, max(r.width, w + 62))))
        hot = l.firstIndex { $0.on }
    }
    /// Menu do botão direito.
    func menu(_ l: [PopItem], at p: CGPoint) { menu(l, under: CGRect(origin: p, size: .zero), owner: "") }
    func menu(_ l: [PopItem], under r: CGRect, owner: String) {
        guard !l.isEmpty else { return }
        let w = l.map { Self.text($0.title) + ($0.icon == nil ? 0 : 29) + ($0.key.isEmpty ? 0 : Self.text($0.key) + 30) }.max() ?? 0
        open(Pop(spot: r, owner: owner, kind: .items(l, checks: false), width: max(250, w + 62)))
    }
    func filters(_ e: Editor, under r: CGRect) { open(Pop(spot: r, owner: "Filtros", kind: .filters(e), width: 332)) }

    private func open(_ p: Pop) { Tips.shared.hide(); frame = .zero; hot = nil; withAnimation(Motion.open) { pop = p } }
    func close() { if pop != nil { withAnimation(Motion.close) { pop = nil } } }
    func run(_ i: PopItem) { guard !i.disabled else { return }; close(); i.action() }

    /// Setas, Return e Esc. Com um menu aberto, nenhuma tecla chega ao álbum.
    func key(_ e: NSEvent) -> Bool {
        guard let p = pop else { return false }
        if e.modifierFlags.contains(.command) { close(); return false }
        if e.keyCode == 53 { close(); return true }
        guard case .items(let l, _) = p.kind else { return true }
        switch e.keyCode {
        case 125, 126:
            let up = e.keyCode == 126, all = l.indices.filter { !l[$0].disabled }
            guard !all.isEmpty else { break }
            if let h = hot, let k = all.firstIndex(of: h) { hot = all[(k + (up ? all.count - 1 : 1)) % all.count] } else { hot = up ? all.last : all.first }
        case 36, 76, 49: if let h = hot, l.indices.contains(h) { run(l[h]) }
        default: break
        }
        return true
    }
    /// Clicar fora só fecha o menu. O botão direito fecha e já pode abrir o próximo.
    func click(_ e: NSEvent, at p: CGPoint) -> Bool {
        guard pop != nil, !frame.contains(p) else { return false }
        close(); return e.type == .leftMouseDown && !e.modifierFlags.contains(.control)
    }
}

/// Desenha o menu aberto por cima de tudo, inclusive das janelas de diálogo.
struct PopLayer: View {
    @State private var s = Pops.shared
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                Color.clear.allowsHitTesting(false)
                if let p = s.pop { panel(p, g.size).id(p.id) }
            }.frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
                .onChange(of: g.size) { s.close() }
        }
    }
    private func panel(_ p: Pop, _ size: CGSize) -> some View {
        let menu = p.spot.height == 0, gap: CGFloat = menu ? 0 : 9
        let want: CGFloat = switch p.kind { case .items(let l, _): Pops.height(l); case .filters(let e): FilterMenu.height(e) }
        // Abre para baixo; se não couber, para cima; se não couber em nenhum, no lado maior, com rolagem.
        let below = size.height - p.spot.maxY - gap - 12, above = p.spot.minY - gap - 12, down = want <= below || below >= above || menu
        let h = min(want, 600, menu ? size.height - 24 : max(80, down ? below : above))
        let x = max(12, min(p.spot.minX, size.width - p.width - 12)), y = menu ? max(12, min(p.spot.minY, size.height - h - 12)) : down ? p.spot.maxY + gap : p.spot.minY - gap - h
        return Group {
            switch p.kind {
            case .items(let l, let c): PopList(list: l, checks: c, scroll: h < want)
            case .filters(let e): FilterMenu(e: e)
            }
        }
        .frame(width: p.width, height: h).menuPanel()
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("root")) } action: { Pops.shared.frame = $0 }
        .at(x, y).transition(.unfold(down ? .topLeading : .bottomLeading))
    }
}

struct PopList: View {
    var list: [PopItem], checks: Bool, scroll: Bool
    @State private var s = Pops.shared
    var body: some View {
        ScrollViewReader { r in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(list.enumerated()), id: \.offset) { k, i in
                        if i.line { MenuRule() }
                        Button { s.run(i) } label: { label(i, k) }.buttonStyle(.plain).disabled(i.disabled).id(k)
                            .onHover { if $0 { s.hot = i.disabled ? nil : k } else if s.hot == k { s.hot = nil } }
                            .accessibilityAddTraits(i.on ? .isSelected : [])
                    }
                }.padding(Pops.pad)
            }.scrollIndicators(.never).scrollDisabled(!scroll)
                .onAppear { if scroll, let k = s.hot { r.scrollTo(k, anchor: .center) } }
                .onChange(of: s.hot) { if scroll, let k = s.hot, NSApp.currentEvent?.type == .keyDown { r.scrollTo(k) } }
        }
    }
    private func label(_ i: PopItem, _ k: Int) -> some View {
        HStack(spacing: checks ? 8 : 12) {
            if let g = i.icon { Ico(g, 17).foregroundStyle(Mira.mute) }
            Text(i.title).font(.ui(12)).foregroundStyle(Mira.t1).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 0)
            if !i.key.isEmpty { Text(i.key).font(.mono(11)).foregroundStyle(Mira.mute) }
            if checks { Ico(.check, 13).foregroundStyle(Mira.t1).opacity(i.on ? 1 : 0).frame(width: 12) }
        }.padding(.horizontal, 7).frame(height: Pops.row).contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 4).fill(Mira.raised2).opacity(s.hot == k ? 1 : 0)).opacity(i.disabled ? 0.45 : 1).animation(Motion.hover, value: s.hot)
    }
}

/// Estrelas, etiquetas e pastas, como o menu "More" do Select. Fica aberto enquanto a pessoa escolhe.
struct FilterMenu: View {
    @Bindable var e: Editor
    static let names = ["vermelho", "amarelo", "verde", "azul", "roxo"]
    static func folders(_ e: Editor) -> [(String, Int)] { Dictionary(grouping: e.shots, by: \.folder).map { ($0.key, $0.value.count) }.sorted { $0.0.localizedStandardCompare($1.0) == .orderedAscending } }
    static func height(_ e: Editor) -> CGFloat { 235 + CGFloat(max(1, folders(e).count)) * Pops.row }
    var body: some View {
        let stars = Dictionary(grouping: e.shots, by: \.stars).mapValues(\.count), tags = Dictionary(grouping: e.shots, by: { $0.label ?? "" }).mapValues(\.count), folders = Self.folders(e)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                title(tr("Estrelas")).padding(.top, -7)
                HStack(spacing: 5) {
                    ForEach([5, 4, 3, 2, 1, 0], id: \.self) { n in
                        Button { flip(&e.starFilter, n) } label: { HStack(spacing: 3) { Text("\(n)").font(.mono(11)); Ico(.star, 12).foregroundStyle(n == 0 ? Mira.faint : Mira.t1) } }
                            .buttonStyle(PlainButton(on: e.starFilter.contains(n), width: 46.5)).tip(count(stars[n] ?? 0)).accessibilityLabel(n == 0 ? tr("Sem estrelas") : n == 1 ? tr("1 estrela") : tr("\(n) estrelas")).accessibilityAddTraits(e.starFilter.contains(n) ? .isSelected : [])
                    }
                }.padding(.horizontal, 7).frame(height: 30)
                title(tr("Etiquetas"))
                HStack(spacing: 6) {
                    ForEach(Self.names + [""], id: \.self) { x in TagDot(color: x.isEmpty ? nil : Mira.label(x), on: e.labelFilter.contains(x)) { flip(&e.labelFilter, x) }.tip((x.isEmpty ? tr("Sem etiqueta") : tr(key: x.capitalized)) + " · " + count(tags[x] ?? 0)).accessibilityLabel(x.isEmpty ? tr("Sem etiqueta") : tr(key: x.capitalized)) }
                }.padding(.horizontal, 3).frame(height: 25)
                Rectangle().fill(Mira.line).frame(height: 1).padding(.horizontal, 7).padding(.top, 12)
                title(tr("Pastas"))
                if folders.isEmpty { Text(tr("Importe fotos para filtrar por pasta.")).font(.ui(12)).foregroundStyle(Mira.dim).padding(.horizontal, 8).frame(height: Pops.row) }
                ForEach(folders, id: \.0) { f in CheckLine(title: f.0, count: f.1, on: e.folderFilter.contains(f.0)) { flip(&e.folderFilter, f.0) } }
                Button(tr("Limpar filtros")) { e.starFilter = []; e.labelFilter = []; e.folderFilter = [] }.buttonStyle(PlainButton(width: 304)).disabled(e.filterCount == 0).padding(.horizontal, 7).padding(.top, 12)
            }.padding(.horizontal, 7).padding(.vertical, 14)
        }.scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
    }
    private func title(_ t: String) -> some View { SectionLabel(t).padding(.horizontal, 7).padding(.top, 14).padding(.bottom, 7).frame(height: 33, alignment: .bottom) }
    private func count(_ n: Int) -> String { n == 1 ? tr("1 foto") : tr("\(num(n)) fotos") }
    private func flip<T: Hashable>(_ s: inout Set<T>, _ v: T) { if s.remove(v) == nil { s.insert(v) } }
}

struct CheckLine: View {
    var title: String, count: Int, on: Bool, action: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(title).font(.ui(12)).foregroundStyle(Mira.t1).lineLimit(1).truncationMode(.middle).frame(maxWidth: .infinity, alignment: .leading)
                Text(num(count)).font(.mono(11)).foregroundStyle(Mira.mute)
                RoundedRectangle(cornerRadius: 3).fill(on ? Mira.t1 : .clear).overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Mira.dim, lineWidth: on ? 0 : 1)).overlay { Ico(.check, 12, weight: 2.4).foregroundStyle(Mira.ink).opacity(on ? 1 : 0) }.frame(width: 14, height: 14)
            }.padding(.horizontal, 7).frame(height: Pops.row).contentShape(Rectangle()).background(RoundedRectangle(cornerRadius: 4).fill(Mira.raised2).opacity(over ? 1 : 0))
        }.buttonStyle(.plain).onHover { over = $0 }.animation(Motion.hover, value: over).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Uma cor de etiqueta: cresce sob o mouse e ganha um anel quando vale.
struct TagDot: View {
    var color: Color?, on: Bool, action: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: action) {
            Circle().fill(color ?? .clear).overlay { if color == nil { Circle().strokeBorder(Mira.dim, lineWidth: 1.5) } }.frame(width: 14, height: 14).scaleEffect(over ? 1.35 : 1)
                .overlay { Circle().strokeBorder(Mira.t1, lineWidth: 1.5).frame(width: 21, height: 21).opacity(on ? 1 : 0) }.frame(width: 25, height: 25).contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { over = $0 }.animation(Motion.hover, value: over).animation(Motion.hover, value: on).accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct MenuRule: View { var body: some View { Rectangle().fill(Mira.line).frame(height: 1).padding(6) } }

/// Botão que abre um menu e sabe onde está na janela.
struct PopButton<L: View>: View {
    var name: String, open: (CGRect) -> Void
    @ViewBuilder var label: L
    @State private var spot = CGRect.zero
    var body: some View {
        Button { open(spot) } label: { label.contentShape(Rectangle()) }.buttonStyle(.plain)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("root")) } action: { spot = $0 }.accessibilityLabel(name)
    }
}

/// Recebe só o clique do botão direito (ou Control e clique); todo o resto passa para o que está embaixo.
struct RightClick: NSViewRepresentable {
    /// Recebe o ponto dentro da área e devolve as linhas do menu.
    let items: (CGPoint) -> [PopItem]
    final class Catcher: NSView {
        var items: ((CGPoint) -> [PopItem])?
        override var isFlipped: Bool { true }
        private static func wants(_ e: NSEvent?) -> Bool { e?.type == .rightMouseDown || e?.type == .leftMouseDown && e?.modifierFlags.contains(.control) == true }
        override func hitTest(_ p: NSPoint) -> NSView? { Self.wants(NSApp.currentEvent) ? super.hitTest(p) : nil }
        override func rightMouseDown(with e: NSEvent) { show(e) }
        override func mouseDown(with e: NSEvent) { if Self.wants(e) { show(e) } else { super.mouseDown(with: e) } }
        private func show(_ e: NSEvent) {
            guard let h = window?.contentView?.bounds.height, let l = items?(convert(e.locationInWindow, from: nil)) else { return }
            Pops.shared.menu(l, at: CGPoint(x: e.locationInWindow.x, y: h - e.locationInWindow.y))
        }
    }
    func makeNSView(context: Context) -> Catcher { Catcher() }
    func updateNSView(_ v: Catcher, context: Context) { v.items = items }
}

extension View {
    func rightMenu(_ items: @escaping () -> [PopItem]) -> some View { overlay { RightClick { _ in items() }.accessibilityHidden(true) } }
    /// Painel de menu: fundo, contorno, canto e sombra do guia.
    func menuPanel() -> some View {
        background(Mira.raised).clipShape(RoundedRectangle(cornerRadius: 10)).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Mira.line2).allowsHitTesting(false))
            .shadow(color: Mira.menuShade, radius: 18, y: 14)
    }
    /// Posição num ZStack alinhado no canto; diferente de `offset`, a animação parte do canto do próprio menu.
    func at(_ x: CGFloat, _ y: CGFloat) -> some View { alignmentGuide(.leading) { _ in -x }.alignmentGuide(.top) { _ in -y } }
}

extension AnyTransition {
    /// Janelas: crescem um pouco ao abrir e somem mais rápido.
    static var dialog: AnyTransition { .asymmetric(insertion: .scale(scale: 0.96).combined(with: .opacity), removal: .scale(scale: 0.98).combined(with: .opacity).animation(Motion.close)) }
    /// Cresce um pouco a partir do botão; ao fechar, encolhe, mais rápido.
    static func unfold(_ a: UnitPoint) -> AnyTransition {
        .asymmetric(insertion: .scale(scale: 0.94, anchor: a).combined(with: .opacity).combined(with: .offset(y: a == .bottomLeading ? 6 : -6)),
                    removal: .scale(scale: 0.98, anchor: a).combined(with: .opacity).animation(Motion.close))
    }
}
