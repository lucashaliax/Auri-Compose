import SwiftUI
import ComposeCore

// MARK: Biblioteca de layouts

struct LibraryDrawer: View {
    @Bindable var e: Editor
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                SectionLabel(tr("Mantém a ordem")); Text("\(e.libraryKeep.count)").font(.mono(11)).foregroundStyle(Mira.mute); Spacer()
                Seg(items: LayoutFilter.allCases.map { ($0, $0.short) }, value: Binding(get: { e.spec.filter }, set: { v in e.edit { $0.spec.filter = v } }))
                IconButton(icon: .cross, name: tr("Fechar"), key: "Esc", framed: false) { e.closeLibrary() }
            }.padding(.horizontal, 14).frame(height: 36)
            LayoutRow(e: e, list: e.libraryKeep, h: 100)
            if Prefs.shared.showReorder {
            HStack(spacing: 14) { SectionLabel(tr("Muda a ordem das fotos")); Text("\(e.libraryReorder.count)").font(.mono(11)).foregroundStyle(Mira.mute); Spacer() }.padding(.horizontal, 14).frame(height: 30)
            if e.libraryReorder.isEmpty { Text(tr("Aparecem aqui quando a lâmina mistura fotos verticais e horizontais.")).font(.ui(12)).foregroundStyle(Mira.dim).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14).frame(height: 100) }
            else { LayoutRow(e: e, list: e.libraryReorder, h: 100) }
            }
        }.padding(.bottom, 10).background(Mira.panel).overlay(alignment: .bottom) { Rectangle().fill(Mira.line).frame(height: 1) }
    }
}

struct LayoutRow: View {
    var e: Editor, list: [PageLayout], h: CGFloat
    var body: some View {
        let sig = e.current.map { LayoutEngine.signature($0.items.map(\.rect)) }
        ScrollViewReader { r in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 10) { ForEach(list) { l in LayoutThumb(e: e, l: l, h: h, on: l.order == nil && LayoutEngine.signature(l.rects) == sig).id(l.id) } }.padding(.horizontal, 14)
            }.scrollIndicators(.never).frame(height: h)
                .onAppear { if let c = list.first(where: { LayoutEngine.signature($0.rects) == sig }) { r.scrollTo(c.id, anchor: .center) } }
        }
    }
}

struct LayoutThumb: View {
    var e: Editor, l: PageLayout, h: CGFloat, on: Bool
    @State private var over = false
    @State private var shelf = Shelf.shared
    var body: some View {
        let items = e.current?.items ?? [], ph = l.rects.count == items.count ? (l.order.map { $0.compactMap { items.indices.contains($0) ? items[$0] : nil } } ?? items) : []
        let key = Shelf.key(l.rects, Shelf.seq(ph.compactMap { e.photoMap[$0.photoID] }), e.spec.W), fav = shelf.isFav(key)
        Button { e.choose(l) } label: {
            Canvas { c, s in
                c.fill(Path(CGRect(origin: .zero, size: s)), with: .color(Color(hex: 0xF3F1EC)))
                for r in l.rects { c.fill(Path(CGRect(x: r.minX * h, y: r.minY * h, width: r.width * h, height: r.height * h).insetBy(dx: 0.6, dy: 0.6)), with: .color(Color(hex: 0xA9A59C))) }
                c.fill(Path(CGRect(x: s.width / 2 - 0.5, y: 0, width: 1, height: h)), with: .color(.black.opacity(0.25)))
            }.frame(width: e.spec.W * h, height: h)
                .overlay(alignment: .topTrailing) {
                    HStack(spacing: 3) {
                        if l.isOwn { Ico(.person, 13) }
                        if fav || over { Button { shelf.toggleFav(key, l.rects) } label: { Ico(fav ? .heartFull : .heart, 13) }.buttonStyle(.plain).accessibilityLabel(fav ? tr("Tirar dos favoritos") : tr("Favoritar")) }
                    }.font(.system(size: 10, weight: .semibold)).foregroundStyle(Color(hex: 0x121211)).padding(5)
                }
                .overlay(Rectangle().strokeBorder(on ? Mira.red : over ? Mira.t1 : .clear, lineWidth: 2)).contentShape(Rectangle())
        }.buttonStyle(.plain)
            .onHover { v in
                withAnimation(Motion.hover) { over = v }
                // Passar o mouse já mostra o resultado na lâmina; sair volta ao que era.
                if v { withAnimation(Motion.move) { e.preview = l } } else if e.preview?.id == l.id { withAnimation(Motion.move) { e.preview = nil } }
            }
            .rightMenu {
                [PopItem(fav ? tr("Tirar dos favoritos") : tr("Favoritar"), icon: fav ? .heartOff : .heart) { shelf.toggleFav(key, l.rects) },
                 l.isOwn ? PopItem(tr("Apagar este layout"), icon: .trash, line: true) { if let id = UUID(uuidString: String(l.id.dropFirst(8))) { shelf.removeOwn(id) } } : PopItem(tr("Não mostrar mais"), icon: .eyeOff, line: true) { shelf.toggleReject(key) }]
            }.accessibilityLabel(tr("Layout"))
    }
}

// MARK: Timeline

struct Timeline: View {
    var e: Editor
    @State private var drag = DragState.shared
    @State private var hoverX: CGFloat?
    var body: some View {
        GeometryReader { g in
            let m = Geo.TimelineMetrics(e), off = m.offset(e, g.size.width)
            let ghost = hoverX.flatMap { drag.on ? nil : m.between($0 - off) }
            ZStack(alignment: .topLeading) {
                Mira.rail
                ForEach(Array(e.spreads.enumerated()), id: \.element.id) { i, s in
                    let r = m.groups[i]
                    if r.maxX + off > -200, r.minX + off < g.size.width + 200 {
                        Rectangle().fill(i == e.active ? Mira.raised2 : .clear).frame(width: r.width, height: g.size.height).contentShape(Rectangle())
                            .overlay { if s.items.isEmpty { RoundedRectangle(cornerRadius: 3).strokeBorder(Mira.line2, style: .init(lineWidth: 1, dash: [3, 3])).frame(width: 34, height: 40) } }
                            .onTapGesture { p in if let c = m.between(p.x + r.minX) { e.cut(c.0, before: c.1) } else { e.go(i) } }.offset(x: r.minX + off)
                        CutBar(first: i == 0, last: false) { if i > 0 { e.join(i - 1) } }.offset(x: r.minX + off - Geo.TimelineMetrics.bar)
                    }
                }
                if let l = m.groups.last { CutBar(first: true, last: true) {}.offset(x: l.maxX + off) }
                ForEach(m.cells.filter { $0.rect.maxX + off > -100 && $0.rect.minX + off < g.size.width + 100 }, id: \.id) { c in
                    TimelineCell(e: e, c: c).frame(width: c.rect.width, height: c.rect.height).offset(x: c.rect.minX + off, y: c.rect.minY).transition(.opacity)
                }
                if let c = ghost { RoundedRectangle(cornerRadius: 1.5).fill(Mira.t1.opacity(0.55)).frame(width: 3, height: g.size.height - 16).offset(x: c.2 + off - 1.5, y: 8).allowsHitTesting(false) }
                if case .timeline(_, _, let x)? = drag.target { RoundedRectangle(cornerRadius: 1.5).fill(Mira.red).frame(width: 3, height: g.size.height - 16).offset(x: x + off - 1.5, y: 8).allowsHitTesting(false) }
                if e.spreads.isEmpty { Text(tr("Timeline: a história do dia, em ordem. Clique entre duas fotos para cortar.")).font(.ui(12)).foregroundStyle(Mira.dim).frame(maxWidth: .infinity, maxHeight: .infinity) }
            }
            .frame(width: g.size.width, height: g.size.height).clipped().contentShape(Rectangle())
            .onContinuousHover { p in if case .active(let q) = p { hoverX = q.x } else { hoverX = nil } }
            .tip(ghost != nil ? tr("Clique para cortar aqui") : "", spot: ghost.map { CGRect(x: $0.2 + off - 1.5, y: 8, width: 3, height: g.size.height - 16) })
        }
    }
}

struct CutBar: View {
    var first: Bool, last: Bool, tap: () -> Void
    @State private var over = false
    var body: some View {
        Rectangle().fill(over && !first ? Mira.red : Mira.line2).frame(width: Geo.TimelineMetrics.bar).frame(maxHeight: .infinity)
            .overlay { Rectangle().fill(.clear).frame(width: 13).contentShape(Rectangle()).onHover { v in withAnimation(Motion.hover) { over = v } }.onTapGesture(perform: tap).allowsHitTesting(!first) }
            .tip(first ? "" : tr("Clique para juntar as duas lâminas")).accessibilityLabel(first ? "" : tr("Corte##timeline"))
    }
}

struct TimelineCell: View {
    var e: Editor, c: Geo.TimelineMetrics.Cell
    @State private var drag = DragState.shared
    var body: some View {
        let sel = e.selection.contains(c.id)
        Thumb(p: e.photoMap[c.photo]).aspectRatio(e.photoMap[c.photo]?.aspect ?? 1.5, contentMode: .fill).frame(width: c.rect.width, height: c.rect.height).clipped()
            .overlay(Rectangle().strokeBorder(sel ? Mira.red : .clear, lineWidth: 2)).opacity(drag.items.contains(c.id) ? 0.3 : 1).contentShape(Rectangle())
            .onTapGesture {
                if c.spread != e.active { e.go(c.spread) }
                withAnimation(Motion.hover) { if Mods.now.contains(.command) { if e.selection.remove(c.id) == nil { e.selection.insert(c.id) } } else { e.selection = [c.id] } }
            }
            .gesture(DragGesture(minimumDistance: 4, coordinateSpace: .named("root")).onChanged { d in
                if !drag.on {
                    let ids = sel ? e.spreads.flatMap(\.items).filter { e.selection.contains($0.id) } : e.spreads.flatMap(\.items).filter { $0.id == c.id }
                    drag.start(photos: ids.map(\.photoID), items: ids.map(\.id), source: .album)
                }
                drag.moved(d.location, e)
            }.onEnded { _ in if drag.on { drag.drop(e) } })
            .rightMenu {
                (c.index > 0 ? [PopItem(tr("Cortar antes desta foto"), icon: .scissors) { e.cut(c.spread, before: c.index) }] : []) + [PopItem(tr("Tirar da lâmina"), icon: .minusCircle) { e.remove([c.id]) }]
            }.accessibilityElement().accessibilityLabel(e.photoMap[c.photo]?.name ?? tr("Foto")).accessibilityAddTraits(.isButton)
    }
}

// MARK: Galeria

struct Browser: View {
    @Bindable var e: Editor
    @State private var pops = Pops.shared
    @State private var drag = DragState.shared
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                HStack(spacing: 0) { mode(.fotos, .photo, tr("Fotos")); mode(.frases, .quote, tr("Frases e floreios")) }.padding(2).background(RoundedRectangle(cornerRadius: 6).fill(Mira.segTrack)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Mira.line2))
                Rectangle().fill(Mira.line2).frame(width: 1, height: 18)
                ZStack {
                    if e.tab == .fotos { HStack(spacing: 8) { photoTools }.transition(.opacity) } else { HStack(spacing: 8) { phraseTools }.transition(.opacity) }
                }
            }.padding(.horizontal, 12).frame(height: 42).background(Mira.panel)
            Rectangle().fill(Mira.line).frame(height: 1)
            ZStack { if e.tab == .fotos { photos.transition(.opacity) } else { PhraseShelf(e: e).transition(.opacity) } }.frame(maxHeight: .infinity)
        }.background(Mira.bg)
            .overlay { if drag.target == .out { Rectangle().strokeBorder(Mira.red, lineWidth: 2).allowsHitTesting(false) } }
    }
    private func mode(_ t: BrowserTab, _ icon: Glyph, _ name: String) -> some View {
        Button { withAnimation(Motion.open) { e.tab = t } } label: {
            Ico(icon, 15).foregroundStyle(e.tab == t ? Mira.t1 : Mira.mute).frame(width: 32, height: Size.control - 4)
                .background(RoundedRectangle(cornerRadius: 4).fill(e.tab == t ? Mira.segOn : .clear)).contentShape(Rectangle())
        }.buttonStyle(.plain).tip(name).accessibilityLabel(name).accessibilityAddTraits(e.tab == t ? .isSelected : [])
    }
    @ViewBuilder private var photoTools: some View {
        Button { e.pickFiles() } label: { HStack(spacing: 7) { Ico(.plus, 14); Text(tr("Importar")) } }.buttonStyle(PlainButton(width: 98)).disabled(e.task != nil).measured("Importar")
        Seg(items: [(.todas, tr("Todas")), (.livres, tr("Sem usar")), (.usadas, tr("Usadas"))], value: $e.useFilter).measured("uso das fotos")
        Pick(name: tr("Ordem"), items: [(.nome, tr("Ordem: nome")), (.hora, tr("Ordem: hora"))], value: $e.sort, width: 118).measured("ordem")
        filters.measured("filtros")
        Spacer(minLength: 0)
        Text(e.picked.isEmpty ? "\(num(e.filtered.count))" : "\(num(e.picked.count))/\(num(e.filtered.count))").font(.mono(11)).foregroundStyle(Mira.mute).lineLimit(1).minimumScaleFactor(0.7).frame(width: 74, alignment: .trailing).tip(e.picked.isEmpty ? tr("Fotos") : tr("Fotos escolhidas"))
        Slide(value: Binding(get: { Double(e.thumb) }, set: { e.thumb = CGFloat($0) }), range: 70...230, name: tr("Tamanho das miniaturas"), reset: 112).frame(width: 72)
    }
    /// Estrelas, etiqueta e pasta num botão só, que tem sempre o mesmo tamanho.
    private var filters: some View {
        let n = e.filterCount, open = pops.pop?.owner == "Filtros"
        return PopButton(name: tr("Filtros")) { Pops.shared.filters(e, under: $0) } label: {
            HStack(spacing: 7) {
                Ico(.funnel, 14); Text(tr("Filtros")).font(.ui(12, .medium)); Spacer(minLength: 0)
                Text("\(min(n, 99))").font(.mono(10, .medium)).foregroundStyle(Mira.ink).padding(.horizontal, 5).frame(height: 15).background(RoundedRectangle(cornerRadius: 3).fill(Mira.t1)).opacity(n > 0 ? 1 : 0)
                Ico(.down, 12).foregroundStyle(Mira.mute).rotationEffect(.degrees(open ? 180 : 0))
            }.foregroundStyle(Mira.t1).lineLimit(1).padding(.horizontal, 9).frame(width: 126, height: Size.control)
                .background(RoundedRectangle(cornerRadius: 6).fill(open || n > 0 ? Mira.raised2 : .clear)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(open || n > 0 ? Mira.t1 : Mira.line2))
        }
    }
    @ViewBuilder private var phraseTools: some View {
        Text(tr("Clique num modelo: a frase entra na lâmina atual, no espaço de uma foto.")).font(.ui(12)).foregroundStyle(Mira.mute).lineLimit(1)
        Spacer(minLength: 0)
    }
    @ViewBuilder private var photos: some View {
        let list = e.filtered
        if list.isEmpty {
            Text(e.shots.isEmpty ? tr("As fotos importadas aparecem aqui.") : tr("Nenhuma foto com estes filtros.")).font(.ui(12)).foregroundStyle(Mira.dim).frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: e.thumb, maximum: e.thumb * 1.5), spacing: 8)], spacing: 8) {
                    ForEach(list) { p in BrowserCell(e: e, p: p, side: e.thumb * 0.72, list: list) }
                }.padding(12)
            }
        }
    }
}

// MARK: Frases

/// Escrever a frase, escolher o floreio e arrastar para a lâmina.
struct PhraseShelf: View {
    var e: Editor
    private var open: Photo? { e.phraseID.flatMap { e.photoMap[$0] }.flatMap { $0.phrase == nil ? nil : $0 } }
    var body: some View {
        HStack(spacing: 0) {
            // O editor tem sempre o lugar dele, mesmo sem frase escolhida.
            ScrollView {
                if let p = open, let f = p.phrase { PhraseEditor(e: e, id: p.id, f: f).padding(14) }
                else { Text(tr("Clique num modelo ao lado. Ele entra na lâmina, e aqui você escreve a frase e troca o floreio.")).font(.ui(12)).foregroundStyle(Mira.dim).multilineTextAlignment(.center).padding(.horizontal, 60).padding(.top, 60).frame(maxWidth: .infinity) }
            }.scrollIndicators(.never).frame(width: 420).background(Mira.rail); Rectangle().fill(Mira.line).frame(width: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    SectionLabel(tr("Modelos"))
                    grid { ForEach(Phrase.Model.allCases, id: \.self) { m in
                        Button { e.placePhrase(m) } label: { VStack(spacing: 6) { PhraseView(phrase: .make(m), pt: 0.33).frame(width: 132, height: 96).background(Color(hex: 0xFAF9F6)); Text(m.title).font(.ui(11)).foregroundStyle(Mira.mute) }.contentShape(Rectangle()) }.buttonStyle(.plain).tip(tr("Clique para colocar na lâmina \(min(e.active, e.spreads.count) + 1)")).accessibilityLabel(tr("Colocar na lâmina: \(m.title)"))
                            .rightMenu { [PopItem(tr("Colocar nesta lâmina"), icon: .addRect) { e.placePhrase(m) }, PopItem(tr("Lâmina nova só com a frase"), icon: .addStack) { e.placePhrase(m, .newSpread) }, PopItem(tr("Lâmina nova no começo do álbum"), icon: .toStart) { e.placePhrase(m, .start) }] }
                    } }
                    if !e.phrases.isEmpty {
                        SectionLabel(tr("Suas frases")).padding(.top, 6)
                        grid { ForEach(e.phrases) { p in PhraseCard(e: e, p: p) } }
                    }
                }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        // Clicar numa frase da lâmina abre ela aqui para editar.
        .onChange(of: e.selection) { if let i = e.selectedItem, e.photoMap[i.photoID]?.phrase != nil { e.phraseID = i.photoID } }
    }
    private func grid<C: View>(@ViewBuilder _ c: () -> C) -> some View { LazyVGrid(columns: [GridItem(.adaptive(minimum: 132, maximum: 132), spacing: 14, alignment: .top)], alignment: .leading, spacing: 12, content: c) }
}

struct PhraseCard: View {
    var e: Editor, p: Photo
    @State private var drag = DragState.shared
    var body: some View {
        let used = e.useCount[p.id] ?? 0, on = e.phraseID == p.id
        VStack(spacing: 6) {
            PhraseView(phrase: p.phrase ?? Phrase(), pt: 0.33).frame(width: 132, height: 96).background(Color(hex: 0xFAF9F6)).overlay(Rectangle().strokeBorder(on ? Mira.t1 : .clear, lineWidth: 2).padding(-3))
            Text(used == 0 ? tr("Clique para colocar") : used == 1 ? tr("No álbum") : tr("No álbum \(used)×")).font(.ui(11)).foregroundStyle(used == 0 ? Mira.dim : Mira.t2)
        }.contentShape(Rectangle())
            // Fora do álbum, entra na lâmina atual; no álbum, mostra onde está.
            .onTapGesture { if used == 0 { e.placePhrase(p.id) } else { e.showPhrase(p.id) } }
            .gesture(DragGesture(minimumDistance: 4, coordinateSpace: .named("root")).onChanged { d in
                if !drag.on { drag.start(photos: [p.id], items: [], source: .browser) }; drag.moved(d.location, e)
            }.onEnded { _ in if drag.on { drag.drop(e) } })
            .rightMenu {
                [PopItem(tr("Colocar nesta lâmina"), icon: .addRect) { e.placePhrase(p.id) },
                 PopItem(tr("Lâmina nova só com a frase"), icon: .addStack) { e.placePhrase(p.id, .newSpread) },
                 PopItem(tr("Duplicar"), icon: .copy) { e.duplicatePhrase(p.id) },
                 PopItem(tr("Apagar a frase"), icon: .trash, line: true) { if e.phraseID == p.id { e.phraseID = nil }; e.removePhotos([p.id]) }]
            }.accessibilityElement().accessibilityLabel(p.name).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

/// O mesmo editor serve na galeria e no painel da direita.
struct PhraseEditor: View {
    var e: Editor, id: UUID, f: Phrase, w: CGFloat = 392
    var body: some View {
        let tight = w < 340, half = tight ? (w - 8) / 2 : 124
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 8) {
                Pick(name: tr("Modelo"), items: Phrase.Model.allCases.map { ($0, $0.title) }, value: Binding(get: { f.model }, set: { m in e.updatePhrase(id) { q in let n = Phrase.make(m); q.model = m; q.sizePt = n.sizePt; q.flourish = n.flourish; q.flourishScale = n.flourishScale; if q.small.isEmpty { q.small = n.small } } }), width: half)
                Pick(name: tr("Letra"), items: Phrase.Face.allCases.map { ($0, $0.title) }, value: Binding(get: { f.face }, set: { v in e.updatePhrase(id) { $0.face = v } }), width: half)
                if !tight { ideas }
                Spacer(minLength: 0)
            }
            if tight { ideas }
            TextField("", text: Binding(get: { f.text }, set: { v in e.updatePhrase(id, key: tr("frase")) { $0.text = v } }), prompt: Text(tr("Escreva a frase")).foregroundStyle(Mira.dim), axis: .vertical).textFieldStyle(.plain).font(.mono(12)).foregroundStyle(Mira.t1).lineLimit(3, reservesSpace: true).padding(9).background(RoundedRectangle(cornerRadius: 6).fill(Mira.lcd)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Mira.line2)).accessibilityLabel(tr("Frase"))
            Field(hint: tr("Data, lugar ou autor"), text: Binding(get: { f.small }, set: { v in e.updatePhrase(id, key: "linha") { $0.small = v } }))
            SectionLabel(tr("Floreio"))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 58), spacing: 6)], spacing: 6) {
                ForEach(Flourish.allCases, id: \.self) { x in
                    Button { e.updatePhrase(id) { $0.flourish = x } } label: {
                        Group { if x == .nenhum { Ico(.none, 15).foregroundStyle(Mira.mute) } else { FlourishView(x: x) } }
                            .frame(maxWidth: .infinity).frame(height: 36).background(RoundedRectangle(cornerRadius: 4).fill(f.flourish == x ? Mira.raised2 : .clear)).overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(f.flourish == x ? Mira.t1 : Mira.line2)).contentShape(Rectangle())
                    }.buttonStyle(.plain).tip(x.title).accessibilityLabel(x.title)
                }
            }
            Knob(name: tr("Letra"), value: Double(f.sizePt), range: 8...90, text: "\(dec(Double(f.sizePt), 0)) pt", reset: Double(Phrase.make(f.model).sizePt), set: { v in e.updatePhrase(id, key: "tamf") { $0.sizePt = CGFloat(v.rounded()) } }, ended: e.endGesture)
            Knob(name: tr("Floreio"), value: Double(f.flourishScale), range: 0.4...2.5, text: "\(Int((f.flourishScale * 100).rounded()))%", reset: Double(Phrase.make(f.model).flourishScale), set: { v in e.updatePhrase(id, key: "tamfl") { $0.flourishScale = CGFloat(v) } }, ended: e.endGesture)
            HStack { Text(tr("Cor")).font(.ui(11)).foregroundStyle(Mira.mute); Spacer(); ColorDot(name: tr("Cor da frase"), hex: f.hex) { h in e.updatePhrase(id, key: "corf") { $0.hex = h } } }
        }
    }
    private var ideas: some View {
        PopButton(name: tr("Ideias")) { r in Pops.shared.pick(Phrase.ideas.map { s in PopItem(s, on: f.text == s) { e.updatePhrase(id) { $0.text = s } } }, under: r, owner: "Ideias") } label: {
            HStack(spacing: 6) { Text(tr("Ideias")).font(.ui(12, .medium)); Ico(.down, 12).foregroundStyle(Mira.mute) }.foregroundStyle(Mira.t1).frame(width: 82, height: Size.control).background(RoundedRectangle(cornerRadius: 6).fill(Mira.raised)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Mira.line2))
        }
    }
}
struct FlourishView: View {
    var x: Flourish
    var body: some View {
        let c = Mira.t1
        Canvas { g, s in
            let w = min(s.width - 10, x.ratio > 0 ? (s.height - 8) / x.ratio : 0)
            g.withCGContext { x.draw(in: $0, CGRect(x: (s.width - w) / 2, y: (s.height - w * x.ratio) / 2, width: w, height: w * x.ratio), color: NSColor(c).cgColor) }
        }
    }
}

struct BrowserCell: View {
    var e: Editor, p: Photo, side: CGFloat, list: [Photo]
    @State private var drag = DragState.shared
    var body: some View {
        let used = e.useCount[p.id] ?? 0, on = e.picked.contains(p.id)
        PhotoImage(path: p.path).aspectRatio(p.aspect, contentMode: .fit).opacity(used > 0 ? 0.32 : 1)
            .overlay(alignment: .topLeading) { if used > 1 { Text("\(used)×").font(.mono(10)).foregroundStyle(.white).padding(.horizontal, 4).background(RoundedRectangle(cornerRadius: 3).fill(.black.opacity(0.6))).padding(4) } }
            .overlay(alignment: .bottomLeading) { if let l = p.label { Circle().fill(Mira.label(l)).frame(width: 7, height: 7).padding(5) } }
            .overlay(Rectangle().strokeBorder(on ? Mira.t1 : .clear, lineWidth: 2).padding(-3))
            .frame(maxWidth: .infinity).frame(height: side).contentShape(Rectangle())
            .onTapGesture {
                let f = Mods.now
                if NSApp.currentEvent?.clickCount == 2 { withAnimation(Motion.open) { e.quickLook = p.id }; return }
                if f.contains(.shift), let a = e.pickAnchor, let x = list.firstIndex(where: { $0.id == a }), let y = list.firstIndex(where: { $0.id == p.id }) { e.picked.formUnion(list[min(x, y)...max(x, y)].map(\.id)) }
                else if f.contains(.command) { if e.picked.remove(p.id) == nil { e.picked.insert(p.id) }; e.pickAnchor = p.id }
                else { e.picked = [p.id]; e.pickAnchor = p.id }
                e.selection = []; e.panning = nil
            }
            .gesture(DragGesture(minimumDistance: 4, coordinateSpace: .named("root")).onChanged { d in
                if !drag.on { if !on { e.picked = [p.id]; e.pickAnchor = p.id }; drag.start(photos: on ? list.filter { e.picked.contains($0.id) }.map(\.id) : [p.id], items: [], source: .browser) }
                drag.moved(d.location, e)
            }.onEnded { _ in if drag.on { drag.drop(e) } })
            .rightMenu {
                let ids = on ? list.filter { e.picked.contains($0.id) }.map(\.id) : [p.id], one = ids.count == 1
                var l = [PopItem(tr("Juntar à lâmina atual"), icon: .addRect) { e.add(ids, to: e.active) },
                         PopItem(one ? tr("Nova lâmina com esta foto") : tr("Nova lâmina com \(num(ids.count)) fotos"), icon: .addStack) { e.newSpread(at: e.spreads.count, photos: ids) }]
                if used > 0, let i = e.spreads.firstIndex(where: { $0.items.contains { $0.photoID == p.id } }) { l.append(PopItem(tr("Ir para a lâmina \(i + 1)"), icon: .arrow) { e.go(i); if let s = e.current { e.selection = Set(s.items.filter { $0.photoID == p.id }.map(\.id)) } }) }
                l.append(PopItem(tr("Mostrar no Finder"), icon: .folder, line: true) { NSWorkspace.shared.activateFileViewerSelecting([p.url]) })
                l.append(PopItem(one ? tr("Tirar do projeto") : tr("Tirar \(num(ids.count)) fotos do projeto"), icon: .cross, line: true) { e.removePhotos(Set(ids)) })
                return l
            }
            .tip(p.name).accessibilityElement().accessibilityLabel(p.name).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

// MARK: Painel

/// Seção que abre e fecha, e lembra como ficou.
struct Fold<C: View>: View {
    var title: Words
    @ViewBuilder var content: C
    @State private var open: Bool
    init(_ t: Words, @ViewBuilder content: () -> C) { title = t; self.content = content(); _open = State(initialValue: UserDefaults.standard.object(forKey: "secao." + t.raw) as? Bool ?? true) }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(Motion.open) { open.toggle() }; UserDefaults.standard.set(open, forKey: "secao." + title.raw) } label: {
                HStack { SectionLabel(tr(title)); Spacer(); Ico(.down, 12).foregroundStyle(Mira.dim).rotationEffect(.degrees(open ? 180 : 0)) }.padding(.horizontal, 16).frame(height: 38).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(tr(title)).zIndex(1)
            // O conteúdo desliza de trás do título, e a altura acompanha: nada aparece de repente.
            VStack(alignment: .leading, spacing: 11) { content }.padding(.horizontal, 16).padding(.bottom, 16).frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true).offset(y: open ? 0 : -14).opacity(open ? 1 : 0)
                .frame(height: open ? nil : 0, alignment: .top).clipped().allowsHitTesting(open).accessibilityHidden(!open)
        }.frame(maxWidth: .infinity, alignment: .leading).overlay(alignment: .bottom) { Rectangle().fill(Mira.line).frame(height: 1) }
    }
}

struct Inspector: View {
    @Bindable var e: Editor
    var width: CGFloat
    var body: some View {
        ScrollView {
            // Trocar de assunto (álbum, foto, frase, texto) passa de um para o outro; trocar de foto não pisca.
            ZStack(alignment: .top) { VStack(alignment: .leading, spacing: 0) {
                if let t = e.textSelection.flatMap({ id in e.current?.texts.first { $0.id == id } }), e.mode == .editar { TextPanel(e: e, t: t) }
                else if let it = e.selectedItem, let p = e.photoMap[it.photoID] {
                    if let f = p.phrase { head(p.name, ""); if e.tab != .frases || !e.showBrowser || e.libraryOpen { Fold("Frase") { PhraseEditor(e: e, id: p.id, f: f, w: width - 32) } }; if e.mode != .editar, let c = e.current { Fold("Lâmina \(e.active + 1)") { SpreadPanel(e: e, s: c) } }; if e.mode == .editar { Fold("Posição, em cm") { RectFields(e: e, id: it.id, r: it.rect) } } }
                    else { head(p.name, ""); PhotoPanel(e: e, it: it, p: p, w: width - 32); ImageInfo(e: e, p: p, it: it) }
                } else if e.tab == .fotos, e.picked.count == 1, let p = e.picked.first.flatMap({ e.photoMap[$0] }) {
                    head(p.name, ""); Fold("Design") { PhotoImage(path: p.path, tier: .preview).aspectRatio(p.aspect, contentMode: .fit).frame(maxHeight: width * 1.1).frame(maxWidth: .infinity) }; ImageInfo(e: e, p: p, it: nil)
                } else { AlbumPanel(e: e, w: width - 32) }
            }.id(subject).transition(.opacity) }.animation(Motion.open, value: subject)
        }.scrollIndicators(.never).frame(width: width).clipped().background(Mira.rail)
    }
    private var subject: String {
        if e.mode == .editar, let t = e.textSelection, e.current?.texts.contains(where: { $0.id == t }) == true { return "texto" }
        if let i = e.selectedItem, let p = e.photoMap[i.photoID] { return p.phrase == nil ? tr("foto") : tr("frase") }
        return e.tab == .fotos && e.picked.count == 1 ? "galeria" : "album"
    }
    private func head(_ a: String, _ b: String) -> some View { Text(a).font(.ui(14, .semibold)).foregroundStyle(Mira.t1).lineLimit(1).truncationMode(.middle).padding(.horizontal, 16).frame(height: 44).frame(maxWidth: .infinity, alignment: .leading).overlay(alignment: .bottom) { Rectangle().fill(Mira.line).frame(height: 1) } }
}

struct Knob: View {
    var name: String, value: Double, range: ClosedRange<Double>, text: String, reset: Double, set: (Double) -> Void, ended: () -> Void
    var body: some View {
        HStack(spacing: 8) {
            Text(name).font(.ui(11)).foregroundStyle(Mira.mute).frame(width: 56, alignment: .leading)
            Slide(value: Binding(get: { value }, set: { set($0) }), range: range, name: name, reset: reset, ended: ended)
            Button { set(reset); ended() } label: { Ico(.reset, 12).foregroundStyle(abs(value - reset) > 1e-4 ? Mira.mute : .clear).frame(width: 14, height: 18).contentShape(Rectangle()) }.buttonStyle(.plain).disabled(abs(value - reset) <= 1e-4).accessibilityLabel(tr("Voltar \(name) ao padrão"))
            Text(text).font(.mono(11)).foregroundStyle(Mira.t2).lineLimit(1).frame(width: 46, alignment: .trailing)
        }
    }
}

struct PhotoPanel: View {
    var e: Editor, it: Item, p: Photo, w: CGFloat
    @State private var start: Crop?
    private var tone: Tone { it.tone ?? Tone() }
    private func setTone(_ k: String, _ f: @escaping (inout Tone) -> Void) { e.updateItem(it.id, key: k) { var t = $0.tone ?? Tone(); f(&t); $0.tone = t.isNeutral ? nil : t } }
    var body: some View {
        Fold("Design") {
            let H = w * 0.86, k = min((w - 36) / it.rect.width, (H - 30) / it.rect.height), f = CGSize(width: it.rect.width * k, height: it.rect.height * k)
            let fit = PhotoFit(frame: f, aspect: p.aspect, crop: it.crop, subject: p.subject)
            ZStack {
                PhotoImage(path: p.path, tier: .preview, tone: it.tone).frame(width: fit.size.width, height: fit.size.height).rotationEffect(.degrees(it.crop.angle)).offset(fit.offset).opacity(0.28)
                PhotoImage(path: p.path, tier: .preview, tone: it.tone).frame(width: fit.size.width, height: fit.size.height).rotationEffect(.degrees(it.crop.angle)).offset(fit.offset).frame(width: f.width, height: f.height).clipped()
                if Prefs.shared.thirds != 2 { Thirds().frame(width: f.width, height: f.height) }; Rectangle().strokeBorder(Mira.t1, lineWidth: 1).frame(width: f.width, height: f.height)
            }.frame(width: w, height: H).background(Mira.lcd).clipped().contentShape(Rectangle()).pointerStyle(.grabIdle)
                .gesture(DragGesture(minimumDistance: 1).onChanged { d in
                    let c = start ?? it.crop; start = c
                    let b = PhotoFit(frame: f, aspect: p.aspect, crop: c, subject: p.subject)
                    e.updateItem(it.id, key: "pan") { $0.crop = b.dragged(by: d.translation, crop: c) }
                }.onEnded { _ in start = nil; e.endGesture() })
            VStack(spacing: 6) {
                Knob(name: tr("Escala"), value: it.crop.scale, range: 1...4, text: "\(Int((it.crop.scale * 100).rounded()))%", reset: 1, set: { v in e.updateItem(it.id, key: "zoom") { $0.crop.scale = v } }, ended: e.endGesture)
                Knob(name: tr("Ângulo"), value: it.crop.angle, range: -15...15, text: "\(dec(it.crop.angle))°", reset: 0, set: { v in e.updateItem(it.id, key: "ang") { $0.crop.angle = abs(v) < 0.2 ? 0 : v } }, ended: e.endGesture)
                Knob(name: tr("Opacidade"), value: it.opacity, range: 0.05...1, text: "\(Int((it.opacity * 100).rounded()))%", reset: 1, set: { v in e.updateItem(it.id, key: "opa") { $0.opacity = v } }, ended: e.endGesture)
                Knob(name: tr("Borda"), value: it.borderPt, range: 0...20, text: "\(dec(it.borderPt)) pt", reset: Double(e.spec.imageBorderPt ?? 0), set: { v in e.updateItem(it.id, key: "bor") { $0.borderPt = v < 0.3 ? 0 : v } }, ended: e.endGesture)
                Knob(name: tr("Raio"), value: it.radiusPt ?? 0, range: 0...120, text: "\(dec(it.radiusPt ?? 0, 0)) pt", reset: 0, set: { v in e.updateItem(it.id, key: "raio") { $0.radiusPt = v < 1 ? nil : v.rounded() } }, ended: e.endGesture)
                HStack { Text(tr("Cor da borda")).font(.ui(11)).foregroundStyle(Mira.mute); Spacer(); ColorDot(name: tr("Cor da borda"), hex: it.borderHex) { h in e.updateItem(it.id, key: "corb") { $0.borderHex = h } } }.dim(it.borderPt == 0)
            }
            Button(tr("Enquadrar no assunto")) { e.updateItem(it.id, animation: Motion.open) { $0.crop = Crop() } }.buttonStyle(PlainButton(fill: true)).disabled(it.crop == Crop()).tip(tr("Mostra o assunto inteiro e respeita a regra dos terços da foto original"))
        }
        Fold("Ajustes de tonalidade") {
            VStack(spacing: 6) {
                Knob(name: tr("Brilho"), value: tone.brightness * 100, range: -100...100, text: "\(Int((tone.brightness * 100).rounded()))", reset: 0, set: { v in setTone("bri") { $0.brightness = abs(v) < 2 ? 0 : (v / 100) } }, ended: e.endGesture)
                Knob(name: tr("Contraste"), value: tone.contrast * 100, range: -100...100, text: "\(Int((tone.contrast * 100).rounded()))", reset: 0, set: { v in setTone("con") { $0.contrast = abs(v) < 2 ? 0 : (v / 100) } }, ended: e.endGesture)
            }
            HStack { Text(tr("Preto e branco")).font(.ui(11)).foregroundStyle(Mira.mute); Spacer(); Pick(name: tr("Preto e branco"), items: Tone.BW.allCases.map { ($0, $0.title) }, value: Binding(get: { tone.bw }, set: { v in setTone("pb\(v)") { $0.bw = v } }), width: 146) }
        }
        if e.mode == .editar { Fold("Posição, em cm") { RectFields(e: e, id: it.id, r: it.rect) } }
    }
}

struct RectFields: View {
    var e: Editor, id: UUID, r: CGRect
    var body: some View {
        let k = Double(e.spec.heightCM)
        func f(_ n: String, _ v: CGFloat, _ g: @escaping (inout CGRect, CGFloat) -> Void) -> some View {
            HStack(spacing: 6) { Text(n).font(.mono(11)).foregroundStyle(Mira.dim).frame(width: 10); NumField(name: n, value: (Double(v) * k * 100).rounded() / 100, width: 0) { x in var q = r; g(&q, CGFloat(x / k)); if q.width > 0.01, q.height > 0.01 { e.setRects([id: q], key: "campo" + n); e.endGesture() } } }
        }
        return Grid(horizontalSpacing: 14, verticalSpacing: 8) {
            GridRow { f("X", r.minX) { $0.origin.x = $1 }; f("Y", r.minY) { $0.origin.y = $1 } }
            GridRow { f(tr("L##largura"), r.width) { $0.size.width = $1 }; f(tr("A##altura"), r.height) { $0.size.height = $1 } }
        }
    }
}

struct ImageInfo: View {
    var e: Editor, p: Photo, it: Item?
    @State private var x: [String: String] = [:]
    var body: some View {
        Fold("Informação da imagem") {
            let u = e.spec.units, uses = e.useCount[p.id] ?? 0, want = Prefs.shared.exif
            VStack(spacing: 0) {
                if let it {
                    InfoRow(tr("Moldura (L × A)"), "\(dec(u.show(it.rect.width * e.spec.heightCM), 2)) × \(dec(u.show(it.rect.height * e.spec.heightCM), 2)) \(u.rawValue)")
                    InfoRow(tr("PPP efetivo"), "\(Int((Double(e.spec.dpi) / max(e.enlargement(it), 0.01) * 100).rounded()))")
                    InfoRow(tr("Ampliação"), "\(e.enlargement(it) > Prefs.shared.limit ? "⚠ " : "")\(Int(e.enlargement(it).rounded()))%").tip(e.enlargement(it) > Prefs.shared.limit ? tr("Acima de \(Int(Prefs.shared.limit))% a foto pode perder nitidez no papel.") : "")
                }
                ForEach(Reader.exifFields.filter { want.contains($0.0) }, id: \.0) { k, n in InfoRow(n, value(k) ?? "–") }
                InfoRow(tr("Estrelas"), p.stars > 0 ? String(repeating: "★", count: p.stars) : "–")
                InfoRow(tr("No álbum"), uses == 0 ? tr("Não usada") : uses == 1 ? tr("1 vez") : tr("\(uses) vezes"))
            }
        }.task(id: p.path) { let u = p.url; x = await Task.detached { Reader.exif(u) }.value }
    }
    private func value(_ k: String) -> String? {
        switch k {
        case "dim": "\(p.width) × \(p.height) px"
        case "hora": p.date?.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year().hour().minute().locale(Language.locale))
        case "cam": p.camera
        default: x[k]
        }
    }
}

struct AlbumPanel: View {
    var e: Editor, w: CGFloat
    @State private var moving: Int?
    @State private var to: Int?
    var body: some View {
        let lost = e.missing.count, s = e.shots, u = e.spec.units
        HStack { Text(e.project.name).font(.ui(14, .semibold)).foregroundStyle(Mira.t1).lineLimit(1); Spacer(); Text(e.spec.name).font(.mono(12)).foregroundStyle(Mira.t2) }.padding(.horizontal, 16).frame(height: 44).overlay(alignment: .bottom) { Rectangle().fill(Mira.line).frame(height: 1) }
        if lost > 0 {
            Fold("Fotos não encontradas") {
                Text(tr("\(num(lost)) fotos mudaram de lugar ou o HD está desconectado.")).font(.ui(12)).foregroundStyle(Mira.t2).fixedSize(horizontal: false, vertical: true)
                Button(tr("Localizar pasta")) { if let u = pickFolder(tr("Procurar aqui")) { e.relink(u) } }.buttonStyle(PlainButton(fill: true))
            }
        }
        Fold("Informação do álbum") {
            let h = s.filter { $0.orientation == "H" }.count, v = s.filter { $0.orientation == "V" }.count, models = Set(e.spreads.filter { !$0.items.isEmpty }.map { LayoutEngine.signature($0.items.map(\.rect)) }).count, toned = e.spreads.flatMap(\.items).filter { $0.tone != nil }.count
            VStack(spacing: 0) {
                InfoRow(tr("Máximo de páginas"), "\(e.spec.maxPages)"); InfoRow(tr("Mínimo de páginas"), "\(e.spec.minPages)")
                InfoRow(tr("Lâmina aberta"), "\(dec(u.show(e.spec.widthCM), 2)) × \(dec(u.show(e.spec.heightCM), 2)) \(u.rawValue)")
                InfoRow(tr("Lâminas"), tr("\(e.spreads.count) (\(e.spreads.count * 2) páginas)")); InfoRow(tr("Modelos diferentes"), "\(models)")
                InfoRow(tr("Imagens"), num(s.count)); InfoRow(tr("Horizontais / verticais"), "\(num(h)) / \(num(v))"); InfoRow(tr("Com ajuste de tonalidade"), num(toned))
            }
        }
        if let c = e.current {
            Fold("Lâmina \(e.active + 1)") { SpreadPanel(e: e, s: c) }
        }
        Fold("Preferências do álbum") {
            pick(tr("Perfil de cor")) { Pick(name: tr("Perfil de cor"), items: [(false, "sRGB"), (true, "Adobe RGB")], value: Binding(get: { e.spec.adobe }, set: { v in e.edit { $0.spec.adobe = v } }), width: 136) }
            pick(tr("Unidades")) { Pick(name: tr("Unidades"), items: Unit.allCases.map { ($0, $0.title) }, value: Binding(get: { u }, set: { v in e.edit { $0.spec.units = v } }), width: 136) }
            pick(tr("Modelos")) { Pick(name: tr("Modelos"), items: LayoutFilter.allCases.map { ($0, $0.short) }, value: Binding(get: { e.spec.filter }, set: { v in e.edit { $0.spec.filter = v } }), width: 136) }
            Knob(name: tr("Espaço"), value: Double(e.spec.gapPt), range: 0...40, text: "\(dec(Double(e.spec.gapPt), 0)) pt", reset: 4, set: { e.setGap(CGFloat($0.rounded()), album: true) }, ended: { e.finishGap(); e.endGesture() })
            Knob(name: tr("Borda"), value: Double(e.spec.imageBorderPt ?? 0), range: 0...20, text: "\(dec(Double(e.spec.imageBorderPt ?? 0))) pt", reset: 0, set: { e.setBorder($0 < 0.3 ? 0 : CGFloat($0)) }, ended: e.endGesture)
            pick(tr("Cor da borda")) { ColorDot(name: tr("Cor da borda"), hex: e.spec.imageBorderHex ?? 0) { e.setBorder(hex: $0) } }.dim((e.spec.imageBorderPt ?? 0) == 0)
            pick(tr("Cor de fundo")) { ColorDot(name: tr("Cor de fundo do álbum"), hex: e.spec.backgroundHex) { h in e.edit("fundoA") { $0.spec.backgroundHex = h } } }
        }
        if !e.spreads.isEmpty { Fold("Grade de lâminas") { grid } }
    }
    private func pick<C: View>(_ t: String, @ViewBuilder _ c: () -> C) -> some View { HStack { Text(t).font(.ui(11)).foregroundStyle(Mira.mute); Spacer(); c() } }

    private var grid: some View {
        let cols = max(2, Int((w + 12) / 122)), t = (w - CGFloat(cols - 1) * 12) / CGFloat(cols), h = t / e.spec.W
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(t), spacing: 12), count: cols), spacing: 10) {
            ForEach(Array(e.spreads.enumerated()), id: \.element.id) { i, s in
                VStack(spacing: 4) {
                    Paper(e: e, s: s, height: h, tier: .thumb).allowsHitTesting(false).overlay(Rectangle().strokeBorder(i == e.active || to == i ? Mira.red : .clear, lineWidth: 2).padding(-2))
                    Text("\(i + 1)").font(.mono(10)).foregroundStyle(i == e.active ? Mira.t1 : Mira.dim).frame(height: 13)
                }.opacity(moving == i ? 0.35 : 1).contentShape(Rectangle()).onTapGesture { e.go(i) }
                    .gesture(DragGesture(minimumDistance: 5, coordinateSpace: .named("grade")).onChanged { d in
                        moving = i; let c = min(cols - 1, Int(max(0, d.location.x) / (t + 12))), r = Int(max(0, d.location.y) / (h + 27)), n = min(max(r * cols + c, 0), e.spreads.count - 1)
                        if to != n { withAnimation(Motion.hover) { to = n } }
                    }.onEnded { _ in if let t = to { e.moveSpread(i, to: t) }; moving = nil; to = nil })
                    .accessibilityElement().accessibilityLabel(tr("Lâmina \(i + 1)")).accessibilityAddTraits(.isButton)
            }
        }.coordinateSpace(.named("grade"))
    }
}

struct SpreadPanel: View {
    var e: Editor, s: Spread
    var body: some View {
        let free = s.layoutID == nil && !s.items.isEmpty
        Knob(name: tr("Espaço"), value: Double(s.gapPt ?? e.spec.gapPt), range: 0...40, text: free ? tr("livre") : "\(dec(Double(s.gapPt ?? e.spec.gapPt), 0)) pt", reset: Double(e.spec.gapPt), set: { e.setGap(CGFloat($0.rounded()), album: false) }, ended: e.endGesture).dim(free).tip(free ? tr("Layout feito à mão: o espaço é o que você definiu.") : "")
        HStack { Text(tr("Cor de fundo")).font(.ui(11)).foregroundStyle(Mira.mute); Spacer()
            Button { e.edit { if $0.spreads.indices.contains(e.active) { $0.spreads[e.active].backgroundHex = nil } } } label: { Ico(.reset, 12).foregroundStyle(Mira.mute).frame(width: 20, height: 20).contentShape(Rectangle()) }.buttonStyle(.plain).tip(tr("Igual ao álbum")).accessibilityLabel(tr("Cor igual ao álbum")).disabled(s.backgroundHex == nil).opacity(s.backgroundHex == nil ? 0 : 1)
            ColorDot(name: tr("Cor de fundo"), hex: s.backgroundHex ?? e.spec.backgroundHex) { h in e.edit("fundo") { if $0.spreads.indices.contains(e.active) { $0.spreads[e.active].backgroundHex = h } } } }
        Group {
            Knob(name: tr("Foto"), value: Double(s.backgroundOpacity), range: 0.05...1, text: "\(Int((s.backgroundOpacity * 100).rounded()))%", reset: 1, set: { v in e.edit("bgo", animation: nil) { if $0.spreads.indices.contains(e.active) { $0.spreads[e.active].backgroundOpacity = CGFloat(v) } } }, ended: e.endGesture)
            Button(tr("Tirar a foto de fundo")) { e.setBackground(nil, e.active) }.buttonStyle(PlainButton(fill: true))
        }.dim(s.backgroundPhoto == nil)
    }
}

struct TextPanel: View {
    var e: Editor, t: TextItem
    static let fonts = ["Inter Tight", "IBM Plex Mono", "Helvetica Neue", "Avenir Next", "Futura", "Gill Sans", "Optima", "Baskerville", "Didot", "Garamond", "Georgia", "Hoefler Text", "Palatino", "Snell Roundhand"].filter { NSFont(name: $0, size: 12) != nil }
    var body: some View {
        Fold("Texto") {
            TextField(tr("Texto"), text: Binding(get: { t.text }, set: { v in e.updateText(t.id, key: "txt") { $0.text = v } }), axis: .vertical).textFieldStyle(.plain).font(.mono(12)).foregroundStyle(Mira.t1).lineLimit(3, reservesSpace: true).padding(9).background(RoundedRectangle(cornerRadius: 6).fill(Mira.lcd)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Mira.line2))
            Pick(name: tr("Fonte"), items: Self.fonts.map { ($0, $0) }, value: Binding(get: { t.font }, set: { v in e.updateText(t.id) { $0.font = v } }), width: 220)
            Knob(name: tr("Tamanho"), value: Double(t.sizePt), range: 6...160, text: "\(dec(Double(t.sizePt), 0)) pt", reset: 24, set: { v in e.updateText(t.id, key: "tam") { $0.sizePt = CGFloat(v.rounded()) } }, ended: e.endGesture)
            HStack { Seg(items: [(.left, tr("Esq.")), (.center, tr("Centro")), (.right, tr("Dir."))], value: Binding(get: { t.align }, set: { v in e.updateText(t.id) { $0.align = v } })); Spacer(); ColorDot(name: tr("Cor do texto"), hex: t.hex) { h in e.updateText(t.id, key: "cort") { $0.hex = h } } }
            Button(tr("Apagar texto")) { e.removeText(t.id) }.buttonStyle(PlainButton(fill: true))
        }
        Fold("Posição, em cm") { RectFields(e: e, id: t.id, r: t.rect) }
    }
}

extension View {
    /// Um controle sem uso no momento fica no lugar dele, apagado, em vez de sumir e mexer no resto.
    func dim(_ off: Bool) -> some View { disabled(off).opacity(off ? 0.35 : 1) }
}
