#if ROTEIRO
import SwiftUI
import AppKit
import ComposeCore

/// Roteiro de teste: usa o app por dentro, com mouse e teclado simulados na própria janela, e fotografa cada passo.
@MainActor enum Script {
    static var win: NSWindow!
    static let out = URL(fileURLWithPath: ProcessInfo.processInfo.environment["COMPOSE_TESTE"]!).appendingPathComponent("telas")
    static func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
    static func log(_ s: String) { print(s); fflush(stdout) }
    static func image() -> NSBitmapImageRep? {
        guard let v = win.contentView, let r = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return nil }
        v.cacheDisplay(in: v.bounds, to: r); return r
    }
    static func snap(_ n: String) { if let d = image()?.representation(using: .jpeg, properties: [.compressionFactor: 0.85]) { try? d.write(to: out.appendingPathComponent(n + ".jpg")) } }
    static func mouse(_ t: NSEvent.EventType, _ p: CGPoint, _ c: Int = 1) {
        let h = win.contentView!.bounds.height
        if let e = NSEvent.mouseEvent(with: t, location: CGPoint(x: p.x, y: h - p.y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: win.windowNumber, context: nil, eventNumber: 0, clickCount: c, pressure: 1) { NSApp.sendEvent(e) }
    }
    /// Repete o que o gesto faz, com a mesma conta de posição. O mouse de verdade é conferido à parte.
    static func drag(_ e: Editor, photos: [UUID], items: [UUID] = [], to b: CGPoint, hold: String? = nil) async {
        let d = DragState.shared
        d.start(photos: photos, items: items, source: items.isEmpty ? .browser : .album); d.moved(CGPoint(x: b.x - 40, y: b.y), e); d.moved(b, e)
        await wait(0.2); if let hold { snap(hold) }; d.drop(e); await wait(0.3)
    }
    static func key(_ code: UInt16, _ s: String = "", _ f: NSEvent.ModifierFlags = []) async {
        if let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: f, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: win.windowNumber, context: nil, characters: s, charactersIgnoringModifiers: s, isARepeat: false, keyCode: code) { NSApp.sendEvent(e) }
        await wait(0.4)
    }
    static var bad = 0
    static func check(_ s: String, _ ok: Bool) { if !ok { bad += 1 }; log((ok ? "ok    " : "FALHA ") + s) }

    static func run() async {
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        for _ in 0..<40 { await wait(0.25); if let w = NSApp.windows.first(where: { $0.contentView != nil && $0.frame.width > 600 }) { win = w; break } }
        guard win != nil else { log("FALHA sem janela"); exit(1) }
        win.setContentSize(NSSize(width: 1560, height: 980)); await wait(0.6)
        let m = AppModel.shared, base = out.deletingLastPathComponent(), what = ProcessInfo.processInfo.environment["COMPOSE_PROVA"] ?? ""
        if what.isEmpty { m.splash = false; await wait(0.2); m.splash = true; var f: [NSBitmapImageRep] = []; let t = Date(); while Date().timeIntervalSince(t) < 1.25 { if let i = image() { f.append(i) }; await wait(0.06) }; sheet(f, "00-abertura", CGRect(origin: .zero, size: win.contentView!.bounds.size)); check("a abertura some sozinha", !m.splash) }
        m.splash = false
        if what == "dados" { await data(base); return }
        if what == "menus" { await menus(base); return }
        if what == "segura" {
            let u = base.appendingPathComponent("S.lamina"); var p = Project(name: "S", spec: .standard); p.photos = Reader.collect([URL(fileURLWithPath: ProcessInfo.processInfo.environment["COMPOSE_FOTOS"]!)]).compactMap(Reader.photo); try! p.save(u); m.open(u); await wait(0.6); let e = m.editor!, f = e.filtered.map(\.id)
            Delegate.window = win; for k in 0..<60 { e.newSpread(at: k, photos: (0..<5).map { f[(k * 5 + $0) % f.count] }) }; e.go(0); e.enter(.ver); await wait(1.5); print("quadros comecou"); fflush(stdout)
            let t0 = Date(); var w: [Int] = []; while Date().timeIntervalSince(t0) < 6 { let t = Date(); NSApp.sendEvent(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: win.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: true, keyCode: 124)!); await wait(0.033); w.append(Int((Date().timeIntervalSince(t) - 0.033) * 1000)) }
            print("quadros \(e.active) laminas, voltas \(w.count), esperas \(w.sorted().suffix(12)), mediana \(w.sorted()[w.count / 2])"); check("seta segurada: \(e.active) lâminas em 6 s, maior espera \(w.max()!) ms", e.active >= 30 && w.max()! < 70); log(bad == 0 ? "TUDO CERTO" : "FALHAS"); exit(Int32(bad))
        }
        if what == "peso" { await weight(base); return }
        if what == "promo" { await Promo.run(base); return }
        if what == "ingles" { // passa por todas as janelas em inglês
            check("em inglês", Language.english && num(2300) == "2,300" && tr("Montar \(2) \(tr("lâminas"))") == "Build 2 spreads")
            m.show(.novo); await wait(0.4); snap("80-novo"); m.hide(); await wait(0.3)
            let u = base.appendingPathComponent("E.lamina"); var p = Project(name: "Ana & Leo", spec: .standard); p.photos = Reader.collect([URL(fileURLWithPath: ProcessInfo.processInfo.environment["COMPOSE_FOTOS"]!)]).compactMap(Reader.photo); try! p.save(u); m.open(u); await wait(0.6); let e = m.editor!, f = e.filtered.map(\.id)
            for k in 0..<4 { e.newSpread(at: k, photos: Array(f[(k * 5)..<(k * 5 + 4)])) }; e.go(1); await wait(0.5); snap("81-album"); e.selection = [e.spreads[1].items[0].id]; await wait(0.4); snap("82-foto")
            for (k, t) in PrefTab.all.map(\.0).enumerated() { m.show(.preferencias(t)); await wait(0.35); snap("83-pref\(k)"); m.hide(); await wait(0.2) }
            m.show(.exportar); await wait(0.4); snap("84-exportar"); m.hide(); await wait(0.2); m.show(.versoes); await wait(0.5); snap("84-versoes"); m.hide(); await wait(0.2); m.show(.limpar); await wait(0.4); snap("84-limpar"); m.hide(); await wait(0.2)
            m.show(.montagem); await wait(3); snap("85-montagem"); m.hide(); await wait(0.2)
            Pops.shared.filters(e, under: CGRect(x: 560, y: 720, width: 126, height: 30)); await wait(0.4); snap("86-filtros"); Pops.shared.close(); await wait(0.2)
            e.tab = .frases; e.placePhrase(.votos); await wait(0.5); snap("87-frases"); e.selection = []; e.openLibrary(); await wait(0.4); snap("88-biblioteca"); e.closeLibrary(); e.enter(.editar); await wait(0.4); e.addText(); await wait(0.4); snap("89-edicao"); e.enter(.montar)
            e.tab = .fotos; m.startTour(); await wait(0.4); snap("89-guia"); m.endTour(skip: true); await wait(0.2); m.close(); await wait(0.5); snap("89-inicio")
            log(bad == 0 ? "TUDO CERTO" : "FALHAS"); exit(Int32(bad))
        }
        if what == "cheia" { // tela cheia de verdade: entra, confere, sai
            let u = base.appendingPathComponent("C.lamina"); try! Project(name: "Ana & Leo", spec: .standard).save(u); m.open(u); await wait(0.6); let e = m.editor!, w = WindowState.shared; Delegate.window = win; win.makeKeyAndOrderFront(nil)
            func lamp() -> CGFloat { win.standardWindowButton(.closeButton).map { win.frame.height - $0.convert($0.bounds, to: nil).midY } ?? 0 }
            check("antes: botões no meio, \(lamp())", abs(lamp() - 26) <= 1)
            win.toggleFullScreen(nil); await wait(2.5); check("entrou na tela cheia", w.full && win.styleMask.contains(.fullScreen)); snap("70-cheia"); var b = e.showInspector; await key(34, "i"); check("teclas na tela cheia", e.showInspector != b)
            win.toggleFullScreen(nil); await wait(2.5); check("saiu", !w.full && !win.styleMask.contains(.fullScreen)); check("depois: botões no meio, \(lamp())", abs(lamp() - 26) <= 1); b = e.showInspector; await key(34, "i"); check("teclas depois", e.showInspector != b); snap("71-volta")
            log(bad == 0 ? "TUDO CERTO" : "FALHAS"); exit(Int32(bad))
        }
        if what == "atualiza" { // baixa a versão publicada e troca este app de teste por ela
            let u = Updates.shared; UserDefaults.standard.removeObject(forKey: "avisada"); Updates.trying = true; u.look(every: 0)
            for _ in 0..<250 { await wait(0.1); if case .found = u.state { break } }
            guard case .found(let v) = u.state else { log("FALHA não achou versão nova"); exit(1) }
            check("achou a \(v) sozinho e avisou", m.notice?.id == "versao" + v); snap("90-aviso"); m.notice?.run(); check("o aviso fecha e começa a baixar", m.notice == nil && u.working)
            for _ in 0..<600 { await wait(0.1); if !u.working { break } }; check("instalou a \(v): \(u.text)", u.state == .latest); log(bad == 0 ? "TUDO CERTO" : "FALHAS"); exit(Int32(bad))
        }
        snap("01-inicio"); m.startTour(); await wait(0.4); for k in 0..<3 { check("guia do início, passo \(k + 1)", m.tour?.step == k && m.tour?.part == .inicio); snap("01-guia\(k)"); await key(36) }; check("guia do início termina", m.tour == nil); m.show(.novo); await wait(0.5); snap("02-novo"); m.hide(); await wait(0.3)
        for (k, t) in PrefTab.all.map(\.0).enumerated() { m.show(.preferencias(t)); await wait(0.35); snap("02-pref\(k)"); m.hide(); await wait(0.2) }
        let u = base.appendingPathComponent("Teste.lamina"); try? FileManager.default.removeItem(at: u)
        try! Project(name: "Ana & Leo", spec: AlbumSpec.standard).save(u); m.open(u); await wait(0.6); snap("03-vazio")
        let e = m.editor!
        e.addFiles([URL(fileURLWithPath: ProcessInfo.processInfo.environment["COMPOSE_FOTOS"]!)])
        for _ in 0..<200 { await wait(0.1); if e.task == nil, !e.project.photos.isEmpty { break } }
        await wait(1.2); check("importou \(e.project.photos.count) fotos", e.project.photos.count >= 60); snap("04-importado")

        if what == "queda" { await stress(e); return }
        let g = Geo.shared
        func onSpread(_ i: Int, _ x: CGFloat, _ y: CGFloat) -> CGPoint { let r = Geo.CanvasMetrics(size: g.canvas.size, W: e.spec.W, scroll: e.scroll).rect(i); return CGPoint(x: g.canvas.minX + r.minX + x * r.height, y: g.canvas.minY + r.minY + y * r.height) }
        func center(_ i: Int, _ k: Int) -> CGPoint { let r = e.spreads[i].items[k].rect; return onSpread(i, r.midX, r.midY) }
        func tl(_ x: CGFloat) -> CGPoint { CGPoint(x: g.timeline.minX + x + Geo.TimelineMetrics(e).offset(e, g.timeline.width), y: g.timeline.midY) }

        let f = e.filtered.map(\.id)
        await drag(e, photos: Array(f[0..<4]), to: onSpread(0, 1, 0.5), hold: "05-arrastando"); check("soltar 4 fotos cria a lâmina", e.spreads.count == 1 && e.spreads[0].items.count == 4); snap("06-lamina")

        // Quadro a quadro da troca de layout.
        let before = e.spreads[0].items.map(\.rect); var frames: [NSBitmapImageRep] = []; let t0 = Date()
        e.step(1); while Date().timeIntervalSince(t0) < 0.34 { if let f = image() { frames.append(f) }; await wait(0.008) }
        check("seta troca o layout", e.spreads[0].items.map(\.rect) != before); sheet(frames, "07-animacao", g.canvas); log("quadros da animação: \(frames.count)")
        await key(125); await key(126); check("teclado troca o layout", e.message?.hasPrefix("Layout") == true)

        await drag(e, photos: [f[5]], to: center(0, 1), hold: "08-sobre-foto"); check("soltar em cima troca a foto", e.spreads[0].items[1].photoID == f[5] && e.spreads[0].items.count == 4)
        let a = e.spreads[0].items.map(\.photoID), i0 = e.spreads[0].items[0]; await drag(e, photos: [i0.photoID], items: [i0.id], to: center(0, 2)); let b = e.spreads[0].items.map(\.photoID); check("arrastar entre quadros troca as duas", b[0] == a[2] && b[2] == a[0])
        e.undo(); await wait(0.25); check("desfazer volta", e.spreads[0].items.map(\.photoID) == a); e.redo(); await wait(0.25); check("refazer", e.spreads[0].items.map(\.photoID) == b)
        await drag(e, photos: [f[7]], to: onSpread(0, 0.02, 0.02)); check("soltar na margem junta à lâmina", e.spreads[0].items.count == 5)
        let foot = onSpread(0, 1, 1); await drag(e, photos: [f[8]], to: CGPoint(x: foot.x, y: foot.y - 19), hold: "09-fundo"); check("soltar no ícone vira fundo", e.spreads[0].backgroundPhoto != nil); e.undo(); await wait(0.25)
        await drag(e, photos: Array(f[10..<13]), to: onSpread(1, 0.05, 0.5)); check("soltar na vazia cria a segunda", e.spreads.count == 2 && e.active == 1)

        var t = Geo.TimelineMetrics(e); e.go(0); await wait(0.3); t = Geo.TimelineMetrics(e)
        let c = t.cells.filter { $0.spread == 0 }; if let k = t.between((c[1].rect.maxX + c[2].rect.minX) / 2) { e.cut(k.0, before: k.1) }; await wait(0.3); check("cortar", e.spreads.count == 3 && e.spreads[0].items.count == 2 && e.spreads[1].items.count == 3); snap("10-corte")
        e.join(0); await wait(0.3); check("juntar", e.spreads.count == 2 && e.spreads[0].items.count == 5)
        t = Geo.TimelineMetrics(e); let q0 = t.cells.first { $0.spread == 1 }!, id = q0.id
        await drag(e, photos: [q0.photo], items: [id], to: tl(t.cells[0].rect.maxX + 5), hold: "11-timeline"); check("levar foto para outro grupo", e.locate(id)! == (0, 1) && e.spreads[1].items.count == 2)

        e.openLibrary(); await wait(0.5); snap("12-biblioteca"); check("biblioteca com layouts", e.libraryKeep.count > 20 && !e.libraryReorder.isEmpty)
        withAnimation(Motion.move) { e.preview = e.libraryReorder[0] }; await wait(0.4); snap("13-previa"); let keep = e.spreads[0]
        withAnimation { e.preview = nil }; check("prévia não muda o álbum", e.spreads[0] == keep); await key(53); check("Esc fecha a biblioteca", !e.libraryOpen)
        let q = e.spreads[0].items.map(\.photoID); e.choose(e.libraryReorder[0]); await wait(0.3); check("layout que muda a ordem", Set(e.spreads[0].items.map(\.photoID)) == Set(q))

        // Enquadrar direto na lâmina
        e.selection = [e.spreads[0].items[0].id]; await wait(0.3); snap("14-foto")
        e.updateItem(e.spreads[0].items[0].id) { $0.crop.scale = 1.6 }; e.panning = e.spreads[0].items[0].id; await wait(0.3); snap("15-enquadrar"); await key(53); check("Esc termina o enquadramento", e.panning == nil)
        e.selection = []; e.setGap(18, album: true); await wait(0.3); snap("16-espaco"); e.undo(); await wait(0.2)

        // Frase: cria, põe na lâmina ao lado de uma foto e confere o layout.
        e.tab = .frases; await wait(0.3); let fr = e.addPhrase(.frase); await wait(0.4); snap("17-frases")
        let vert = e.shots.first { $0.aspect < 1 }!.id; e.newSpread(at: e.spreads.count, photos: [vert]); await wait(0.3); e.add([fr], to: e.active, at: 0); await wait(0.4)
        let fs = e.spreads[e.active]; check("frase ocupa uma página", fs.items.count == 2 && fs.items[0].rect.maxX <= e.spec.W / 2 + 0.01 && fs.items[1].rect.minX >= e.spec.W / 2 - 0.01)
        e.selection = [fs.items[0].id]; await wait(0.3); snap("17-frase-na-lamina"); e.updatePhrase(fr) { $0.text = "um dia inteiro dentro de um olhar"; $0.flourish = .oliveira }; await wait(0.2); check("editar a frase", e.photoMap[fr]?.phrase?.flourish == .oliveira)
        e.undo(); check("desfazer a frase", e.photoMap[fr]?.phrase?.flourish == .ramo); e.redo(); e.tab = .fotos
        for x in Phrase.Model.allCases.dropFirst() { let id = e.addPhrase(x); e.newSpread(at: e.spreads.count, photos: [id]) }; await wait(0.4); snap("17-monograma"); check("contador ignora frases", e.usedShots <= e.shots.count && e.shots.count == e.project.photos.count - 6)
        e.updateItem(e.spreads[0].items[0].id) { $0.radiusPt = 24; var t = Tone(); t.bw = .suave; t.contrast = 0.2; $0.tone = t }; e.go(0); e.selection = [e.spreads[0].items[0].id]; await wait(0.9); snap("17-tom"); e.selection = []

        // Montagem automática
        m.show(.montagem); for _ in 0..<120 { await wait(0.1); if e.shots.allSatisfy({ $0.subject != nil }) { break } }; await wait(1.4); snap("18-montagem"); m.hide(); await wait(0.2)
        let (caps, looks) = await e.chapters(e.shots.map(\.id), byMoment: true) { _ in }; log("ok    capítulos: " + caps.map { "\($0.moment?.title ?? "parte") \($0.photos.count)" }.joined(separator: ", "))
        e.assemble(caps, looks: looks, counts: Moments.share(caps, total: 25), replace: true); await wait(0.8); check("montagem automática usa todas", e.usedShots == e.shots.count && e.spreads.count == 25); snap("18-montado")
        for k in [1, 5, 9, 14] where k < e.spreads.count { e.go(k); await wait(0.5); snap("18-lamina\(k + 1)") }
        for (n, mix) in [("6 mistas", Array(f[20..<26])), ("8 mistas", Array(f[30..<38])), ("8 horizontais", e.filtered.filter { $0.aspect > 1 }.prefix(8).map(\.id)), ("6 verticais", e.filtered.filter { $0.aspect < 1 }.prefix(6).map(\.id)), ("7", Array(f[0..<7])), ("12", Array(f[0..<12]))] {
            // O macOS desacelera um app de fundo e parado. Aqui o tempo só pega um travamento; a velocidade é medida na prova de peso.
            let t = Date(); e.newSpread(at: e.spreads.count, photos: mix); let ms = Int(Date().timeIntervalSince(t) * 1000); await wait(0.3); let l = e.libraryKeep.count, o = e.libraryReorder.count
            check("lâmina com \(n): \(l) layouts, \(o) em outra ordem, \(ms) ms", l > 60 && ms < 500); e.openLibrary(); await wait(0.35); snap("cenario-\(n)"); e.closeLibrary(); await wait(0.25); e.undo()
        }
        e.go(4); await wait(0.4); await key(36); check("Enter abre a edição livre", e.mode == .editar); await wait(0.3)
        let r0 = e.spreads[4].items[0]; e.setRects([r0.id: r0.rect.offsetBy(dx: 0.1, dy: 0.05)], key: "t"); check("mover quadro", e.spreads[4].layoutID == nil); snap("19-edicao")
        e.addText(); await wait(0.4); snap("20-texto"); check("texto", e.spreads[4].texts.count == 1)
        e.saveLayout(); e.mode = .montar; await wait(0.4); check("layout próprio aparece primeiro", e.layouts(e.spreads[4]).first?.isOwn == true)
        // Lâmina dura passando, quadro a quadro.
        e.go(2); e.enter(.ver); await wait(1.4); snap("21-ver"); let area = CGRect(x: 0, y: 52, width: win.contentView!.bounds.width, height: win.contentView!.bounds.height - 86)
        for (n, go) in [("21-vira", 1), ("21-volta", -1)] { var f: [NSBitmapImageRep] = []; let t = Date(); e.go(e.active + go); while Date().timeIntervalSince(t) < 0.85 { if let i = image() { f.append(i) }; await wait(0.03) }; sheet(f, n, area) }
        for _ in 0..<5 { e.go(e.active + 1); await wait(0.11) }; snap("21-varias"); e.go(e.active - 1); await wait(0.1); e.go(e.active + 1); await wait(1.2); snap("21-fim"); check("várias viradas seguidas terminam na lâmina certa", e.active == 7)
        e.go(999); check("a última lâmina é o fim", e.active == e.spreads.count - 1); e.undo(); await wait(0.3); e.redo(); await wait(0.3); e.enter(.montar); await wait(0.3)
        m.show(.exportar); await wait(0.4); snap("22-exportar"); m.hide(); await wait(0.2)
        for th in Theme.allCases { ThemeStore.shared.theme = th; await wait(0.4); snap("23-tema-\(th.rawValue)") }; ThemeStore.shared.theme = .grafite
        var o = ExportOptions(); var dir: URL?; o.only = [0, 4]; e.export(to: base.appendingPathComponent("saida"), options: o) { dir = $0 }
        NSApp.terminate(nil); check("sair no meio da exportação pergunta antes", m.notice?.id == "sair"); await key(36); check("Return não confirma a saída", m.quitting); m.notice?.close()
        for _ in 0..<200 { await wait(0.1); if e.task == nil { break } }; await wait(0.2)
        check("exportou 2 lâminas", ((try? FileManager.default.contentsOfDirectory(atPath: dir?.path ?? "/nada")) ?? []).count == 2)
        let n = e.spreads.count; while e.canUndo { e.undo() }; check("desfazer até o começo", e.spreads.isEmpty); while e.canRedo { e.redo() }; check("refazer até o fim", e.spreads.count == n)
        // Nenhuma peça pode ter mudado de tamanho durante o roteiro inteiro.
        for d in [DialogKind.novo, .montagem, .exportar] { m.show(d); await wait(0.35); m.hide(); await wait(0.2) }
        e.picked = Set(f.prefix(37)); await wait(0.1); e.say("Um aviso bem comprido para ver se o mostrador estica quando o texto não cabe direito nele, o que não pode acontecer."); await wait(0.3); snap("25-aviso"); e.picked = []; e.starFilter = [3, 4]; await wait(0.2); e.starFilter = []; e.useFilter = .livres; await wait(0.2); e.useFilter = .todas
        for (k, v) in Ruler.sizes.sorted(by: { $0.key < $1.key }) { check("tamanho fixo: \(k) \(v.sorted().joined(separator: " e "))", v.count == 1) }
        let w = ["Montar", "Ver"].compactMap { Ruler.sizes["aba " + $0]?.first }; check("Montar e Ver iguais", Set(w).count == 1 && w.count == 2)
        e.saveNow(); let back = try! Project.load(u); check("salvou e reabriu igual", back.spreads == e.spreads); m.close(); await wait(0.6); snap("24-inicio-com-album"); UserDefaults.standard.removeObject(forKey: "avisada"); Updates.shared.found("9.9"); await wait(0.4); check("versão nova avisa na tela inicial", m.notice?.id == "versao9.9"); snap("26-versao-nova"); await key(53); check("Depois fecha o aviso", m.notice == nil); Updates.shared.found("9.9"); check("avisa uma vez por versão", m.notice == nil)
        log(bad == 0 ? "TUDO CERTO" : "\(bad) FALHAS"); exit(bad == 0 ? 0 : 1)
    }

    /// Mexe em tudo com a biblioteca aberta e fechada, em ordem sorteada mas sempre igual.
    static func stress(_ e: Editor) async {
        let f = e.filtered.map(\.id); var r = 7
        func rnd(_ n: Int) -> Int { r = (r &* 1103515245 &+ 12345) & 0x7fffffff; return r / 65536 % max(n, 1) }
        for (i, n) in [8, 2, 6, 1, 12, 3, 24, 4].enumerated() { let a = rnd(f.count - n); e.newSpread(at: i, photos: Array(f[a..<(a + n)])) }
        log("quadros 8, 2, 6, 1, 12, 3, 24, 4")
        for i in [0, 1, 2, 3, 4, 5, 6, 7, 6, 3, 0] { e.go(i); e.openLibrary(); await wait(0.12); if let l = e.libraryReorder.last ?? e.libraryKeep.last { e.preview = l }; await wait(0.08) }
        log("ok    trocar de lâmina com a biblioteca aberta")
        for k in 0..<260 {
            let n = e.spreads.count, a = e.active
            switch rnd(20) {
            case 0: e.go(rnd(n + 1)); case 1: e.libraryOpen ? e.closeLibrary() : e.openLibrary(); case 2, 3: e.step(rnd(2) * 2 - 1)
            case 4: e.undo(); case 5: e.redo(); case 6: if n > 0 { e.cut(a, before: 1 + rnd(5)) }; case 7: e.join(rnd(n))
            case 8: e.add([f[rnd(f.count)]], to: rnd(n + 1)); case 9: if let i = e.current?.items.randomElement() { e.remove([i.id]) }
            case 10: if let i = e.current?.items.first, n > 0 { e.move([i.id], to: rnd(n), at: rnd(4)) }; case 11: if let i = e.current?.items.last { e.moveToNew([i.id], at: rnd(n + 1)) }
            case 12: e.removeSpread(a); case 13: e.duplicate(a); case 14: e.addPhrase(.citacao); case 15: e.stepPage(rnd(2) == 0 ? .left : .right, 1)
            case 16: e.enter([.montar, .editar, .ver][rnd(3)]); case 17: if let l = e.libraryReorder.first ?? e.libraryKeep.first { e.preview = l }
            case 18: if let l = e.libraryKeep.dropFirst(rnd(20)).first { e.choose(l) }; default: e.newSpread(at: rnd(n + 1), photos: Array(f[rnd(20)..<(20 + rnd(12) + 1)].prefix(24)))
            }
            await wait(0.045); if k % 65 == 64 { log("ok    \(k + 1) ações") }
        }
        log("TUDO CERTO"); exit(0)
    }

    /// Câmera lenta das viradas, para olhar na tela.
    static func slowly() async {
        while AppModel.shared.splash || AppModel.shared.editor == nil { await wait(0.1) }
        let e = AppModel.shared.editor!; e.go(5); e.enter(.ver); await wait(1.5); e.go(6)
        if ProcessInfo.processInfo.environment["COMPOSE_VARIAS"] != nil { await wait(0.17 * Motion.slow); e.go(7); await wait(0.17 * Motion.slow); e.go(8) }
    }

    /// O que acontece com o projeto quando o disco cai, o arquivo se estraga ou o app fecha na hora errada.
    static func data(_ base: URL) async {
        let m = AppModel.shared, fm = FileManager.default, dir = base.appendingPathComponent("disco", isDirectory: true), u = dir.appendingPathComponent("P.lamina")
        let pics = base.appendingPathComponent("fotos", isDirectory: true); try! fm.createDirectory(at: dir, withIntermediateDirectories: true); try! fm.createDirectory(at: pics, withIntermediateDirectories: true)
        for f in Reader.collect([URL(fileURLWithPath: ProcessInfo.processInfo.environment["COMPOSE_FOTOS"]!)]).prefix(24) { try! fm.copyItem(at: f, to: pics.appendingPathComponent(f.lastPathComponent)) }
        func disk() -> Project? { try? Project.load(u) }
        try! Project(name: "P", spec: .standard).save(u); m.open(u); await wait(0.4); var e = m.editor!
        e.addFiles([pics]); for _ in 0..<100 { await wait(0.05); if e.task == nil, e.shots.count == 24 { break } }
        let f = e.filtered.map(\.id)

        // Fecha durante a análise, reabre e muda: a tarefa antiga não pode gravar por cima.
        e.newSpread(at: 0, photos: Array(f[0..<3])); let old = e; m.close(); await wait(0.3); m.open(u); await wait(0.2); e = m.editor!; check("fechar grava a última mudança", e.spreads.count == 1)
        e.newSpread(at: 1, photos: Array(f[3..<7])); e.saveNow(); old.newSpread(at: 0, photos: [f[9]]); old.saveNow(); await wait(2.5); check("projeto fechado não grava por cima do novo", disk()?.spreads.count == 2)
        e.newSpread(at: 2, photos: [f[8]]); m.open(u); await wait(0.2); check("abrir o projeto que já está aberto não perde nada", m.editor === e && e.spreads.count == 3)

        // Disco some, a pessoa continua trabalhando, o disco volta.
        e.saveNow(); let away = base.appendingPathComponent("disco-fora"); try! fm.moveItem(at: dir, to: away); e.newSpread(at: 3, photos: Array(f[10..<14])); await wait(1.2)
        check("sem disco: avisa e segue", e.unsaved && e.problem != nil && e.spreads.count == 4); e.problem = nil; e.newSpread(at: 4, photos: [f[15]]); await wait(1); check("sem disco: avisa uma vez só", e.problem == nil); snap("30-sem-disco")
        try! fm.moveItem(at: away, to: dir); await wait(5); check("o disco volta: grava sozinho", !e.unsaved && disk()?.spreads.count == 5)
        // Disco some e o app é fechado.
        try! fm.moveItem(at: dir, to: away); e.newSpread(at: 5, photos: [f[16]]); m.close(); await wait(0.3); m.problem = nil; try! fm.moveItem(at: away, to: dir); check("no disco ficou a versão antiga", disk()?.spreads.count == 5)
        m.open(u); await wait(0.4); e = m.editor!; check("ao reabrir, recupera o que faltava", e.spreads.count == 6 && disk()?.spreads.count == 6)

        // Arquivo estragado de vários jeitos.
        for (k, x) in [("vazio", Data()), ("cortado", try! Data(contentsOf: u).prefix(900)), ("zerado", Data(count: 5000))] {
            m.close(); await wait(0.2); try! x.write(to: u); m.open(u); await wait(0.3); check("arquivo \(k): oferece a cópia", m.rescue != nil && m.editor == nil); snap("31-\(k)")
            m.acceptRescue(); await wait(0.4); check("arquivo \(k): recupera as 6 lâminas", m.editor?.spreads.count == 6 && disk()?.spreads.count == 6)
        }
        // Formato novo e antigo.
        m.close(); let nv = dir.appendingPathComponent("Novo.acp"); try! Project(name: "Novo", spec: .standard).save(nv); m.open(nv); await wait(0.3); check("abre .acp", m.editor?.url == nv); m.open(u); await wait(0.3); check("abre .lamina antigo e continua gravando nele", m.editor?.url == u && u.pathExtension == "lamina")
        check("o arquivo danificado foi guardado", try! fm.contentsOfDirectory(atPath: dir.path).filter { $0.contains("danificado") }.count == 3); e = m.editor!
        m.close(); try! Data("{}".utf8).write(to: dir.appendingPathComponent("Nunca visto.lamina")); m.open(dir.appendingPathComponent("Nunca visto.lamina")); await wait(0.2); check("sem cópia: explica", m.problem != nil && m.rescue == nil); m.problem = nil
        m.open(u); await wait(0.3); m.open(dir.appendingPathComponent("Nunca visto.lamina")); m.open(base); check("abrir algo errado não fecha o álbum atual", m.editor != nil && m.problem != nil); m.problem = nil; m.close()
        m.open(dir.appendingPathComponent("não existe.lamina")); check("arquivo que não existe: explica", m.problem != nil); m.problem = nil; m.open(u); await wait(0.4); e = m.editor!

        // Fotos que somem, voltam e são trocadas.
        let p0 = e.photoMap[e.spreads[0].items[0].photoID]!, hid = base.appendingPathComponent("fotos-fora"); try! fm.moveItem(at: pics, to: hid); e.check(); await wait(0.6); check("fotos sumidas são percebidas", e.missing.count == 24); snap("32-fotos-fora")
        e.export(to: base, options: ExportOptions()) { _ in }; await wait(0.8); check("exportar sem as fotos explica e não deixa pasta", e.problem != nil && !fm.fileExists(atPath: base.appendingPathComponent("P - impressão").path)); e.problem = nil
        try! fm.moveItem(at: hid, to: pics); e.check(); await wait(0.8); check("fotos voltam", e.missing.isEmpty)
        let r = CGContext(data: nil, width: 1000, height: 1000, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!; let rep = NSBitmapImageRep(cgImage: r.makeImage()!)
        await wait(1); try! rep.representation(using: .jpeg, properties: [:])!.write(to: p0.url); e.check(); await wait(0.8); check("foto trocada por fora é atualizada", e.photoMap[p0.id].map { $0.width == 1000 && $0.height == 1000 } == true)
        try! fm.moveItem(at: pics, to: hid); e.check(); await wait(0.5); e.relink(hid); await wait(1.2); check("localizar pasta acha todas", e.missing.isEmpty && e.shots.allSatisfy { $0.path.contains("fotos-fora") })

        // Coisas que não podem travar.
        m.close(); m.show(.montagem); check("montagem sem álbum não abre janela vazia", m.dialog == nil); m.show(.exportar); check("exportar sem álbum também não", m.dialog == nil); m.open(u); await wait(0.3); e = m.editor!
        let ph = e.addPhrase(.frase); e.setBackground(ph, 0); check("frase não vira foto de fundo", e.spreads[0].backgroundPhoto == nil)
        e.enter(.ver); e.selection = [e.spreads[0].items[0].id]; let n = e.spreads[0].items.count; await key(51); check("Delete no modo Ver não apaga nada", e.spreads[0].items.count == n); e.enter(.montar); e.selection = []
        m.show(.exportar); m.show(.preferencias(.qualidade)); m.hide(); check("Preferências volta para Exportar", m.dialog == .exportar); m.hide(); await wait(0.2)
        for (a, b) in [("a/b:c", "a-b-c"), ("..oculto", "oculto"), ("   ", "Projeto"), ("Ana & Léo 💍", "Ana & Léo 💍")] { check("nome \(a)", Files.safeName(a) == b) }; check("nome gigante", Files.safeName(String(repeating: "é", count: 900)).utf8.count <= 180)
        e.export(to: base, options: ExportOptions()) { _ in }; await wait(0.1); m.close(); check("não fecha no meio da exportação", m.editor != nil); e.cancel(); for _ in 0..<100 { await wait(0.05); if e.task == nil { break } }; check("cancelar não deixa pasta", !fm.fileExists(atPath: base.appendingPathComponent("P - impressão").path)); m.close(); check("depois fecha", m.editor == nil)
        log(bad == 0 ? "TUDO CERTO" : "\(bad) FALHAS"); exit(bad == 0 ? 0 : 1)
    }

    /// Menus próprios e frases, com cliques que passam pela fila de eventos, como os do mouse.
    static func menus(_ base: URL) async {
        let m = AppModel.shared, u = base.appendingPathComponent("M.lamina"), pop = Pops.shared, H = { win.contentView!.bounds.height }
        Delegate.window = win; win.makeKeyAndOrderFront(nil)
        var p = Project(name: "Ana & Leo", spec: .standard); p.photos = Reader.collect([URL(fileURLWithPath: ProcessInfo.processInfo.environment["COMPOSE_FOTOS"]!)]).compactMap(Reader.photo); for i in p.photos.indices { p.photos[i].stars = i % 6; p.photos[i].label = [nil, "vermelho", "azul"][i % 3] }
        func click(_ q: CGPoint, right: Bool = false) async {
            for t in right ? [NSEvent.EventType.rightMouseDown, .rightMouseUp] : [.leftMouseDown, .leftMouseUp] { if let e = NSEvent.mouseEvent(with: t, location: CGPoint(x: q.x, y: H() - q.y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: win.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { NSApp.postEvent(e, atStart: false) }; await wait(0.05) }
            await wait(0.35)
        }
        func rowPoint(_ k: Int) -> CGPoint { CGPoint(x: pop.frame.midX, y: pop.frame.minY + Pops.pad + Pops.row * (CGFloat(k) + 0.5)) }
        func inside() -> Bool { let b = win.contentView!.bounds; return pop.frame.width > 50 && b.insetBy(dx: 5, dy: 5).contains(pop.frame) }

        // Novo projeto: cursor já no nome, e os três jeitos da janela cabem.
        m.show(.novo); await wait(0.6); check("o cursor já está no nome do projeto", win.firstResponder is NSText); (win.firstResponder as? NSText)?.insertText("Ana & Leo"); await wait(0.3); snap("40-novo"); let c0 = CGPoint(x: win.contentView!.bounds.midX, y: win.contentView!.bounds.midY)
        await click(CGPoint(x: c0.x + 100, y: c0.y - 107)); snap("40-personalizado"); await click(CGPoint(x: c0.x - 100, y: c0.y - 107)); await click(CGPoint(x: c0.x + 108, y: c0.y + 217)); await wait(0.3); snap("40-passo2"); m.hide(); await wait(0.4)
        try! p.save(u); m.open(u); await wait(0.8); let e = m.editor!, f = e.filtered.map(\.id)
        e.newSpread(at: 0, photos: [e.shots.first { $0.aspect < 1 }!.id]); e.newSpread(at: 1, photos: Array(f[4..<8])); e.newSpread(at: 2, photos: Array(f[10..<16])); await wait(0.5)

        // Botão Ordem, clicado onde ele está de verdade.
        let bar = CGPoint(x: Geo.shared.browser.minX, y: Geo.shared.browser.minY + 21)
        var hit: CGPoint?; for x in stride(from: CGFloat(380), to: 640, by: 20) { await click(CGPoint(x: bar.x + x, y: bar.y)); if pop.pop?.owner == "Ordem" { hit = CGPoint(x: bar.x + x, y: bar.y); break }; pop.close(); e.useFilter = .todas; await wait(0.1) }
        check("clicar em Ordem abre o menu", hit != nil && inside()); snap("41-ordem")
        if let q = hit {
            await click(rowPoint(1)); check("escolher muda e fecha", e.sort == .hora && pop.pop == nil)
            await click(q); check("abre de novo", pop.pop != nil); await click(CGPoint(x: 500, y: 200)); check("clicar fora fecha", pop.pop == nil)
            await click(q); await key(53); check("Esc fecha só o menu", pop.pop == nil && e.mode == .montar)
            await click(q); await key(126); await key(36); check("setas e Return escolhem", e.sort == .nome && pop.pop == nil)
        }
        pop.filters(e, under: CGRect(x: 560, y: bar.y - 14, width: 126, height: 28)); await wait(0.4); check("menu de filtros cabe na janela", inside()); snap("42-filtros")
        e.starFilter = [5]; e.labelFilter = ["azul"]; await wait(0.3); check("filtros combinam", !e.filtered.isEmpty && e.filtered.allSatisfy { $0.stars == 5 && $0.label == "azul" }); snap("43-filtros-ligados"); e.starFilter = []; e.labelFilter = []; pop.close(); await wait(0.2)

        // Botão direito: na foto e no papel.
        e.go(1); await wait(0.4); func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { let g = Geo.shared, r = Geo.CanvasMetrics(size: g.canvas.size, W: e.spec.W, scroll: e.scroll).rect(e.active); return CGPoint(x: g.canvas.minX + r.minX + x * r.height, y: g.canvas.minY + r.minY + y * r.height) }
        func titles() -> [String] { if case .items(let l, _)? = pop.pop?.kind { l.map(\.title) } else { [] } }
        let r0 = e.spreads[1].items[0].rect; await click(at(r0.midX, r0.midY), right: true); check("botão direito na foto", titles().first == "Enquadrar" && inside()); snap("44-direito-foto")
        await click(at(0.01, 0.01), right: true); check("botão direito no papel troca de menu", titles().first == "Ver layouts"); let n = e.spreads.count; await click(rowPoint(1)); check("Duplicar pelo menu", e.spreads.count == n + 1 && pop.pop == nil); e.undo(); await wait(0.3)
        await click(CGPoint(x: Geo.shared.browser.minX + 70, y: Geo.shared.browser.minY + 90), right: true); check("botão direito na galeria", titles().first == "Juntar à lâmina atual" && inside()); snap("45-direito-galeria"); pop.close(); await wait(0.2)
        pop.menu([PopItem("Um") {}, PopItem("Dois") {}], at: CGPoint(x: win.contentView!.bounds.width - 3, y: H() - 3)); await wait(0.3); check("no canto da tela, o menu não sai da janela", inside()); pop.close()
        pop.pick((0..<60).map { k in PopItem("Pasta \(k)", on: k == 50) {} }, under: CGRect(x: 300, y: 500, width: 126, height: 28), owner: "x"); await wait(0.4); check("lista comprida rola e cabe", inside()); snap("46-comprida"); pop.close(); await wait(0.2)
        m.show(.montagem); await wait(2.5); pop.pick(Moment.allCases.map { PopItem($0.title, on: $0 == .ceremony) {} }, under: CGRect(x: 640, y: 380, width: 150, height: 28), owner: "m"); await wait(0.35); snap("47-sobre-janela"); m.hide(); await wait(0.3); check("fechar a janela fecha o menu", pop.pop == nil)

        // Dois cliques na foto abrem a edição; voltar deixa tudo confirmado.
        e.go(1); await wait(0.4); let it1 = e.spreads[1].items[1], q1 = at(it1.rect.midX, it1.rect.midY)
        for (t, c) in [(NSEvent.EventType.leftMouseDown, 1), (.leftMouseUp, 1), (.leftMouseDown, 2), (.leftMouseUp, 2)] { NSApp.postEvent(NSEvent.mouseEvent(with: t, location: CGPoint(x: q1.x, y: H() - q1.y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: win.windowNumber, context: nil, eventNumber: 0, clickCount: c, pressure: 1)!, atStart: false); await wait(0.03) }
        await wait(0.5); check("dois cliques na foto abrem a edição com ela escolhida", e.mode == .editar && e.selection == [it1.id]); snap("52-edicao")
        let o = it1.rect, a = o.width / o.height
        for (n, v) in [("esquerda", (-1.0, 0.0)), ("direita", (1, 0)), ("cima", (0, -1)), ("baixo", (0, 1)), ("canto", (1, 1)), ("outro canto", (-1, -1))] as [(String, (CGFloat, CGFloat))] {
            for c in [false, true] { for d in [CGFloat(0.12), -0.2, -9] { let r = Handle.sized(o, v, v.0 * d, v.1 * d, keep: true, center: c); if abs(r.width / r.height - a) > 1e-6 || r.width < 0.029 || r.height < 0.029 { check("Shift em \(n)", false) } } }
            let r = Handle.sized(o, v, v.0 * 0.12, v.1 * 0.12, keep: true, center: false); check("Shift em \(n) mantém a proporção e cresce", r.width > o.width && (v.0 >= 0 || abs(r.maxX - o.maxX) < 1e-9) && (v.0 <= 0 || abs(r.minX - o.minX) < 1e-9) && (v.1 >= 0 || abs(r.maxY - o.maxY) < 1e-9) && (v.1 <= 0 || abs(r.minY - o.minY) < 1e-9))
        }
        check("sem Shift, a aresta continua livre", Handle.sized(o, (1, 0), 0.1, 0, keep: false, center: false).height == o.height)
        let r2 = Handle.sized(o, (1, 0), 0.05, 0, keep: true, center: false); e.setRects([it1.id: r2], key: "medir"); e.endGesture(); await key(36); await wait(0.3); check("Return volta e a mudança fica", e.mode == .montar && e.spreads[1].items[1].rect == r2); snap("53-confirmado")
        e.undo(); await wait(0.2); check("um desfazer volta o quadro", e.spreads[1].items[1].rect == o)
        // Sobre e atualização.
        check("comparar versões", Updates.newer("0.10", than: "0.9") && Updates.newer("1.0", than: "0.9.9") && !Updates.newer("0.6", than: "0.6") && !Updates.newer("0.5", than: "0.6"))
        m.show(.preferencias(.sobre)); await wait(0.4); Updates.shared.check(); for _ in 0..<80 { await wait(0.1); if Updates.shared.state != .checking { break } }; check("procurar atualização responde: \(Updates.shared.text)", !Updates.shared.text.isEmpty && Updates.shared.state != .checking); await wait(0.4); snap("61-sobre"); m.hide(); await wait(0.3)
        // Cabeçalho: os três botões do macOS no meio dele, na mesma linha do nome.
        let lights = [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].compactMap { win.standardWindowButton($0) }.map { b in win.frame.height - b.convert(b.bounds, to: nil).midY }
        check("botões do macOS no meio do cabeçalho: \(lights)", lights.count == 3 && lights.allSatisfy { abs($0 - WindowState.header / 2) <= 1 })
        if let f = win.contentView?.superview, let r = f.bitmapImageRepForCachingDisplay(in: f.bounds) { f.cacheDisplay(in: f.bounds, to: r); try? r.representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent("62-topo.png")) }
        // Clique no cabeçalho, entregue a quem o macOS encontra naquele ponto. Simulado pela fila de eventos, ele fica preso na faixa do título, também nas versões antigas.
        let W = win.contentView!.bounds.width
        func press(_ q: CGPoint) async {
            guard let f = win.contentView?.superview, let v = f.hitTest(CGPoint(x: q.x, y: H() - q.y)) else { return }
            for t in [NSEvent.EventType.leftMouseDown, .leftMouseUp] { if let e = NSEvent.mouseEvent(with: t, location: CGPoint(x: q.x, y: H() - q.y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: win.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { if t == .leftMouseDown { v.mouseDown(with: e) } else { v.mouseUp(with: e) } }; await wait(0.05) }
            await wait(0.35)
        }
        await press(CGPoint(x: W / 2 + 32, y: 26)); check("clique em Ver, no topo", e.mode == .ver); await press(CGPoint(x: W / 2 - 32, y: 26)); check("clique em Montar, no topo", e.mode == .montar)
        await press(CGPoint(x: W - 60, y: 14)); check("clique na borda de Exportar, no topo", m.dialog == .exportar); m.hide(); await wait(0.3)
        // Avisos do app.
        m.problem = "O disco do projeto não está respondendo."; await wait(0.4); snap("63-aviso"); check("aviso próprio aparece e trava o álbum", m.notice != nil && m.live == nil); await key(36); check("Return fecha o aviso", m.notice == nil)
        m.rescue = (u, e.project); await wait(0.4); snap("63-recuperar"); await key(36); check("confirmar não aceita Return", m.rescue != nil); await key(53); check("Esc cancela", m.rescue == nil)
        // Balão de ajuda.
        let tid = UUID(); Tips.shared.enter(tid, "Biblioteca de layouts", "L") { CGRect(x: 100, y: 62, width: 82, height: 30) }; await wait(0.3); check("balão espera", Tips.shared.shown == nil); await wait(0.7); check("balão aparece", Tips.shared.shown != nil); snap("64-balao"); Tips.shared.leave(tid); check("balão some", Tips.shared.shown == nil)
        // Atalhos configuráveis.
        let sc = Shortcuts.shared; sc.restore(); check("tecla repetida é recusada", sc.set(.fotos, "t") == .timeline && sc[.fotos] == "r"); check("troca a tecla", sc.set(.fotos, "g") == nil)
        e.mode = .montar; let b0 = e.showBrowser; await key(5, "g"); check("a tecla nova funciona", e.showBrowser != b0); await key(15, "r"); check("a antiga não faz nada", e.showBrowser != b0); await key(5, "g"); sc.restore(); check("voltar ao padrão", sc.isStandard && sc[.fotos] == "r")
        // Guia da primeira vez.
        m.startTour(); await wait(0.4); for k in 0..<6 { check("guia do álbum, passo \(k + 1)", m.tour?.step == k); snap("65-guia\(k)"); await key(124) }; check("o guia termina", m.tour == nil)
        m.startTour(); await wait(0.3); await key(123); check("não volta antes do começo", m.tour?.step == 0); await key(53); check("Esc pula o guia", m.tour == nil)
        // Ícones: todos desenham alguma coisa.
        check("todos os ícones têm desenho", Glyph.allCases.allSatisfy { let d = Glyph.paths[$0]!; return !d.line.isEmpty || !d.fill.isEmpty })
        if let i = ImageRenderer(content: VStack { ForEach(0..<6, id: \.self) { r in HStack(spacing: 24) { ForEach(Array(Glyph.allCases.dropFirst(r * 9).prefix(9)), id: \.self) { Ico($0, 40).frame(width: 56, height: 56) } } } }.padding(20).foregroundStyle(Mira.t1).background(Mira.bg)).cgImage { try? NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent("66-icones.png")) }
        // Atualização: número da versão, página que não existe e arquivo que não existe.
        check("número da versão", Updates.number("v1.2") == "1.2" && Updates.number("v10") == "10" && ["1.2", "v1.2/../x", "vx", "v", "v1.2-beta"].allSatisfy { Updates.number($0) == nil })
        let none = await Updates.newest(URL(string: "https://github.com/lucashaliax/nao-existe-mesmo/releases")!), off = await Updates.newest(URL(string: "https://127.0.0.1:9/releases")!); check("sem página ou sem internet, nada acontece", none == nil && off == nil)
        var why = ""; do { _ = try await Updates.fetch("0.0.1", for: Bundle.main.bundleURL) } catch { why = (error as? Updates.Problem)?.text ?? "outro erro: \(error)" }; check("download que não existe explica: \(why)", why.hasPrefix("O download"))
        // Pergunta da primeira vez: língua e tema, antes do guia.
        for (n, l, t) in [("pt", AppLanguage.portugues, Theme.sistema), ("en", .english, .claro)] { Language.shared.current = l; ThemeStore.shared.theme = t; m.welcome = true; await wait(0.5); snap("67-boasvindas-\(n)"); check("pergunta trava o álbum (\(n))", m.live == nil); await key(36); check("Return continua (\(n))", !m.welcome) }
        Tongue.set(.portugues); ThemeStore.shared.theme = .grafite
        // Versão nova: botão no topo dentro do álbum, sem interromper; aviso só na tela inicial.
        Updates.shared.found("9.9"); await wait(0.4); check("no álbum, só o botão", m.notice == nil); snap("68-atualizar")
        // Atalhos R, T, I; limpar; versões; aviso de salvo.
        e.selection = []; for (k, s, f) in [(15, "r", { e.showBrowser }), (17, "t", { e.showTimeline }), (34, "i", { e.showInspector })] as [(UInt16, String, () -> Bool)] { await key(k, s); let off = !f(); snap("54-sem-\(s)"); await key(k, s); check("tecla \(s.uppercased()) esconde e mostra", off && f()) }
        e.go(2); await wait(0.3); let had = e.spreads[2]; e.saveNow(); check("aviso de salvo", !e.saving && e.savedAt != nil); e.clearSpread(); check("aviso muda para salvando", e.saving); await wait(1.4); check("e volta para salvo", !e.saving && !e.unsaved)
        check("limpar a lâmina", e.spreads.count == 3 && e.spreads[2].items.isEmpty && e.shots.count == 100); snap("55-limpa"); e.undo(); check("⌘Z devolve a lâmina", e.spreads[2] == had)
        pop.menu([PopItem("Limpar esta lâmina", icon: .eraser) {}, PopItem("Limpar o álbum inteiro…", icon: .trash, line: true) {}], under: CGRect(x: 400, y: 56, width: 91, height: 28), owner: "Limpar"); await wait(0.4); snap("56-menu-limpar"); pop.close()
        m.show(.limpar); await wait(0.5); snap("57-limpar"); check("limpar tudo pede confirmação", m.dialog == .limpar && e.spreads.count == 3); m.hide(); await wait(0.3)
        let all = e.spreads; e.clearAlbum(); check("limpar o álbum mantém as fotos", e.spreads.isEmpty && e.shots.count == 100); await wait(1.2)
        let vs = Backups.versions(u); check("limpar guarda uma versão antes", vs.contains { $0.project.spreads == all }); m.show(.versoes); await wait(0.6); snap("58-versoes"); m.hide(); await wait(0.3)
        e.goBack(to: vs.first { $0.project.spreads == all }!.project); check("voltar para a versão", e.spreads == all); e.undo(); check("⌘Z desfaz a volta", e.spreads.isEmpty); e.undo(); check("⌘Z desfaz o limpar tudo", e.spreads == all)
        // Seta segurada no Ver.
        while e.spreads.count < 24 { e.duplicate(0) }; e.go(0); e.enter(.ver); await wait(1.6); var worst = 0.0, slowAt = 0; let began = Date(); var ticks = 0
        while Date().timeIntervalSince(began) < 2.4 { let t = Date(); if let k = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: win.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: true, keyCode: 124) { NSApp.sendEvent(k) }; await wait(0.033); let d = Date().timeIntervalSince(t) - 0.033; ticks += 1; if d > worst { worst = d; slowAt = ticks } }
        check("seta segurada vira em ritmo constante: \(e.active) lâminas em 2,4 s, maior espera \(Int(worst * 1000)) ms, na volta \(slowAt) de \(ticks)", e.active >= 9 && e.active <= 17); snap("59-segurando"); await wait(1); e.enter(.montar); await wait(0.4); while e.spreads.count > 3 { e.undo() }
        // Frases: um clique e já está na lâmina.
        e.tab = .frases; e.go(0); await wait(0.4); let fr = Geo.shared.browser; await click(CGPoint(x: fr.minX + 421 + 14 + 60, y: fr.minY + 43 + 14 + 24 + 50)); await wait(0.3)
        func isPhrase(_ i: Item) -> Bool { e.photoMap[i.photoID]?.phrase != nil }
        var s = e.spreads[0]; check("clicar no modelo põe a frase na lâmina, ao lado da foto", s.items.count == 2 && s.items.filter(isPhrase).count == 1 && e.selectedItem.map(isPhrase) == true && e.phraseID != nil); snap("48-frase-1")
        if let i = s.items.first(where: isPhrase) { check("a frase fica numa página só", i.rect.maxX <= e.spec.W / 2 + 0.01 || i.rect.minX >= e.spec.W / 2 - 0.01) }
        await click(CGPoint(x: fr.minX + 150, y: fr.minY + 43 + 14 + 28 + 13 + 30)); check("clicar no campo começa a digitar", win.firstResponder is NSText)
        let was = e.spreads[0].items.map(\.rect); await click(at(0.01, 0.01)); await key(125); check("clicar fora termina, e a seta troca o layout", !(win.firstResponder is NSText) && e.spreads[0].items.map(\.rect) != was); e.undo(); await wait(0.2)
        e.undo(); await wait(0.3); check("um desfazer tira a frase", e.spreads[0].items.count == 1 && e.phrases.isEmpty); e.redo(); await wait(0.2)
        for (k, x) in [(1, Phrase.Model.citacao), (2, .votos)] { e.go(k); await wait(0.3); let c = e.spreads[k].items.count; e.placePhrase(x); await wait(0.6); s = e.spreads[k]; let i = s.items.first(where: isPhrase)!; check("com \(c) fotos, a frase ganha um lugar legível (\(Int(i.rect.width * 100)) x \(Int(i.rect.height * 100)))", s.items.count == c + 1 && min(i.rect.width, i.rect.height) >= 0.3 && (i.rect.maxX <= e.spec.W / 2 + 0.01 || i.rect.minX >= e.spec.W / 2 - 0.01)); snap("49-frase-\(c + 1)") }
        let k0 = e.spreads.count; e.placePhrase(.abertura, .start); await wait(0.6); check("abertura vai para o começo", e.spreads.count == k0 + 1 && e.active == 0 && isPhrase(e.spreads[0].items[0])); snap("50-abertura")
        let id = e.phraseID!; e.updatePhrase(id) { $0.text = "Ana & Leonardo" }; check("escrever muda na lâmina", e.photoMap[e.spreads[0].items[0].photoID]?.phrase?.text == "Ana & Leonardo")
        e.remove([e.spreads[0].items[0].id]); check("tirar da lâmina guarda a frase", e.phrases.contains { $0.id == id } && e.useCount[id] == nil); e.go(1); e.placePhrase(id); check("colocar de volta", e.useCount[id] == 1)
        e.go(e.spreads.count); e.placePhrase(.monograma); await wait(0.3); check("na área vazia, cria uma lâmina", e.spreads.last?.items.count == 1 && isPhrase(e.spreads.last!.items[0]))
        e.enter(.editar); await wait(0.3); let z = e.current!.items.count; e.placePhrase(.frase); check("na edição livre também", e.current?.items.count == z + 1); e.enter(.montar)
        m.show(.exportar); await wait(0.5); snap("60-exportar"); m.hide(); await wait(0.3); m.show(.montagem); await wait(1.5); snap("60-montagem"); m.hide(); await wait(0.3); for (k, t) in PrefTab.all.map(\.0).enumerated() { m.show(.preferencias(t)); await wait(0.5); snap("60-pref\(k)"); m.hide(); await wait(0.3) }
        e.tab = .fotos; e.go(2); await wait(0.3); if let i = e.spreads[2].items.first(where: { !isPhrase($0) }) { e.selection = [i.id] }; await wait(0.5); snap("60-foto"); e.selection = []
        pop.pick([PopItem("20 × 20 cm") {}, PopItem("25 × 25 cm") {}, PopItem("30 × 30 cm", on: true) {}], under: CGRect(x: 1408, y: 599, width: 136, height: 28), owner: "x"); await wait(0.4); snap("60-check"); pop.close(); await wait(0.2)
        for th in [Theme.grafite, .claro] { ThemeStore.shared.theme = th; e.tab = .fotos; pop.filters(e, under: CGRect(x: 560, y: bar.y - 14, width: 126, height: 28)); await wait(0.5); snap("51-\(th.rawValue)") }; pop.close(); ThemeStore.shared.theme = .grafite
        log(bad == 0 ? "TUDO CERTO" : "\(bad) FALHAS"); exit(bad == 0 ? 0 : 1)
    }

    /// Álbum grande: 1.500 fotos e 60 lâminas.
    static func weight(_ base: URL) async {
        let m = AppModel.shared, u = base.appendingPathComponent("G.lamina"), pics = Reader.collect([URL(fileURLWithPath: ProcessInfo.processInfo.environment["COMPOSE_FOTOS"]!)]).compactMap(Reader.photo)
        var p = Project(name: "Grande", spec: .standard); for k in 0..<1500 { var x = pics[k % pics.count]; x.id = UUID(); x.subject = CGRect(x: 0.4, y: 0.4, width: 0.2, height: 0.2); p.photos.append(x) }
        try! p.save(u); func ms(_ s: String, _ limit: Double, _ f: () -> Void) { let t = Date(); f(); let d = Date().timeIntervalSince(t) * 1000; check("\(s): \(Int(d)) ms", d < limit) }
        ms("abrir 1.500 fotos", 600) { m.open(u) }; await wait(1); let e = m.editor!, f = e.filtered.map(\.id)
        ms("montar 60 lâminas", 4000) { for k in 0..<60 { e.newSpread(at: k, photos: Array(f[(k * 6)..<(k * 6 + 4 + k % 3)])) } }; await wait(0.5); e.go(20); await wait(0.5)
        // Lâminas com combinações nunca vistas, com o processador já acordado.
        let hs = e.filtered.filter { $0.aspect > 1 }.map(\.id), vs = e.filtered.filter { $0.aspect < 1 }.map(\.id), until = Date().addingTimeInterval(0.4); while Date() < until { _ = LayoutEngine(spec: .standard).layouts(for: Array(pics[0..<9])) }
        for (n, ids) in [("8 horizontais", Array(hs.prefix(8))), ("6 verticais", Array(vs.prefix(6))), ("12 fotos", Array(hs.prefix(5) + vs.prefix(7))), ("24 fotos", Array(hs.prefix(13) + vs.prefix(11)))] { ms("criar lâmina com \(n)", 100) { e.newSpread(at: e.spreads.count, photos: ids) } }
        for _ in 0..<4 { e.undo() }; e.go(20); await wait(0.3)
        ms("listar a galeria", 12) { _ = e.filtered }; ms("mudar o espaço do álbum, ao vivo", 90) { e.setGap(12, album: true) }; ms("mudar o espaço em todas", 1500) { e.finishGap() }; ms("desfazer", 60) { e.undo() }; ms("trocar layout", 60) { e.step(1) }; ms("gravar", 400) { e.saveNow() }
        var worst = 0.0; for k in 0..<40 { let t = Date(); e.go(k); await wait(0.03); worst = max(worst, Date().timeIntervalSince(t) - 0.03) }; check("passar 40 lâminas: maior espera \(Int(worst * 1000)) ms", worst < 0.15)
        e.enter(.ver); await wait(0.6); worst = 0; for _ in 0..<12 { let t = Date(); e.go(e.active - 1); await wait(0.2); worst = max(worst, Date().timeIntervalSince(t) - 0.2) }; check("virar 12 lâminas seguidas: maior espera \(Int(worst * 1000)) ms", worst < 0.15)
        log(bad == 0 ? "TUDO CERTO" : "\(bad) FALHAS"); exit(bad == 0 ? 0 : 1)
    }

    static func sheet(_ f: [NSBitmapImageRep], _ n: String, _ c: CGRect) {
        guard let first = f.first?.cgImage else { return }
        let k = CGFloat(first.width) / win.contentView!.bounds.width, w = 420, h = Int(420 * c.height / c.width), rows = (f.count + 3) / 4
        let x = CGContext(data: nil, width: w * 4, height: h * rows, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        for (i, r) in f.enumerated() { if let g = r.cgImage?.cropping(to: CGRect(x: c.minX * k, y: c.minY * k, width: c.width * k, height: c.height * k)) { x.draw(g, in: CGRect(x: i % 4 * w, y: (rows - 1 - i / 4) * h, width: w, height: h)) } }
        try? NSBitmapImageRep(cgImage: x.makeImage()!).representation(using: .jpeg, properties: [.compressionFactor: 0.8])!.write(to: out.appendingPathComponent(n + ".jpg"))
    }
}
#endif
