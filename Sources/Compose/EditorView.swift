import SwiftUI
import ComposeCore

struct EditorView: View {
    @Bindable var e: Editor
    @State private var drag = DragState.shared
    @AppStorage("alturaFotos") private var browserH = 250.0
    @State private var startH: Double?
    @AppStorage("larguraPainel") private var panelW = 280.0
    @State private var startW: Double?
    @State private var room = CGSize(width: 1500, height: 940)
    /// O painel e a galeria nunca tomam o espaço das lâminas nem espremem os botões.
    private var sideW: CGFloat { min(CGFloat(panelW), max(240, room.width - 840)) }
    private var galleryH: CGFloat { min(CGFloat(browserH), max(120, room.height - 460)) }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                TopBar(e: e)
                // As telas ficam uma sobre a outra durante a troca, sem empurrar nada.
                ZStack {
                    if e.mode == .ver { Viewer(e: e).transition(.opacity.combined(with: .scale(scale: 0.97))) } else {
                        VStack(spacing: 0) {
                            Tools(e: e)
                            HStack(spacing: 0) {
                                VStack(spacing: 0) {
                                    ZStack {
                                        if e.mode == .montar { desk.transition(.opacity) }
                                        // A lâmina cresce do tamanho que tinha até o da edição, e volta.
                                        else { FreeEdit(e: e).transition(.scale(scale: 0.8, anchor: UnitPoint(x: 0.5, y: 0.42)).combined(with: .opacity)) }
                                    }.frame(maxWidth: .infinity, maxHeight: .infinity).clipped()
                                    if e.showBrowser, !e.libraryOpen {
                                        VStack(spacing: 0) { grip; Browser(e: e).frame(height: galleryH).track(\.browser).spot(tr("fotos")) }.transition(.move(edge: .bottom).combined(with: .opacity))
                                    }
                                }.clipped()
                                if e.showInspector {
                                    HStack(spacing: 0) { side; Inspector(e: e, width: sideW).frame(width: sideW) }.transition(.move(edge: .trailing).combined(with: .opacity))
                                }
                            }.clipped()
                        }.transition(.opacity)
                    }
                }
                foot
            }
            if drag.on { DragGhost(e: e, drag: drag) }
            if let q = e.quickLook, let p = e.photoMap[q] { QuickLook(p: p) { withAnimation(Motion.close) { e.quickLook = nil } }.transition(.opacity.combined(with: .scale(scale: 0.98))) }
        }.background(Mira.bg).onGeometryChange(for: CGSize.self) { $0.size } action: { room = $0 }
    }

    private var foot: some View {
        let n = e.spreads.count, f = e.phrases.filter { e.useCount[$0.id] != nil }.count, s = e.spec
        return FootBar {
            Text(tr("\(s.name) · \(dec(s.widthCM, 2)) × \(dec(s.heightCM, 2)) cm · \(Int(s.dpi)) ppp")); Spacer(minLength: 0)
            Text(tr("\(num(e.usedShots)) de ") + count(e.shots.count, tr("foto"), tr("fotos")) + (f > 0 ? " · " + count(f, tr("frase"), tr("frases")) : "") + " · " + count(n, tr("lâmina"), tr("lâminas")) + tr(" · \(num(n * 2)) páginas"))
        }
    }

    /// A mesa de montagem: biblioteca, lâminas e timeline.
    private var desk: some View {
        VStack(spacing: 0) {
            if e.libraryOpen { LibraryDrawer(e: e).transition(.move(edge: .top).combined(with: .opacity)).zIndex(1) }
            SpreadCanvas(e: e).track(\.canvas).spot("mesa")
            if e.showTimeline {
                VStack(spacing: 0) { Rectangle().fill(Mira.line).frame(height: 1); Timeline(e: e).frame(height: 88).track(\.timeline) }.transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    /// Puxe para deixar o painel mais largo ou mais estreito.
    private var side: some View {
        Rectangle().fill(Mira.line).frame(width: 1).overlay { Rectangle().fill(.clear).frame(width: 11).contentShape(Rectangle()).pointerStyle(.columnResize)
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global).onChanged { d in let s = startW ?? sideW; startW = s; panelW = min(max(s - d.translation.width, 240), max(240, min(520, room.width - 840))) }.onEnded { _ in startW = nil }) }.zIndex(3)
    }

    private var grip: some View {
        Rectangle().fill(Mira.line).frame(height: 1).overlay { Rectangle().fill(.clear).frame(height: 9).contentShape(Rectangle()).pointerStyle(.rowResize)
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global).onChanged { d in let s = startH ?? galleryH; startH = s; browserH = min(max(s - d.translation.height, 120), max(120, min(460, room.height - 460))) }.onEnded { _ in startH = nil }) }.zIndex(2)
    }
}

struct TopBar: View {
    @Bindable var e: Editor
    var body: some View {
        ZStack {
            WindowHeader(lead: 86) {
                IconButton(icon: .back, name: tr("Projetos"), key: "⌘W", framed: false) { AppModel.shared.close() }
                // O aviso de salvo fica sempre logo depois do nome.
                HStack(spacing: 14) { Text(e.project.name).font(.ui(16, .semibold)).foregroundStyle(Mira.t1).lineLimit(1).truncationMode(.tail).tip(e.project.name); SaveMark(e: e) }.frame(maxWidth: 366, alignment: .leading)
                Spacer(minLength: 0)
                if let t = e.task { TaskBox(t: t) { e.cancel() }.transition(.opacity) } else { UpdateBadge() }
                Button(tr("Exportar")) { AppModel.shared.show(.exportar) }.buttonStyle(MainButton(width: 96)).disabled(e.spreads.isEmpty || e.task != nil).tip(tr("Exportar o álbum"), "⇧⌘E").measured("Exportar").spot("exportar")
            }
            // No meio exato da janela. A edição livre abre com dois cliques na foto; não é uma aba.
            Seg(items: [(Mode.montar, tr("Montar")), (.ver, tr("Ver"))], value: Binding(get: { e.mode == .ver ? .ver : .montar }, set: { e.enter($0) })).measured("modos").spot("modos")
        }
    }
}

/// Sempre à vista: diz que o projeto está gravado e a que horas. Clicar abre as versões anteriores.
struct SaveMark: View {
    var e: Editor
    @State private var over = false
    var body: some View {
        let text = e.unsaved ? tr("Só neste Mac") : e.saving ? tr("Salvando…") : e.savedAt.map { tr("Salvo às ") + $0.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(Language.locale)) } ?? tr("Salvo")
        Button { AppModel.shared.show(.versoes) } label: {
            HStack(spacing: 6) {
                ZStack { Ico(e.unsaved ? .warning : e.saving ? .sync : .check, 13).id("\(e.unsaved)\(e.saving)").transition(.opacity) }.frame(width: 13)
                Text(text).font(.ui(11)).lineLimit(1).contentTransition(.opacity)
            }.foregroundStyle(e.unsaved || over ? Mira.t1 : Mira.dim).frame(width: 104, height: Size.control, alignment: .leading).contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { over = $0 }.animation(Motion.open, value: text).animation(Motion.hover, value: over)
            .tip(e.unsaved ? tr("O disco do projeto não responde. As mudanças estão guardadas neste Mac.") : tr("O projeto salva sozinho. Clique para ver as versões anteriores.")).measured("salvo")
    }
}

/// Mostrador de tarefa longa. Tem sempre o mesmo tamanho.
struct TaskBox: View {
    var t: TaskState, stop: () -> Void
    var body: some View {
        HStack(spacing: 8) {
            Text(t.title).font(.ui(12)).foregroundStyle(Mira.t1).lineLimit(1).frame(width: 84, alignment: .leading)
            ZStack(alignment: .leading) { RoundedRectangle(cornerRadius: 1.5).fill(Mira.line2); RoundedRectangle(cornerRadius: 1.5).fill(Mira.t1).frame(width: 64 * (t.total > 0 ? min(1, CGFloat(t.done) / CGFloat(t.total)) : 0)) }.frame(width: 64, height: 3).animation(Motion.progress, value: t.done)
            Text("\(t.done)/\(t.total)").font(.mono(11)).foregroundStyle(Mira.mute).lineLimit(1).minimumScaleFactor(0.7).frame(width: 66, alignment: .trailing)
            IconButton(icon: .cross, name: tr("Cancelar"), framed: false, action: stop)
        }.padding(.leading, 12).frame(height: Size.control).background(RoundedRectangle(cornerRadius: 6).fill(Mira.lcd)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Mira.line2)).measured("tarefa")
    }
}

struct Tools: View {
    @Bindable var e: Editor
    private var status: String {
        // Os totais ficam no rodapé.
        e.active < e.spreads.count ? tr("Lâmina \(e.active + 1) de \(e.spreads.count)") : e.spreads.isEmpty ? tr("Nenhuma lâmina ainda") : tr("Depois da última lâmina")
    }
    @State private var drag = DragState.shared
    private static let left: CGFloat = 514, right: CGFloat = 106
    var body: some View {
        let has = e.current?.items.isEmpty == false
        GeometryReader { g in
            // O mostrador fica no meio da janela quando cabe. O tamanho dele só depende da janela, nunca do texto.
            let room = g.size.width - 28, centered = room - 2 * Self.left - 16 >= 300, box = min(460, centered ? room - 2 * Self.left - 16 : room - Self.left - Self.right - 16)
            ZStack {
                HStack(spacing: 8) {
                    IconButton(icon: .undo, name: tr("Desfazer"), key: "⌘Z") { e.undo() }.disabled(!e.canUndo)
                    IconButton(icon: .redo, name: tr("Refazer"), key: "⇧⌘Z") { e.redo() }.disabled(!e.canRedo)
                    Rectangle().fill(Mira.line2).frame(width: 1, height: 18)
                    if e.mode == .montar {
                        HStack(spacing: 0) {
                            IconButton(icon: .back, name: tr("Layout anterior"), key: "↑", framed: false) { e.step(-1) }
                            Button { e.libraryOpen ? e.closeLibrary() : e.openLibrary() } label: { HStack(spacing: 7) { Ico(.spread, 15); Text(tr("Layouts")) }.font(.ui(12, .medium)).foregroundStyle(has ? Mira.t1 : Mira.dim).opacity(has ? 1 : 0.55).frame(width: 82, height: Size.control).contentShape(Rectangle()) }.buttonStyle(PressButton()).tip(tr("Biblioteca de layouts"), Shortcuts.shared.show(.layouts))
                            IconButton(icon: .right, name: tr("Próximo layout"), key: "↓", framed: false) { e.step(1) }
                        }.background(RoundedRectangle(cornerRadius: 6).fill(e.libraryOpen ? Mira.raised2 : .clear)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(e.libraryOpen ? Mira.t1 : Mira.line2)).disabled(!has).measured("Layouts").spot("layouts")
                        Button { AppModel.shared.show(.montagem) } label: { HStack(spacing: 7) { Ico(.spark, 14); Text(tr("Montagem automática")) } }.buttonStyle(PlainButton(width: 172)).disabled(e.shots.isEmpty).tip(tr("Distribui as fotos em lâminas, separando os momentos"), "⌘R").measured("Montagem automática").spot("montagem")
                        ClearButton(e: e).measured("Limpar")
                    } else {
                        Button(tr("Concluir")) { e.enter(.montar) }.buttonStyle(MainButton(width: 96)).tip(tr("Voltar para a montagem"), "Return")
                        IconButton(icon: .text, name: tr("Adicionar texto")) { e.addText() }.disabled(e.current == nil)
                        IconButton(icon: .front, name: tr("Trazer para a frente")) { e.arrange(front: true) }.disabled(e.selection.count != 1)
                        IconButton(icon: .behind, name: tr("Enviar para trás")) { e.arrange(front: false) }.disabled(e.selection.count != 1)
                        Button(tr("Salvar layout")) { e.saveLayout() }.buttonStyle(PlainButton(width: 110)).disabled(!has)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
                display.frame(width: box).measured("mostrador").offset(x: centered ? 0 : room / 2 - Self.right - 8 - box / 2)
                HStack(spacing: 8) {
                    IconButton(icon: .gallery, name: tr("Fotos"), key: Shortcuts.shared.show(.fotos), on: e.showBrowser) { e.toggleBrowser() }
                    IconButton(icon: .timeline, name: tr("Timeline"), key: Shortcuts.shared.show(.timeline), on: e.showTimeline) { e.toggleTimeline() }.disabled(e.mode != .montar)
                    IconButton(icon: .panel, name: tr("Painel"), key: Shortcuts.shared.show(.painel), on: e.showInspector) { e.toggleInspector() }
                }.frame(maxWidth: .infinity, alignment: .trailing)
            }.padding(.horizontal, 14).frame(width: g.size.width, height: g.size.height)
        }.frame(height: 42).background(Mira.panel).overlay(alignment: .bottom) { Rectangle().fill(Mira.line).frame(height: 1) }
    }
    /// Diz o que vai acontecer antes de soltar, o último aviso ou, em repouso, onde a pessoa está.
    private var display: some View {
        let text = drag.text ?? e.message ?? (e.unsaved ? tr("Guardado só neste Mac. Aguardando o disco do projeto.") : nil)
        return Text(text ?? status).font(text == nil ? .mono(11) : .ui(12, .medium)).foregroundStyle(text == nil ? Mira.t2 : Mira.t1).lineLimit(1).minimumScaleFactor(0.8).tip(text ?? "")
            .padding(.horizontal, 12).frame(maxWidth: .infinity).frame(height: Size.control).background(RoundedRectangle(cornerRadius: 6).fill(Mira.lcd)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Mira.line2))
    }
}

/// Limpar a lâmina é um clique. Limpar tudo fica na setinha, e ainda pede confirmação.
struct ClearButton: View {
    var e: Editor
    @State private var pops = Pops.shared
    @State private var over = false
    var body: some View {
        let c = e.current, has = c.map { !$0.items.isEmpty || !$0.texts.isEmpty || $0.backgroundPhoto != nil } ?? false, open = pops.pop?.owner == "Limpar"
        HStack(spacing: 0) {
            Button { e.clearSpread() } label: { Text(tr("Limpar")).font(.ui(12, .medium)).foregroundStyle(has ? Mira.t1 : Mira.dim).opacity(has ? 1 : 0.55).frame(width: 66, height: Size.control).contentShape(Rectangle()) }.buttonStyle(.plain).disabled(!has).tip(tr("Tira as fotos desta lâmina. Dá para desfazer."), "⌘Z").accessibilityLabel(tr("Limpar a lâmina"))
            Rectangle().fill(Mira.line2).frame(width: 1, height: Size.control)
            PopButton(name: tr("Mais opções de limpar")) { r in
                Pops.shared.menu([PopItem(tr("Limpar esta lâmina"), icon: .eraser, disabled: !has) { e.clearSpread() }, PopItem(tr("Limpar o álbum inteiro…"), icon: .trash, line: true, disabled: e.spreads.isEmpty) { AppModel.shared.show(.limpar) }], under: CGRect(x: r.maxX - 91, y: r.minY, width: 91, height: r.height), owner: "Limpar")
            } label: { Ico(.down, 12).foregroundStyle(Mira.mute).rotationEffect(.degrees(open ? 180 : 0)).frame(width: 24, height: Size.control) }
        }.background(RoundedRectangle(cornerRadius: 6).fill(open ? Mira.raised2 : .clear)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(open ? Mira.t1 : Mira.line2).allowsHitTesting(false))
    }
}

// MARK: Lâminas

/// Uma foto dentro do quadro dela. Tamanho, posição e corte se movem juntos.
struct FramedPhoto: View {
    let photo: Photo?
    let item: Item
    let scale: CGFloat
    var tier = ImageLoader.Tier.preview
    let spec: AlbumSpec
    var body: some View {
        let s = CGSize(width: item.rect.width * scale, height: item.rect.height * scale), rad = spec.units(pt: item.radiusPt ?? 0) * scale
        ZStack {
            if let q = photo?.phrase { PhraseView(phrase: q, pt: spec.units(pt: 1) * scale) } else if let p = photo {
                let f = PhotoFit(frame: s, aspect: p.aspect, crop: item.crop, subject: p.subject)
                PhotoImage(path: p.path, tier: tier, tone: item.tone).frame(width: f.size.width, height: f.size.height).rotationEffect(.degrees(item.crop.angle)).offset(f.offset)
            } else { Mira.pbg }
        }.frame(width: s.width, height: s.height).clipShape(RoundedRectangle(cornerRadius: min(rad, s.width / 2, s.height / 2))).opacity(item.opacity)
            .overlay { if item.borderPt > 0 { RoundedRectangle(cornerRadius: min(rad, s.width / 2, s.height / 2)).strokeBorder(Color(hex: item.borderHex), lineWidth: max(0.5, spec.units(pt: item.borderPt) * scale)) } }
    }
}

struct TextView: View {
    var t: TextItem, spec: AlbumSpec, scale: CGFloat
    var body: some View {
        Text(AttributedString(Exporter.attributed(t, size: spec.units(pt: t.sizePt) * scale))).multilineTextAlignment(t.align == .left ? .leading : t.align == .right ? .trailing : .center)
            .frame(width: t.rect.width * scale, height: t.rect.height * scale, alignment: t.align == .left ? .topLeading : t.align == .right ? .topTrailing : .top).clipped()
    }
}

/// O papel com o fundo, as fotos e os textos, sem nenhum controle. Serve para todas as telas.
struct Paper<Over: View>: View {
    var e: Editor, s: Spread, height: CGFloat, tier: ImageLoader.Tier = .preview
    var dimmed: (Item) -> Bool = { _ in false }
    @ViewBuilder var over: (Item) -> Over
    var body: some View {
        let W = e.spec.W * height
        ZStack(alignment: .topLeading) {
            Color(hex: s.backgroundHex ?? e.spec.backgroundHex)
            if let b = s.backgroundPhoto, let p = e.photoMap[b] {
                let f = PhotoFit(frame: CGSize(width: W, height: height), aspect: p.aspect, crop: Crop())
                PhotoImage(path: p.path, tier: tier).frame(width: f.size.width, height: f.size.height).offset(f.offset).frame(width: W, height: height).clipped().opacity(s.backgroundOpacity)
            }
            ForEach(s.items) { it in
                FramedPhoto(photo: e.photoMap[it.photoID], item: it, scale: height, tier: tier, spec: e.spec)
                    .opacity(dimmed(it) ? 0.25 : 1).overlay { over(it) }
                    .position(x: it.rect.midX * height, y: it.rect.midY * height).transition(.scale(scale: 0.94).combined(with: .opacity))
            }
            ForEach(s.texts) { t in TextView(t: t, spec: e.spec, scale: height).position(x: t.rect.midX * height, y: t.rect.midY * height).allowsHitTesting(false) }
            Rectangle().fill(.black.opacity(0.10)).frame(width: 1, height: height).position(x: W / 2, y: height / 2).allowsHitTesting(false)
        }.frame(width: W, height: height).clipped()
    }
}
extension Paper where Over == EmptyView { init(e: Editor, s: Spread, height: CGFloat, tier: ImageLoader.Tier = .preview) { self.init(e: e, s: s, height: height, tier: tier, dimmed: { _ in false }, over: { _ in EmptyView() }) } }

struct SpreadCanvas: View {
    var e: Editor
    var body: some View {
        GeometryReader { g in
            let m = Geo.CanvasMetrics(size: g.size, W: e.spec.W, scroll: e.scroll)
            ZStack(alignment: .topLeading) {
                (e.libraryOpen ? Mira.lcd : Mira.bg).contentShape(Rectangle()).onTapGesture { if e.libraryOpen { e.closeLibrary() } else { withAnimation(Motion.hover) { e.selection = []; e.panning = nil } } }
                ForEach(Array(e.spreads.enumerated()), id: \.element.id) { i, s in
                    if abs(CGFloat(i) - e.scroll) < 2.6 {
                        SpreadCard(e: e, i: i, h: m.sh).position(x: m.x(i) + m.sw / 2, y: m.top + m.sh / 2 + 13)
                            .opacity(e.libraryOpen && i != e.active ? 0.25 : 1).transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }
                }
                EmptyCard(e: e).frame(width: m.sw, height: m.sh).position(x: m.x(e.spreads.count) + m.sw / 2, y: m.top + m.sh / 2).opacity(e.libraryOpen ? 0 : 1)
                InsertMark(e: e, m: m)
            }.frame(width: g.size.width, height: g.size.height).clipped()
        }
    }
}

/// Traço vermelho entre as lâminas, onde a nova vai nascer.
struct InsertMark: View {
    var e: Editor, m: Geo.CanvasMetrics
    @State private var drag = DragState.shared
    var body: some View {
        if case .newSpread(let i)? = drag.target, i < e.spreads.count || e.active != e.spreads.count {
            RoundedRectangle(cornerRadius: 1.5).fill(Mira.red).frame(width: 3, height: m.sh * 0.7).position(x: m.x(i) - Geo.CanvasMetrics.gap / 2, y: m.top + m.sh / 2).transition(.opacity).allowsHitTesting(false)
        }
    }
}

struct EmptyCard: View {
    var e: Editor
    @State private var drag = DragState.shared
    var body: some View {
        let hot = drag.target == .newSpread(e.spreads.count)
        ZStack {
            RoundedRectangle(cornerRadius: 4).strokeBorder(hot ? Mira.red : Mira.line2, style: StrokeStyle(lineWidth: hot ? 2 : 1, dash: [6, 5]))
            if e.shots.isEmpty {
                VStack(spacing: 14) {
                    Text(tr("Arraste as fotos ou uma pasta para cá")).font(.ui(12)).foregroundStyle(Mira.mute)
                    Button(tr("Escolher fotos")) { e.pickFiles() }.buttonStyle(PlainButton())
                }
            } else {
                VStack(spacing: 14) {
                    Text(tr("Solte aqui as fotos da próxima lâmina")).font(.ui(12)).foregroundStyle(hot ? Mira.t1 : Mira.mute)
                    if e.spreads.isEmpty { Button(tr("Montagem automática")) { AppModel.shared.show(.montagem) }.buttonStyle(PlainButton()) }
                }
            }
        }.contentShape(Rectangle()).onTapGesture { e.go(e.spreads.count) }
    }
}

struct SpreadCard: View {
    var e: Editor, i: Int, h: CGFloat
    @State private var drag = DragState.shared
    @State private var over = false
    var body: some View {
        if e.spreads.indices.contains(i) { card }
    }
    private var card: some View {
        let s = e.shown(i), on = i == e.active, W = e.spec.W * h
        let addHere = drag.target == .spread(i), bgHere = drag.target == .background(i)
        return VStack(spacing: 0) {
            Paper(e: e, s: s, height: h, dimmed: { it in
                if addHere || bgHere { return true }
                if case .slot(let id)? = drag.target { return id == it.id }
                return false
            }) { it in ItemOverlay(e: e, i: i, it: it, h: h) }
                .overlay(alignment: .bottom) { if drag.on, drag.photos.count == 1, drag.source == .browser, on, e.photoMap[drag.photos[0]]?.phrase == nil { spot(bgHere) } }
                .contentShape(Rectangle())
                .onTapGesture { p in
                    if NSApp.currentEvent?.clickCount == 2 { e.go(i); e.enter(.editar); return }
                    if !on { e.go(i) } else { withAnimation(Motion.hover) { e.selection = []; e.panning = nil } }
                    if e.libraryOpen { e.closeLibrary() }
                }
                .overlay { RightClick { p in let u = CGPoint(x: p.x / h, y: p.y / h); return s.items.last { $0.rect.contains(u) }.map(photoMenu) ?? menu }.accessibilityHidden(true) }
            HStack(spacing: 4) {
                Text("\(i * 2 + 1)–\(i * 2 + 2)").font(.mono(11)).foregroundStyle(on ? Mira.t2 : Mira.dim).accessibilityLabel(tr("Páginas \(i * 2 + 1) e \(i * 2 + 2)"))
                Spacer()
                if over, !e.libraryOpen {
                    IconButton(icon: .copy, name: tr("Duplicar"), key: "⌘D", framed: false) { e.duplicate(i) }
                    IconButton(icon: .trash, name: tr("Apagar a lâmina"), key: "⌘⌫", framed: false) { e.removeSpread(i) }
                }
            }.frame(width: W, height: 26)
        }.onHover { v in withAnimation(Motion.hover) { over = v } }
    }
    private func spot(_ hot: Bool) -> some View {
        RoundedRectangle(cornerRadius: 4).fill(hot ? Mira.red : Color(hex: 0x141413).opacity(0.75)).frame(width: 40, height: 22)
            .overlay { Ico(.photos, 14).foregroundStyle(.white) }.padding(.bottom, 8).transition(.opacity).allowsHitTesting(false)
    }
    private var menu: [PopItem] {
        guard e.spreads.indices.contains(i) else { return [] }
        var l = [PopItem(tr("Ver layouts"), icon: .spread, key: Shortcuts.shared.show(.layouts)) { e.go(i); e.openLibrary() }, PopItem(tr("Duplicar"), icon: .copy, key: "⌘D") { e.duplicate(i) }, PopItem(tr("Lâmina em branco depois desta"), icon: .addRect) { e.blankSpread(at: i + 1) }]
        if i + 1 < e.spreads.count { l.append(PopItem(tr("Juntar com a próxima"), icon: .merge) { e.join(i) }) }
        if e.spreads[i].backgroundPhoto != nil { l.append(PopItem(tr("Tirar a foto de fundo"), icon: .photo) { e.setBackground(nil, i) }) }
        return l + [PopItem(tr("Apagar a lâmina"), icon: .trash, key: "⌘⌫", line: true) { e.removeSpread(i) }]
    }
    private func photoMenu(_ it: Item) -> [PopItem] {
        let out = PopItem(tr("Tirar da lâmina"), icon: .minusCircle, key: "Del", line: true) { e.remove(e.selection.contains(it.id) ? e.selection : [it.id]) }
        guard let p = e.photoMap[it.photoID], p.phrase == nil else { return [PopItem(tr("Editar a frase"), icon: .quote) { if i != e.active { e.go(i) }; e.selection = [it.id]; e.editPhrase(it.photoID) }, out] }
        return [PopItem(tr("Enquadrar"), icon: .crop) { if i != e.active { e.go(i) }; e.selection = [it.id]; e.panning = it.id; e.say(tr("Arraste para enquadrar, role para aproximar. Esc termina.")) },
                PopItem(tr("Editar tamanho e posição"), icon: .resize, key: tr("2 cliques")) { if i != e.active { e.go(i) }; e.enter(.editar); e.selection = [it.id] },
                PopItem(tr("Enquadramento automático"), icon: .focus, disabled: it.crop == Crop()) { e.updateItem(it.id, animation: Motion.open) { $0.crop = Crop() } },
                PopItem(tr("Ver a foto grande"), icon: .expand) { withAnimation(Motion.open) { e.quickLook = it.photoID } },
                PopItem(tr("Usar como fundo da lâmina"), icon: .photo, line: true) { let id = e.spreads.indices.contains(i) ? e.spreads[i].id : nil; e.remove([it.id]); if let k = e.spreads.firstIndex(where: { $0.id == id }) { e.setBackground(it.photoID, k) } },
                PopItem(tr("Mostrar no Finder"), icon: .folder) { NSWorkspace.shared.activateFileViewerSelecting([p.url]) }, out]
    }
}

/// Seleção, arrasto e enquadramento em cima de cada foto da lâmina.
struct ItemOverlay: View {
    var e: Editor, i: Int, it: Item, h: CGFloat
    @State private var drag = DragState.shared
    @State private var start: Crop?
    var body: some View {
        let sel = e.selection.contains(it.id), pan = e.panning == it.id, isPhrase = e.photoMap[it.photoID]?.phrase != nil
        ZStack {
            Rectangle().fill(.clear).contentShape(Rectangle())
            if !isPhrase, Prefs.shared.thirds == 1 || pan && Prefs.shared.thirds == 0 { Thirds() }
            if sel || pan { Rectangle().strokeBorder(Mira.red, lineWidth: pan ? 3 : 2) }
            if e.enlargement(it) > Prefs.shared.limit, h > 160 {
                Ico(.warning, 13).foregroundStyle(.white).padding(4).background(RoundedRectangle(cornerRadius: 4).fill(.black.opacity(0.6)))
                    .tip(tr("Ampliada a \(Int(e.enlargement(it)))%. Pode perder nitidez no papel.")).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(5)
            }
        }
        .pointerStyle(pan ? .grabIdle : nil)
        .onTapGesture {
            if e.libraryOpen { e.closeLibrary(); return }
            if i != e.active { e.go(i) }
            if NSApp.currentEvent?.clickCount == 2, isPhrase { e.selection = [it.id]; e.editPhrase(it.photoID); return }
            // Dois cliques abrem a edição já com esta foto escolhida.
            if NSApp.currentEvent?.clickCount == 2 { e.enter(.editar); e.selection = [it.id]; return }
            withAnimation(Motion.hover) {
                e.panning = e.panning == it.id ? it.id : nil; e.textSelection = nil; e.picked = []
                if Mods.now.contains(.command) || Mods.now.contains(.shift) { if e.selection.remove(it.id) == nil { e.selection.insert(it.id) } } else { e.selection = [it.id] }
            }
        }
        .gesture(DragGesture(minimumDistance: 4, coordinateSpace: .named("root")).onChanged { d in
            if pan, let p = e.photoMap[it.photoID] {
                let c = start ?? it.crop; start = c
                let f = PhotoFit(frame: CGSize(width: it.rect.width * h, height: it.rect.height * h), aspect: p.aspect, crop: c, subject: p.subject)
                e.updateItem(it.id, key: "pan") { $0.crop = f.dragged(by: d.translation, crop: c) }; return
            }
            guard !e.libraryOpen else { return }
            if !drag.on, start == nil {
                let ids = sel ? e.spreads.flatMap(\.items).filter { e.selection.contains($0.id) } : [it]
                drag.start(photos: ids.map(\.photoID), items: ids.map(\.id), source: .album)
            }
            if drag.on { drag.moved(d.location, e) }
        }.onEnded { _ in if start != nil { start = nil; e.endGesture() } else if drag.on { drag.drop(e) } })
        .accessibilityElement().accessibilityLabel(e.photoMap[it.photoID]?.name ?? tr("Foto")).accessibilityAddTraits(sel ? [.isButton, .isSelected] : .isButton)
    }
}

struct Thirds: View {
    var body: some View {
        Canvas { c, s in
            var p = Path()
            for k in 1...2 { let x = s.width * CGFloat(k) / 3, y = s.height * CGFloat(k) / 3; p.move(to: .init(x: x, y: 0)); p.addLine(to: .init(x: x, y: s.height)); p.move(to: .init(x: 0, y: y)); p.addLine(to: .init(x: s.width, y: y)) }
            c.stroke(p, with: .color(.white.opacity(0.6)), lineWidth: 0.8)
        }.allowsHitTesting(false)
    }
}

/// As fotos que seguem o mouse durante o arrasto.
struct DragGhost: View {
    var e: Editor, drag: DragState
    var body: some View {
        ZStack {
            ForEach(Array(drag.photos.prefix(3).enumerated().reversed()), id: \.element) { k, id in
                if let p = e.photoMap[id] {
                    let h: CGFloat = p.aspect > 1 ? 66 : 92
                    Thumb(p: p).frame(width: h * p.aspect, height: h).overlay(Rectangle().strokeBorder(.white, lineWidth: 1.5)).rotationEffect(.degrees(Double(k) * 4)).offset(x: CGFloat(k) * 7, y: CGFloat(k) * 4)
                }
            }
            if drag.photos.count > 1 { Text("\(drag.photos.count)").font(.mono(11, .medium)).foregroundStyle(.white).padding(.horizontal, 6).frame(height: 18).background(RoundedRectangle(cornerRadius: 4).fill(Mira.red)).offset(x: 46, y: -40) }
        }.opacity(0.82).position(x: drag.at.x + 18, y: drag.at.y + 14).allowsHitTesting(false)
    }
}

struct QuickLook: View {
    var p: Photo, close: () -> Void
    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.92)
            PhotoImage(path: p.path, tier: .large).aspectRatio(p.aspect, contentMode: .fit).padding(.horizontal, 40).padding(.top, 60).padding(.bottom, 56).frame(maxWidth: .infinity, maxHeight: .infinity)
            Text("\(p.name)   \(p.width) × \(p.height)").font(.mono(11)).foregroundStyle(Color(hex: 0xA9A59C)).padding(.bottom, 22)
        }.onTapGesture(perform: close)
    }
}

