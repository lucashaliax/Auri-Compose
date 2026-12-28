import SwiftUI
import AppKit
import ComposeCore

enum Mode: Hashable { case montar, editar, ver }
enum DialogKind: Equatable { case novo, exportar, montagem, versoes, limpar, preferencias(PrefTab) }
enum BrowserTab: Hashable { case fotos, frases }
enum UseFilter: Hashable { case todas, livres, usadas }
enum SortBy: Hashable { case hora, nome }

struct TaskState: Equatable { var title: String; var done: Int; var total: Int }

/// O álbum aberto e tudo o que se pode fazer com ele.
@MainActor @Observable final class Editor {
    private(set) var project: Project
    let url: URL
    private(set) var photoMap: [UUID: Photo] = [:]
    private(set) var useCount: [UUID: Int] = [:]

    var active = 0
    /// Posição da rolagem das lâminas. Um número inteiro deixa a lâmina no centro.
    var scroll: CGFloat = 0
    var timelineScroll: CGFloat = 0
    var selection: Set<UUID> = []
    var textSelection: UUID?
    var picked: Set<UUID> = []
    var pickAnchor: UUID?
    var mode = Mode.montar
    var libraryOpen = false
    var tab = BrowserTab.fotos
    /// Frase aberta no editor da galeria.
    var phraseID: UUID?
    var preview: PageLayout?
    var panning: UUID?
    var showBrowser = true
    var showInspector = true
    var showTimeline = true
    var quickLook: UUID?
    var message: String?
    var task: TaskState?
    var problem: String?
    var guides: [Guide] = []

    // Navegador de fotos
    var useFilter = UseFilter.todas
    var sort = SortBy.nome
    var starFilter: Set<Int> = []
    /// Vazio dentro do conjunto quer dizer "sem etiqueta".
    var labelFilter: Set<String> = []
    var folderFilter: Set<String> = []
    var filterCount: Int { starFilter.count + labelFilter.count + folderFilter.count }
    var thumb: CGFloat = 112

    @ObservationIgnored private var undoStack: [Snap] = []
    @ObservationIgnored private var redoStack: [Snap] = []
    @ObservationIgnored private var lastKey: String?
    @ObservationIgnored private var known: [UUID: Photo] = [:]
    @ObservationIgnored private var layoutCache: [String: [PageLayout]] = [:]
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var messageTask: Task<Void, Never>?
    @ObservationIgnored private var snapTask: Task<Void, Never>?
    @ObservationIgnored var cancelTask = false
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    @ObservationIgnored private(set) var closed = false
    @ObservationIgnored private var lastSave: Date?
    @ObservationIgnored private var pendingChange = false
    /// O arquivo do projeto não pôde ser gravado; as mudanças estão guardadas neste Mac.
    private(set) var unsaved = false
    /// O que o topo mostra: esperando gravar, ou a hora da última gravação.
    private(set) var saving = false
    private(set) var savedAt: Date?
    /// Fotos que não estão mais no lugar.
    private(set) var lost: Set<UUID> = []
    @ObservationIgnored private var checkedAt = Date.distantPast
    @ObservationIgnored private var checking = false
    @ObservationIgnored private var orderMemo: (SortBy, Int, [Photo])?
    @ObservationIgnored private var version = 0
    private(set) var canUndo = false
    private(set) var canRedo = false

    struct Snap { var spreads: [Spread]; var spec: AlbumSpec; var photos: [Photo]; var active: Int }
    struct Guide: Hashable { var vertical: Bool; var at: CGFloat }

    init(project: Project, url: URL) {
        self.project = project; self.url = url
        savedAt = project.modified; refreshMaps(); noteRecent()
        if let d = try? Data(contentsOf: url) { Backups.queue.async { Backups.keep(d, url, every: 0) } }
        check(); Task { await findSubjects() }
    }

    // MARK: Mudanças, desfazer e salvar

    private func refreshMaps() {
        photoMap = Dictionary(project.photos.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        known.merge(photoMap) { _, b in b }; version += 1
        recount()
    }
    private func recount() {
        var c: [UUID: Int] = [:]
        for s in project.spreads { for i in s.items { c[i.photoID, default: 0] += 1 }; if let b = s.backgroundPhoto { c[b, default: 0] += 1 } }
        if c != useCount { useCount = c }
    }
    private var snap: Snap { Snap(spreads: project.spreads, spec: project.spec, photos: project.photos, active: active) }

    /// Toda mudança passa por aqui. `key` junta mudanças seguidas (arrastar um controle) num só desfazer.
    func edit(_ key: String? = nil, animation: Animation? = Motion.move, _ f: (inout Project) -> Void) {
        let before = snap
        var p = project
        f(&p)
        guard p.spreads != project.spreads || p.spec != project.spec || p.photos != project.photos else { return }
        if key == nil || key != lastKey { undoStack.append(before); redoStack = [] }
        lastKey = key
        let photosChanged = p.photos != project.photos
        withAnimation(animation) {
            project = p
            if photosChanged { refreshMaps() } else { recount() }
            clamp()
        }
        canUndo = true; canRedo = !redoStack.isEmpty
        save()
    }
    func endGesture() { lastKey = nil }

    private func clamp() {
        active = min(max(active, 0), project.spreads.count)
        let ids = Set(project.spreads.flatMap { $0.items.map(\.id) })
        selection.formIntersection(ids)
        if let p = panning, !ids.contains(p) { panning = nil }
        if let t = textSelection, !project.spreads.contains(where: { $0.texts.contains { $0.id == t } }) { textSelection = nil }
        if scroll.rounded() != CGFloat(active) || scroll > CGFloat(project.spreads.count) { scroll = CGFloat(active) }
    }
    private func restore(_ s: Snap) {
        withAnimation(Motion.move) {
            project.spreads = s.spreads; project.spec = s.spec; 
            if s.photos != project.photos { project.photos = s.photos.map { $0.phrase == nil ? known[$0.id] ?? $0 : $0 }; refreshMaps() } else { recount() }
            active = s.active; scroll = CGFloat(s.active); preview = nil; clamp()
        }
        layoutCache = [:]; lastKey = nil; canUndo = !undoStack.isEmpty; canRedo = !redoStack.isEmpty; save()
    }
    func undo() { guard let s = undoStack.popLast() else { return }; redoStack.append(snap); restore(s) }
    func redo() { guard let s = redoStack.popLast() else { return }; undoStack.append(snap); restore(s) }

    /// Mudou algo: grava daqui a pouco, fora da tela principal, para um disco lento não travar o app.
    private func save() {
        guard !closed else { return }
        pendingChange = true; saveTask?.cancel(); if !saving { saving = true }
        saveTask = Task { try? await Task.sleep(for: .seconds(0.7)); if !Task.isCancelled { write(wait: false) } }
    }
    /// Grava já e espera terminar.
    func saveNow() { guard !closed else { return }; saveTask?.cancel(); write(wait: true) }

    private func write(wait: Bool) {
        var p = project; p.modified = Date()
        var d = try? p.data()
        if d == nil { p.heal(); project = p; refreshMaps(); d = try? p.data() }
        guard let d else { problem = tr("Não foi possível preparar o projeto para gravar."); return }
        let u = url, when = p.modified; pendingChange = false
        if wait { let r = Backups.queue.sync { Result { try Backups.commit(d, u) } }; saved(r, when) }
        else { Backups.queue.async { let r = Result { try Backups.commit(d, u) }; DispatchQueue.main.async { MainActor.assumeIsolated { self.saved(r, when) } } } }
    }
    private func saved(_ r: Result<Void, Error>, _ when: Date) {
        switch r {
        case .success:
            lastSave = when; savedAt = when; if !pendingChange { saving = false }
            if unsaved { unsaved = false; problem = nil; if !closed { say(tr("O disco voltou. Projeto gravado.")) } }
            retryTask?.cancel(); retryTask = nil; noteRecent()
        case .failure:
            if !unsaved { unsaved = true; if !closed { problem = tr("Não consegui gravar o projeto no disco dele. Suas mudanças estão guardadas neste Mac, e eu gravo lá assim que o disco voltar. Pode continuar.") } }
            guard !closed, retryTask == nil else { return }
            retryTask = Task { while !Task.isCancelled, unsaved, !closed { try? await Task.sleep(for: .seconds(4)); if !Task.isCancelled, unsaved, !closed { write(wait: false) } } }
        }
    }
    /// Encerra o projeto. Depois disto nenhuma tarefa atrasada pode gravar por cima do arquivo.
    func shut() { guard !closed else { return }; saveNow(); closed = true; cancelTask = true; saveTask?.cancel(); retryTask?.cancel(); messageTask?.cancel(); snapTask?.cancel() }
    var exporting: Bool { exportFlag != nil }

    private func noteRecent() {
        let cover = project.spreads.lazy.flatMap(\.items).compactMap { self.photoMap[$0.photoID] }.first { $0.phrase == nil }?.path ?? shots.first?.path
        Recents.shared.put(Recent(path: url.path, name: project.name, photos: shots.count, used: usedShots, spreads: project.spreads.count, modified: lastSave ?? project.modified, exported: project.exported, cover: cover))
    }

    func say(_ s: String) {
        withAnimation(Motion.open) { message = s }
        messageTask?.cancel()
        messageTask = Task { try? await Task.sleep(for: .seconds(3)); if !Task.isCancelled { withAnimation(Motion.close) { message = nil } } }
    }

    // MARK: Consultas

    var spec: AlbumSpec { project.spec }
    /// Só as fotos, sem as frases.
    var shots: [Photo] { project.photos.filter { $0.phrase == nil } }
    var phrases: [Photo] { project.photos.filter { $0.phrase != nil } }
    var usedShots: Int { shots.filter { useCount[$0.id] != nil }.count }
    var spreads: [Spread] { project.spreads }
    var current: Spread? { project.spreads.indices.contains(active) ? project.spreads[active] : nil }
    func photos(_ s: Spread) -> [Photo] { s.items.compactMap { photoMap[$0.photoID] } }
    func locate(_ item: UUID) -> (Int, Int)? {
        for (i, s) in project.spreads.enumerated() { if let k = s.items.firstIndex(where: { $0.id == item }) { return (i, k) } }
        return nil
    }
    var selectedItem: Item? { selection.count == 1 ? selection.first.flatMap(locate).map { project.spreads[$0.0].items[$0.1] } : nil }

    /// A lâmina como deve aparecer, já com o layout que está sob o mouse na biblioteca.
    func shown(_ i: Int) -> Spread {
        var s = project.spreads[i]
        if i == active, let l = preview { Editor.apply(l, &s) }
        return s
    }

    /// Quanto a foto está ampliada, em porcentagem do tamanho real dela.
    func enlargement(_ it: Item) -> Double {
        guard let p = photoMap[it.photoID], p.phrase == nil else { return 0 }
        let f = PhotoFit(frame: it.rect.size, aspect: p.aspect, crop: it.crop, subject: p.subject)
        return Double(f.size.width * CGFloat(spec.pixelHeight)) / Double(max(p.width, 1)) * 100
    }

    var filtered: [Photo] {
        var l = sorted
        switch useFilter { case .todas: break; case .livres: l = l.filter { useCount[$0.id] == nil }; case .usadas: l = l.filter { useCount[$0.id] != nil } }
        if !starFilter.isEmpty { l = l.filter { starFilter.contains($0.stars) } }
        if !labelFilter.isEmpty { l = l.filter { labelFilter.contains($0.label ?? "") } }
        if !folderFilter.isEmpty { l = l.filter { folderFilter.contains($0.folder) } }
        return l
    }
    /// A ordem só é refeita quando as fotos ou o critério mudam.
    private var sorted: [Photo] {
        let all = project.photos, by = sort
        if let m = orderMemo, m.0 == by, m.1 == version, m.2.count <= all.count { return m.2 }
        let r = ordered(all.filter { $0.phrase == nil }); orderMemo = (by, version, r); return r
    }
    func ordered(_ l: [Photo]) -> [Photo] {
        l.sorted { a, b in
            if sort == .hora, let x = a.date, let y = b.date, x != y { return x < y }
            if sort == .hora, (a.date == nil) != (b.date == nil) { return a.date != nil }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
    }

    // MARK: Lâminas

    func go(_ i: Int, animate: Bool = true) {
        let n = min(max(i, 0), mode == .ver ? max(0, project.spreads.count - 1) : project.spreads.count)
        withAnimation(animate ? Motion.open : nil) { active = n; scroll = CGFloat(n); timelineScroll = 0; preview = nil; panning = nil }
        if libraryOpen, !project.spreads.indices.contains(n) { closeLibrary() }
    }
    func enter(_ m: Mode) {
        withAnimation(Motion.open) {
            if m == .ver { selection = []; textSelection = nil; if active >= project.spreads.count { active = max(0, project.spreads.count - 1); scroll = CGFloat(active) } }
            mode = m; libraryOpen = false; preview = nil; panning = nil
        }
    }
    /// As fotos de uma lâmina, com o ajuste de tom de cada uma.
    func pictures(_ i: Int) -> [(String, Tone?)] {
        guard project.spreads.indices.contains(i) else { return [] }
        let s = project.spreads[i]
        return s.items.compactMap { x in photoMap[x.photoID].flatMap { $0.phrase == nil ? ($0.path, x.tone) : nil } } + [s.backgroundPhoto].compactMap { $0.flatMap { photoMap[$0] } }.map { ($0.path, nil) }
    }
    /// Rolagem com o mouse ou trackpad: anda livre e depois encaixa na lâmina mais próxima.
    func wheel(_ d: CGFloat) {
        scroll = min(max(scroll + d, -0.3), CGFloat(project.spreads.count) + 0.3)
        let n = min(max(Int(scroll.rounded()), 0), project.spreads.count)
        if n != active { withAnimation(Motion.open) { active = n; timelineScroll = 0 }; panning = nil }
        snapTask?.cancel()
        snapTask = Task { try? await Task.sleep(for: .milliseconds(110)); if !Task.isCancelled { withAnimation(Motion.open) { scroll = CGFloat(active) } } }
    }

    static func apply(_ l: PageLayout, _ s: inout Spread) {
        guard l.rects.count == s.items.count else { return }
        if let o = l.order { guard o.sorted() == Array(s.items.indices) else { return }; s.items = o.map { s.items[$0] } }
        for i in s.items.indices { s.items[i].rect = l.rects[i] }
        s.layoutID = l.id.hasPrefix("O") ? String(l.id.drop { $0 != "|" }.dropFirst()) : l.id
    }

    private func cacheKey(_ p: [Photo], _ s: Spread, _ spec: AlbumSpec) -> String {
        "\(spec.W)|\(s.gapPt ?? spec.gapPt)|\(spec.allowCross)|\(spec.filter)|" + p.map { $0.phrase == nil ? "\($0.width)x\($0.height)" : "f" }.joined(separator: ",")
    }
    func layouts(_ s: Spread, spec: AlbumSpec? = nil, map: [UUID: Photo]? = nil) -> [PageLayout] {
        let sp = spec ?? project.spec, m = map ?? photoMap, p = s.items.compactMap { m[$0.photoID] }
        guard p.count == s.items.count, !p.isEmpty, p.count <= LayoutEngine.maxPhotos else { return [] }
        let k = cacheKey(p, s, sp)
        let base: [PageLayout]
        if let c = layoutCache[k] { base = c } else {
            if layoutCache.count > 300 { layoutCache = [:] }
            base = LayoutEngine(spec: sp, gapPt: s.gapPt).layouts(for: p); layoutCache[k] = base
        }
        let q = Shelf.seq(p), mine = Shelf.shared.matching(p, sp.W)
        if mine.isEmpty, Shelf.shared.data.rejected.isEmpty { return base }
        let taken = Set(mine.map { LayoutEngine.signature($0.rects) })
        return mine + base.filter { !Shelf.shared.isRejected(Shelf.key($0.rects, q, sp.W)) && !taken.contains(LayoutEngine.signature($0.rects)) }
    }
    func otherOrders(_ s: Spread) -> [PageLayout] {
        let p = photos(s)
        guard p.count == s.items.count, p.count <= LayoutEngine.maxPhotos else { return [] }
        let k = "ordem|" + cacheKey(p, s, spec)
        if let c = layoutCache[k] { return c }
        let r = LayoutEngine(spec: spec, gapPt: s.gapPt).reordered(for: p); layoutCache[k] = r; return r
    }
    var libraryKeep: [PageLayout] { current.map { layouts($0) } ?? [] }
    var libraryReorder: [PageLayout] { Prefs.shared.showReorder ? current.map { otherOrders($0) } ?? [] : [] }

    /// Escolhe um layout pronto, evitando repetir o das lâminas vizinhas.
    private func relayout(_ p: inout Project, _ i: Int) {
        guard p.spreads.indices.contains(i) else { return }
        guard !p.spreads[i].items.isEmpty else { p.spreads[i].layoutID = nil; return }
        // As fotos novas ainda podem não estar no mapa.
        let m = p.spreads[i].items.allSatisfy { photoMap[$0.photoID] != nil } ? photoMap : photoMap.merging(p.photos.map { ($0.id, $0) }) { a, _ in a }
        let l = layouts(p.spreads[i], spec: p.spec, map: m)
        let near = Set([i - 2, i - 1, i + 1].filter { p.spreads.indices.contains($0) }.compactMap { p.spreads[$0].layoutID })
        if let c = l.prefix(8).first(where: { !near.contains($0.id) }) ?? l.first { Editor.apply(c, &p.spreads[i]) }
    }

    func step(_ d: Int) {
        guard let s = current else { return }
        let l = layouts(s)
        guard !l.isEmpty else { return }
        let sig = LayoutEngine.signature(s.items.map(\.rect))
        let k = l.firstIndex { LayoutEngine.signature($0.rects) == sig }
        let n = k.map { ($0 + d + l.count) % l.count } ?? (d > 0 ? 0 : l.count - 1)
        edit { Editor.apply(l[n], &$0.spreads[self.active]) }
        say(tr("Layout \(n + 1) de \(l.count)"))
    }

    func stepPage(_ side: Side, _ d: Int) {
        guard let s = current, !s.items.isEmpty else { return }
        let f = spec.W / 2
        guard !s.items.contains(where: { $0.rect.minX < f - 0.01 && $0.rect.maxX > f + 0.01 }) else { say(tr("Este layout passa pela dobra. Escolha um com páginas separadas.")); return }
        let idx = s.items.indices.filter { (s.items[$0].rect.midX < f) == (side == .left) }
        let p = idx.compactMap { photoMap[s.items[$0].photoID] }
        guard !p.isEmpty, p.count == idx.count else { say(tr("Esta página está vazia.")); return }
        let l = LayoutEngine(spec: spec, gapPt: s.gapPt).pageLayouts(for: p, side: side)
        guard !l.isEmpty else { return }
        let sig = LayoutEngine.signature(idx.map { s.items[$0].rect })
        let n = l.firstIndex { LayoutEngine.signature($0.rects) == sig }.map { ($0 + d + l.count) % l.count } ?? 0
        edit { p in
            for (k, i) in idx.enumerated() { p.spreads[self.active].items[i].rect = l[n].rects[k] }
            p.spreads[self.active].layoutID = "pagina"
        }
        say(tr("Página \(side == .left ? tr("esquerda") : tr("direita")): \(n + 1) de \(l.count)"))
    }

    func choose(_ l: PageLayout) {
        guard let s = current, l.rects.count == s.items.count else { preview = nil; return }
        let q = Shelf.seq(l.order.map { o in o.compactMap { photoMap[s.items[$0].photoID] } } ?? photos(s))
        Shelf.shared.used(Shelf.key(l.rects, q, spec.W))
        // A lâmina já mostra este layout; só confirma.
        edit { Editor.apply(l, &$0.spreads[self.active]) }
        preview = nil
    }
    func openLibrary() { guard current?.items.isEmpty == false else { say(tr("Coloque fotos na lâmina para ver os layouts.")); return }; withAnimation(Motion.open) { libraryOpen = true; panning = nil } }
    func closeLibrary() { withAnimation(Motion.close) { libraryOpen = false; preview = nil } }

    /// Borda padrão do álbum. Muda também as fotos que seguiam o padrão anterior.
    func setBorder(_ pt: CGFloat? = nil, hex: Int? = nil) {
        let old = spec.imageBorderPt ?? 0, oldHex = spec.imageBorderHex ?? 0
        edit("bordaA", animation: nil) { p in
            if let pt { p.spec.imageBorderPt = pt }; if let hex { p.spec.imageBorderHex = hex }
            for i in p.spreads.indices { for k in p.spreads[i].items.indices where self.photoMap[p.spreads[i].items[k].photoID]?.phrase == nil && p.spreads[i].items[k].borderPt == old && (old == 0 || p.spreads[i].items[k].borderHex == oldHex) {
                p.spreads[i].items[k].borderPt = p.spec.imageBorderPt ?? 0; p.spreads[i].items[k].borderHex = p.spec.imageBorderHex ?? 0
            } }
        }
    }

    /// Ao soltar o controle, o espaço novo vale também para as lâminas que não estavam na tela.
    func finishGap() { setGap(spec.gapPt, album: true, all: true) }
    func setGap(_ pt: CGFloat, album: Bool, all: Bool = false) {
        edit("gap", animation: nil) { p in
            if album { p.spec.gapPt = pt }
            let which = album ? p.spreads.indices.filter { all || abs($0 - self.active) < 3 } : [self.active]
            for i in which where p.spreads.indices.contains(i) {
                if album { if p.spreads[i].gapPt != nil { continue } } else { p.spreads[i].gapPt = pt }
                guard let id = p.spreads[i].layoutID else { continue }
                if let l = LayoutEngine(spec: p.spec, gapPt: p.spreads[i].gapPt).layouts(for: self.photos(p.spreads[i]), only: id).first { Editor.apply(l, &p.spreads[i]) }
            }
        }
    }

    // MARK: Pôr, tirar e mover fotos

    /// Um item novo já nasce com a borda padrão do álbum.
    private func fresh(_ id: UUID) -> Item {
        var i = Item(photoID: id)
        if photoMap[id]?.phrase == nil { i.borderPt = spec.imageBorderPt ?? 0; i.borderHex = spec.imageBorderHex ?? 0 }
        return i
    }
    /// Respeita a preferência de não repetir fotos.
    private func allowed(_ ids: [UUID]) -> [UUID] {
        guard !Prefs.shared.reuse else { return ids }
        let r = ids.filter { useCount[$0] == nil || photoMap[$0]?.phrase != nil }
        if r.count < ids.count { say(r.isEmpty ? tr("Esta foto já está no álbum.") : tr("\(ids.count - r.count) já estavam no álbum e ficaram de fora.")) }
        return r
    }

    private func room(_ i: Int, _ n: Int) -> Bool {
        let c = project.spreads.indices.contains(i) ? project.spreads[i].items.count : 0
        if c + n > LayoutEngine.maxPhotos { say(tr("Cabem até \(LayoutEngine.maxPhotos) fotos por lâmina.")); return false }
        return true
    }

    func newSpread(at i: Int, photos all: [UUID]) {
        let ids = allowed(all)
        guard !ids.isEmpty, room(-1, ids.count) else { return }
        edit { p in
            var s = Spread(); s.items = ids.map { self.fresh($0) }
            p.spreads.insert(s, at: min(i, p.spreads.count)); self.relayout(&p, min(i, p.spreads.count - 1))
        }
        picked = []; if Prefs.shared.goToNew || i <= active || spreads.count == 1 { go(Prefs.shared.goToNew || spreads.count == 1 ? i : active + 1) }
    }
    func add(_ all: [UUID], to i: Int, at k: Int? = nil) {
        guard project.spreads.indices.contains(i) else { newSpread(at: i, photos: all); return }
        let ids = allowed(all)
        guard !ids.isEmpty, room(i, ids.count) else { return }
        edit { p in
            p.spreads[i].items.insert(contentsOf: ids.map { self.fresh($0) }, at: min(k ?? .max, p.spreads[i].items.count)); self.relayout(&p, i)
        }
        picked = []; if i != active { go(i) }
    }
    func replace(_ item: UUID, with photo: UUID) {
        guard let (i, k) = locate(item), !allowed([photo]).isEmpty else { return }
        edit { p in let n = self.fresh(photo); p.spreads[i].items[k].photoID = photo; p.spreads[i].items[k].crop = Crop(); p.spreads[i].items[k].tone = nil; p.spreads[i].items[k].borderPt = n.borderPt }
        picked = []
    }
    func swap(_ a: UUID, _ b: UUID) {
        guard a != b, let (i, k) = locate(a), let (j, m) = locate(b) else { return }
        edit { p in
            // As fotos trocam de lugar; os quadros ficam onde estão.
            var x = p.spreads[i].items[k], y = p.spreads[j].items[m]
            (x.rect, y.rect) = (y.rect, x.rect); x.crop = Crop(); y.crop = Crop()
            p.spreads[i].items[k] = y; p.spreads[j].items[m] = x
        }
    }
    /// Leva fotos que já estão no álbum para a posição `k` da lâmina `i`.
    func move(_ items: [UUID], to i: Int, at k: Int?) {
        let moving = project.spreads.flatMap(\.items).filter { items.contains($0.id) }
        guard !moving.isEmpty, project.spreads.indices.contains(i) else { return }
        let from = Set(items.compactMap { locate($0)?.0 })
        guard from == [i] || room(i, moving.filter { m in !project.spreads[i].items.contains { $0.id == m.id } }.count) else { return }
        let target = project.spreads[i].id
        edit { p in
            let before = p.spreads[i], q = Shelf.seq(before.items.compactMap { self.photoMap[$0.photoID] })
            let at = k.map { k in k - before.items.prefix(k).filter { items.contains($0.id) }.count }
            for n in p.spreads.indices { p.spreads[n].items.removeAll { items.contains($0.id) } }
            p.spreads[i].items.insert(contentsOf: moving.map { var m = $0; m.crop.cx = nil; m.crop.cy = nil; return m }, at: min(at ?? .max, p.spreads[i].items.count))
            if from == [i], Shelf.seq(p.spreads[i].items.compactMap { self.photoMap[$0.photoID] }) == q {
                for n in p.spreads[i].items.indices { p.spreads[i].items[n].rect = before.items[n].rect }
            } else { self.relayout(&p, i) }
            for n in from where n != i { self.relayout(&p, n) }
            p.spreads.removeAll { $0.items.isEmpty && $0.texts.isEmpty && $0.id != target && $0.backgroundPhoto == nil }
        }
        if let n = project.spreads.firstIndex(where: { $0.id == target }) { go(n) }
    }
    func moveToNew(_ items: [UUID], at i: Int) {
        let moving = project.spreads.flatMap(\.items).filter { items.contains($0.id) }
        guard !moving.isEmpty else { return }
        let from = Set(items.compactMap { locate($0)?.0 }).map { project.spreads[$0].id }
        var s = Spread(); s.items = moving; let id = s.id
        edit { p in
            for n in p.spreads.indices { p.spreads[n].items.removeAll { items.contains($0.id) } }
            p.spreads.insert(s, at: min(i, p.spreads.count))
            for (n, x) in p.spreads.enumerated() where from.contains(x.id) || x.id == id { self.relayout(&p, n) }
            p.spreads.removeAll { $0.items.isEmpty && $0.texts.isEmpty && $0.backgroundPhoto == nil }
        }
        if let n = project.spreads.firstIndex(where: { $0.id == id }) { go(n) }
    }
    func remove(_ items: Set<UUID>) {
        guard !items.isEmpty else { return }
        edit { p in
            for i in p.spreads.indices where p.spreads[i].items.contains(where: { items.contains($0.id) }) {
                p.spreads[i].items.removeAll { items.contains($0.id) }
                if self.mode != .editar { self.relayout(&p, i) }
            }
        }
        selection = []
    }
    func setBackground(_ photo: UUID?, _ i: Int) {
        guard project.spreads.indices.contains(i), photo == nil || photoMap[photo!]?.phrase == nil else { return }
        edit { p in p.spreads[i].backgroundPhoto = photo; p.spreads[i].backgroundOpacity = 1 }
        picked = []
    }
    func removeSpread(_ i: Int) { edit(animation: Motion.open) { p in if p.spreads.indices.contains(i) { p.spreads.remove(at: i) } }; go(min(active, max(0, project.spreads.count - 1))) }
    func moveSpread(_ from: Int, to: Int) {
        guard from != to, project.spreads.indices.contains(from) else { return }
        edit(animation: Motion.open) { p in let s = p.spreads.remove(at: from); p.spreads.insert(s, at: min(max(to, 0), p.spreads.count)) }
        go(min(max(to, 0), project.spreads.count - 1))
    }
    func duplicate(_ i: Int) {
        guard project.spreads.indices.contains(i) else { return }
        edit(animation: Motion.open) { p in
            var s = p.spreads[i]; s.id = UUID(); for k in s.items.indices { s.items[k].id = UUID() }; for k in s.texts.indices { s.texts[k].id = UUID() }
            p.spreads.insert(s, at: i + 1)
        }
        go(i + 1)
    }
    /// Tira tudo da lâmina atual. As fotos continuam na galeria.
    func clearSpread() {
        guard let s = current, !s.items.isEmpty || !s.texts.isEmpty || s.backgroundPhoto != nil else { return }
        edit { p in p.spreads[self.active].items = []; p.spreads[self.active].texts = []; p.spreads[self.active].backgroundPhoto = nil; p.spreads[self.active].layoutID = nil }
        selection = []; textSelection = nil; say(tr("Lâmina \(active + 1) limpa. ⌘Z desfaz."))
    }
    /// Recomeça o álbum: tira todas as lâminas, e as fotos ficam na galeria. Antes, guarda uma versão.
    func clearAlbum() {
        guard !project.spreads.isEmpty else { return }
        keepVersion(); if libraryOpen { closeLibrary() }
        let n = project.spreads.count; edit(animation: Motion.open) { $0.spreads = [] }
        selection = []; textSelection = nil; panning = nil; go(0); say(tr("\(n) \(n == 1 ? tr("lâmina limpa") : tr("lâminas limpas")). ⌘Z desfaz."))
    }
    private func keepVersion() { var p = project; p.modified = Date(); if let d = try? p.data() { let u = url; Backups.queue.sync { Backups.keep(d, u, every: 0) } } }
    /// Volta a montagem a uma versão antiga. O estado de agora vira uma versão, e ⌘Z também desfaz.
    func goBack(to v: Project) {
        keepVersion(); if libraryOpen { closeLibrary() }
        edit { p in
            p.spreads = v.spreads; p.spec = v.spec
            // Fotos importadas depois continuam no projeto, e o endereço que vale é o de agora.
            let have = Set(p.photos.filter { $0.phrase == nil }.map(\.id)), old = Dictionary(v.photos.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            p.photos = p.photos.map { $0.phrase != nil ? old[$0.id] ?? $0 : $0 } + v.photos.filter { x in !have.contains(x.id) && !p.photos.contains { $0.id == x.id } }
        }
        layoutCache = [:]; selection = []; go(min(active, max(0, project.spreads.count - 1))); say(tr("Versão recuperada. ⌘Z volta ao que estava."))
    }
    func toggleBrowser() { withAnimation(Motion.open) { showBrowser.toggle() } }
    func toggleInspector() { withAnimation(Motion.open) { showInspector.toggle() } }
    func toggleTimeline() { withAnimation(Motion.open) { showTimeline.toggle() } }
    func blankSpread(at i: Int) { edit(animation: Motion.open) { $0.spreads.insert(Spread(), at: min(i, $0.spreads.count)) }; go(i) }

    /// Corta a lâmina `i` antes da foto `k`.
    func cut(_ i: Int, before k: Int) {
        guard project.spreads.indices.contains(i), k > 0, k < project.spreads[i].items.count else { return }
        edit { p in
            var b = Spread(); b.items = Array(p.spreads[i].items[k...]); b.gapPt = p.spreads[i].gapPt; b.backgroundHex = p.spreads[i].backgroundHex
            p.spreads[i].items.removeSubrange(k...); p.spreads.insert(b, at: i + 1); self.relayout(&p, i); self.relayout(&p, i + 1)
        }
        go(i + 1)
    }
    /// Apaga o corte entre a lâmina `i` e a seguinte.
    func join(_ i: Int) {
        guard project.spreads.indices.contains(i + 1), room(i, project.spreads[i + 1].items.count) else { return }
        edit { p in
            let b = p.spreads.remove(at: i + 1)
            p.spreads[i].items += b.items; p.spreads[i].texts += b.texts; if p.spreads[i].backgroundPhoto == nil { p.spreads[i].backgroundPhoto = b.backgroundPhoto }
            self.relayout(&p, i)
        }
        go(i)
    }

    // MARK: Montagem automática

    /// Olha as fotos e devolve os momentos. `progress` vai de 0 a 1.
    func chapters(_ ids: [UUID], byMoment: Bool, progress: @escaping (Double) -> Void) async -> ([Chapter], [UUID: Look]) {
        let p = ordered(ids.compactMap { photoMap[$0] }); var looks: [UUID: Look] = [:], done = 0
        await withTaskGroup(of: (UUID, Look?).self) { g in
            for x in p { g.addTask { (x.id, await LookStore.look(x)) } }
            for await (i, l) in g { looks[i] = l; done += 1; if done % 4 == 0 || done == p.count { progress(Double(done) / Double(max(p.count, 1))) } }
        }
        let byTime = sort == .hora, l = looks
        return (await Task.detached { byMoment ? Moments.chapters(p, looks: l, byTime: byTime) : p.isEmpty ? [] : [Chapter(moment: nil, photos: p)] }.value, looks)
    }
    func assemble(_ c: [Chapter], looks: [UUID: Look], counts: [Int], replace: Bool) {
        let g = Moments.fill(c, looks: looks, counts: counts).flatMap(\.groups)
        guard !g.isEmpty, !closed else { return }
        let start = replace ? 0 : project.spreads.count
        edit { p in
            if replace { p.spreads = [] }
            for x in g { var s = Spread(); s.items = x.map { self.fresh($0.id) }; p.spreads.append(s); self.relayout(&p, p.spreads.count - 1) }
        }
        picked = []; go(start); say(tr("\(g.count) lâminas montadas. ⌘Z desfaz."))
    }

    // MARK: Frases

    @discardableResult func addPhrase(_ m: Phrase.Model) -> UUID {
        var f = Phrase.make(m); if m == .abertura || m == .monograma { fill(&f, m) }
        let n = Photo(phrase: f); edit { $0.photos.append(n) }; phraseID = n.id; return n.id
    }
    enum PhrasePlace { case here, newSpread, start }
    /// Clicar num modelo já coloca a frase na lâmina, no espaço de uma foto. Um só desfazer tira tudo.
    func placePhrase(_ m: Phrase.Model, _ where_: PhrasePlace = .here) {
        var f = Phrase.make(m); if m == .abertura || m == .monograma { fill(&f, m) }
        put(Photo(phrase: f), new: true, where_)
    }
    /// Põe no álbum uma frase que já existe.
    func placePhrase(_ id: UUID, _ where_: PhrasePlace = .here) { if let p = photoMap[id], p.phrase != nil { put(p, new: false, where_) } }
    private func put(_ n: Photo, new: Bool, _ place: PhrasePlace) {
        var place = place, at = min(active, project.spreads.count)
        if place == .here, !project.spreads.indices.contains(at) { place = .newSpread }
        else if place == .here, project.spreads[at].items.count >= LayoutEngine.maxPhotos { place = .newSpread; say(tr("Esta lâmina está cheia. A frase foi para uma lâmina nova.")) }
        let it = Item(photoID: n.id), free = mode == .editar && place == .here
        edit { p in
            if new { p.photos.append(n) }
            if place == .here {
                if free { var x = it; x.rect = CGRect(x: p.spec.W / 4 - 0.25, y: 0.3, width: 0.5, height: 0.4); p.spreads[at].items.append(x); p.spreads[at].layoutID = nil }
                else { p.spreads[at].items.insert(it, at: 0); self.relayout(&p, at) }
            } else {
                at = place == .start ? 0 : min(at + 1, p.spreads.count)
                var s = Spread(); s.items = [it]; p.spreads.insert(s, at: at); self.relayout(&p, at)
            }
        }
        picked = []; go(at); withAnimation(Motion.hover) { phraseID = n.id; textSelection = nil; selection = [it.id] }
    }
    /// Leva até a lâmina onde a frase está.
    func showPhrase(_ id: UUID) {
        guard let i = project.spreads.firstIndex(where: { $0.items.contains { $0.photoID == id } }), let k = project.spreads[i].items.first(where: { $0.photoID == id }) else { return }
        if i != active { go(i) }; withAnimation(Motion.hover) { phraseID = id; textSelection = nil; selection = [k.id] }
    }
    /// Aproveita o nome do projeto e a data das fotos.
    private func fill(_ f: inout Phrase, _ m: Phrase.Model) {
        let n = project.name
        if m == .abertura { f.text = n } else { let i = n.split(whereSeparator: { "&+".contains($0) }).compactMap { $0.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } }; if i.count == 2 { f.text = i.joined(separator: " & ") } }
        let dates = shots.compactMap(\.date).sorted()
        if !dates.isEmpty { let d = dates[dates.count / 2]; f.small = m == .abertura ? d.formatted(.dateTime.day().month(.wide).year().locale(Language.locale)) : d.formatted(.dateTime.year()) }
    }
    func updatePhrase(_ id: UUID, key: String? = nil, _ f: (inout Phrase) -> Void) {
        guard let k = project.photos.firstIndex(where: { $0.id == id }), var q = project.photos[k].phrase else { return }
        f(&q); edit(key.map { $0 + id.uuidString }, animation: nil) { $0.photos[k].phrase = q }
    }
    func editPhrase(_ id: UUID) { withAnimation(Motion.open) { tab = .frases; phraseID = id; showBrowser = true; showInspector = true } }
    func duplicatePhrase(_ id: UUID) { guard let q = photoMap[id]?.phrase else { return }; let n = Photo(phrase: q); edit { $0.photos.append(n) }; phraseID = n.id }

    func updateItem(_ id: UUID, key: String? = nil, animation: Animation? = nil, _ f: (inout Item) -> Void) {
        guard let (i, k) = locate(id) else { return }
        edit(key.map { $0 + id.uuidString }, animation: animation) { f(&$0.spreads[i].items[k]) }
    }

    // MARK: Edição livre

    /// Muda a posição de vários quadros de uma vez, à mão.
    func setRects(_ r: [UUID: CGRect], key: String) {
        guard project.spreads.indices.contains(active) else { return }
        edit(key, animation: nil) { p in
            for k in p.spreads[self.active].items.indices { if let n = r[p.spreads[self.active].items[k].id] { p.spreads[self.active].items[k].rect = n } }
            for k in p.spreads[self.active].texts.indices { if let n = r[p.spreads[self.active].texts[k].id] { p.spreads[self.active].texts[k].rect = n } }
            p.spreads[self.active].layoutID = nil
        }
    }
    func addText() {
        guard project.spreads.indices.contains(active) else { return }
        let t = TextItem(rect: CGRect(x: spec.W / 2 - 0.35, y: 0.46, width: 0.7, height: 0.08))
        edit { $0.spreads[self.active].texts.append(t) }; selection = []; textSelection = t.id
    }
    func updateText(_ id: UUID, key: String? = nil, _ f: (inout TextItem) -> Void) {
        guard let k = current?.texts.firstIndex(where: { $0.id == id }) else { return }
        edit(key.map { $0 + id.uuidString }, animation: nil) { f(&$0.spreads[self.active].texts[k]) }
    }
    func removeText(_ id: UUID) { edit { p in for i in p.spreads.indices { p.spreads[i].texts.removeAll { $0.id == id } } }; textSelection = nil }
    func arrange(front: Bool) {
        guard let s = current, let id = selection.first, let k = s.items.firstIndex(where: { $0.id == id }) else { return }
        edit { p in let x = p.spreads[self.active].items.remove(at: k); p.spreads[self.active].items.insert(x, at: front ? p.spreads[self.active].items.count : 0); p.spreads[self.active].layoutID = nil }
    }
    func dropFree(_ ids: [UUID], at c: CGPoint) {
        guard project.spreads.indices.contains(active), room(active, ids.count) else { return }
        edit { p in
            for (n, id) in ids.enumerated() {
                guard let ph = self.photoMap[id] else { continue }
                var it = self.fresh(id); let h = min(0.4, 0.6 / ph.aspect), w = h * ph.aspect, d = CGFloat(n) * 0.03
                it.rect = CGRect(x: c.x - w / 2 + d, y: c.y - h / 2 + d, width: w, height: h)
                p.spreads[self.active].items.append(it)
            }
            p.spreads[self.active].layoutID = nil
        }
        picked = []
    }
    func saveLayout() {
        guard let s = current, !s.items.isEmpty else { return }
        say(Shelf.shared.addOwn(s.items.map(\.rect), Shelf.seq(photos(s)), spec.W) ? tr("Layout salvo. Ele aparece primeiro na biblioteca, com as mesmas orientações.") : tr("Você já tem este layout."))
    }

    // MARK: Fotos do projeto

    func addFiles(_ urls: [URL]) {
        guard task == nil else { say(tr("Espere a tarefa atual terminar.")); return }
        let have = Set(project.photos.map(\.path))
        task = TaskState(title: tr("Importando"), done: 0, total: 0); cancelTask = false
        Task {
            let files = await Task.detached { Reader.collect(urls) }.value.filter { !have.contains($0.path) }
            guard !closed else { return }
            guard !files.isEmpty else { task = nil; say(tr("Nenhuma foto nova. O app abre JPG, PNG, TIFF, HEIC e PSD.")); return }
            task?.total = files.count
            var bad = 0, noProfile = 0, first = true, k = 0
            while k < files.count, !cancelTask {
                let part = Array(files[k..<min(k + 24, files.count)])
                let got: [Photo?] = await withTaskGroup(of: (Int, Photo?).self) { g in
                    for (i, u) in part.enumerated() { g.addTask { (i, Reader.photo(u)) } }
                    var r = [Photo?](repeating: nil, count: part.count); for await (i, p) in g { r[i] = p }; return r
                }
                guard !closed else { return }
                let ok = got.compactMap { $0 }; bad += got.count - ok.count; noProfile += ok.filter { !$0.hasProfile }.count
                edit("import", animation: first ? Motion.open : nil) { $0.photos += ok }
                first = false; k += part.count; task?.done = k
            }
            endGesture(); task = nil
            var s = tr("\(num(k - bad)) fotos importadas.")
            if bad > 0 { s += tr(" \(bad) não puderam ser lidas.") }
            if noProfile > 0 { s += tr(" \(noProfile) sem perfil de cor: serão tratadas como sRGB.") }
            say(s); check(); await findSubjects()
        }
    }
    func pickFiles() {
        let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = true; p.allowsMultipleSelection = true; p.prompt = tr("Importar"); p.message = tr("Escolha fotos ou pastas. Os originais ficam onde estão.")
        if p.runModal() == .OK { addFiles(p.urls) }
    }
    func removePhotos(_ ids: Set<UUID>) {
        edit { p in
            p.photos.removeAll { ids.contains($0.id) }
            for i in p.spreads.indices {
                let n = p.spreads[i].items.count; p.spreads[i].items.removeAll { ids.contains($0.photoID) }
                if let b = p.spreads[i].backgroundPhoto, ids.contains(b) { p.spreads[i].backgroundPhoto = nil }
                if p.spreads[i].items.count != n { self.relayout(&p, i) }
            }
        }
        picked = []
    }
    var missing: [Photo] { shots.filter { lost.contains($0.id) } }

    /// Confere, sem travar a tela, se as fotos continuam no lugar e se alguma foi exportada de novo por outro programa.
    func check() {
        guard !checking, !closed else { return }
        checking = true
        let list = shots.map { ($0.id, $0.path, $0.width, $0.height) }, since = checkedAt; checkedAt = Date()
        Task {
            let (gone, changed, touched) = await Task.detached(priority: .utility) { () -> (Set<UUID>, [UUID: (Int, Int)], [String]) in
                var gone = Set<UUID>(), changed: [UUID: (Int, Int)] = [:], touched: [String] = []
                for (id, path, w, h) in list {
                    guard let a = try? FileManager.default.attributesOfItem(atPath: path) else { gone.insert(id); continue }
                    guard let t = a[.modificationDate] as? Date, t > since else { continue }
                    if since != .distantPast { touched.append(path) }
                    if let z = Reader.size(URL(fileURLWithPath: path)), z != (w, h) { changed[id] = z }
                }
                return (gone, changed, touched)
            }.value
            checking = false
            guard !closed else { return }
            let back = !lost.isEmpty && gone.count < lost.count
            if gone != lost { lost = gone }
            if !changed.isEmpty {
                for i in project.photos.indices { if let z = changed[project.photos[i].id] { (project.photos[i].width, project.photos[i].height) = z; project.photos[i].subject = nil; touched_(project.photos[i].path) } }
                layoutCache = [:]; refreshMaps(); save(); say(tr("\(changed.count) \(changed.count == 1 ? tr("foto mudou") : tr("fotos mudaram")) de tamanho e \(changed.count == 1 ? tr("foi atualizada") : tr("foram atualizadas"))."))
            }
            touched.forEach(touched_)
            if back || !touched.isEmpty || !changed.isEmpty { Disk.shared.tick += 1 }
            if back || !changed.isEmpty { await findSubjects() }
        }
    }
    private func touched_(_ path: String) { ImageLoader.shared.forget(path) }
    /// Procura pelo nome, dentro da pasta escolhida, as fotos que mudaram de lugar.
    func relink(_ dir: URL) {
        let lost = missing
        Task {
            let files = await Task.detached { Reader.collect([dir]) }.value
            guard !closed else { return }
            let by = Dictionary(grouping: files, by: { $0.lastPathComponent.lowercased() })
            var n = 0
            // Com nomes repetidos, vale a foto que está numa pasta de mesmo nome.
            for p in lost { if let c = by[p.url.lastPathComponent.lowercased()], let u = c.first(where: { $0.deletingLastPathComponent().lastPathComponent == p.folder }) ?? c.first, let i = project.photos.firstIndex(where: { $0.id == p.id }) { ImageLoader.shared.forget(u.path); project.photos[i].path = u.path; n += 1 } }
            refreshMaps(); save(); say(n == lost.count ? tr("Todas as fotos foram encontradas.") : tr("\(n) de \(lost.count) fotos encontradas.")); Disk.shared.tick += 1; checkedAt = .distantPast; check()
        }
    }

    /// Procura o assunto das fotos aos poucos, para o enquadramento automático.
    private func findSubjects() async {
        while true {
            let todo = Array(shots.filter { $0.subject == nil && !lost.contains($0.id) }.prefix(12))
            guard !todo.isEmpty, !closed else { return }
            var r: [UUID: CGRect] = [:]
            await withTaskGroup(of: (UUID, CGRect?).self) { g in
                for p in todo { g.addTask { (p.id, await LookStore.look(p)?.subject) } }
                // Sem assunto claro, o meio da foto. Se o disco caiu, fica para depois.
                for await (i, s) in g { r[i] = s ?? CGRect(x: 0.4, y: 0.4, width: 0.2, height: 0.2) }
            }
            guard !closed else { return }
            let away = todo.filter { !FileManager.default.fileExists(atPath: $0.path) }.map(\.id)
            if !away.isEmpty { away.forEach { r[$0] = nil }; lost.formUnion(away) }
            withAnimation(Motion.open) { for i in project.photos.indices { if let s = r[project.photos[i].id] { project.photos[i].subject = s } }; refreshMaps() }
            save()
        }
    }

    // MARK: Exportar

    func export(to parent: URL, options: ExportOptions, done: @escaping (URL) -> Void) {
        guard task == nil else { return }
        let p = project, dir = Exporter.freshFolder(in: parent, name: p.name + (options.proof ? tr(" - prova") : tr(" - impressão")))
        let total = options.only?.count ?? p.spreads.count
        task = TaskState(title: options.proof ? tr("Gerando prova") : tr("Exportando"), done: 0, total: total); cancelTask = false
        let stop = Flag(); exportFlag = stop
        Task {
            do {
                let out = try await Task.detached(priority: .userInitiated) {
                    try Exporter.run(p, to: dir, options: options) { d, _ in
                        Task { @MainActor in self.task?.done = d }
                        return !stop.on
                    }
                }.value
                task = nil; exportFlag = nil; guard !closed else { return }; if !options.proof { project.exported = Date() }; save()
                say("\(out.count == 1 ? tr("1 arquivo exportado e conferido") : tr("\(num(out.count)) arquivos exportados e conferidos"))."); done(dir)
            } catch is CancellationError {
                task = nil; exportFlag = nil; try? FileManager.default.removeItem(at: dir); say(tr("Exportação cancelada."))
            } catch {
                // Nada pela metade: a pasta nova é apagada, e o álbum continua como estava.
                task = nil; exportFlag = nil; try? FileManager.default.removeItem(at: dir)
                let c = (error as NSError).code
                problem = c == NSFileWriteOutOfSpaceError || c == Int(ENOSPC) ? tr("Não há espaço no disco para exportar.") : (error as? ExportError)?.errorDescription ?? tr("Não foi possível exportar para esta pasta. Confira se o disco está conectado e tem espaço.")
            }
        }
    }
    final class Flag: @unchecked Sendable { var on = false }
    @ObservationIgnored private var exportFlag: Flag?
    func cancel() { cancelTask = true; exportFlag?.on = true }
}
