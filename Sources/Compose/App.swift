import SwiftUI
import AppKit
import UniformTypeIdentifiers
import ComposeCore

/// O que está aberto agora: a lista de projetos ou um álbum.
@MainActor @Observable final class AppModel {
    static let shared = AppModel()
    var editor: Editor?
    var dialog: DialogKind?
    var problem: String?
    /// `.acp` é o formato de agora; os `.lamina` antigos continuam abrindo.
    static let kinds = ["acp", "lamina"]
    static func isProject(_ u: URL) -> Bool { kinds.contains(u.pathExtension.lowercased()) }

    /// Cópia encontrada para um projeto danificado, à espera da resposta da pessoa.
    var rescue: (url: URL, copy: Project)?
    var splash = true { didSet { if !splash { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.offerWelcome() } } } }
    /// Pergunta da primeira vez: língua e tema.
    var welcome = false
    var tour: Tour?
    /// Pediu para sair com a exportação no meio; e já confirmou.
    var quitting = false
    @ObservationIgnored var leaving = false
    /// Para onde voltar quando as Preferências foram abertas de dentro de outra janela.
    @ObservationIgnored private var back: DialogKind?

    /// Só sai do álbum atual depois que o novo abriu de verdade.
    func open(_ u: URL) {
        guard Self.isProject(u) else { problem = tr("Este arquivo não é um projeto de álbum."); return }
        if let e = editor, e.url.standardizedFileURL == u.standardizedFileURL { hide(); return }
        do {
            var p = try Project.load(u), found = false
            if let q = Backups.unsaved(u, than: p) { p = q; found = true }
            guard leave() else { return }
            withAnimation(Motion.open) { editor = Editor(project: p, url: u); dialog = nil }
            if found { editor?.saveNow(); editor?.say(tr("Recuperei mudanças que não tinham chegado ao disco.")) }
            tour = nil; DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.offerTour() }
        } catch ProjectError.newer { problem = tr("Este projeto foi feito numa versão mais nova do app. Atualize o app para abrir.")
        } catch {
            guard FileManager.default.fileExists(atPath: u.path) else { problem = tr("O projeto não foi encontrado. Confira se o disco está conectado."); return }
            if let c = Backups.rescue(u) { rescue = (u, c) } else { problem = tr("Este projeto não pôde ser aberto. O arquivo está danificado e não há cópia dele neste Mac.") }
        }
    }
    /// Abre a cópia. O arquivo danificado fica ao lado, com outro nome.
    func acceptRescue() {
        guard let (u, c) = rescue else { return }
        rescue = nil
        let old = Exporter.freshFolder(in: u.deletingLastPathComponent(), name: u.deletingPathExtension().lastPathComponent + tr(" (danificado).") + u.pathExtension)
        do { try FileManager.default.moveItem(at: u, to: old); try c.save(u); open(u); editor?.say(tr("Projeto recuperado.")) } catch { problem = tr("Não foi possível gravar a cópia recuperada. Confira se o disco está conectado e tem espaço.") }
    }
    var rescueText: String {
        guard let c = rescue?.copy else { return "" }
        return tr("O arquivo está danificado, mas tenho uma cópia neste Mac de \(c.modified.formatted(.dateTime.day().month(.wide).hour().minute().locale(Language.locale))), com \(c.spreads.count) lâminas. O arquivo danificado será guardado ao lado.")
    }
    /// Sai do projeto atual com tudo gravado.
    @discardableResult func leave() -> Bool {
        guard let e = editor else { return true }
        Palette.shared.close()
        if e.exporting { e.say(tr("Espere a exportação terminar, ou cancele no topo.")); return false }
        e.shut()
        if e.unsaved { problem = tr("O disco do projeto não está respondendo. Suas mudanças ficaram guardadas neste Mac e voltam quando você abrir o projeto de novo.") }
        return true
    }
    func pickProject() {
        let p = NSOpenPanel(); p.allowedContentTypes = Self.kinds.compactMap { UTType(filenameExtension: $0) }; p.prompt = tr("Abrir")
        if p.runModal() == .OK, let u = p.url { open(u) }
    }
    func close() { guard leave() else { return }; withAnimation(Motion.open) { editor = nil; dialog = nil } }
    func show(_ d: DialogKind) {
        guard !welcome else { return }
        // Janelas que dependem de um álbum aberto não aparecem vazias.
        switch d {
        case .montagem: guard let e = editor else { return }; if e.shots.isEmpty { e.say(tr("Importe as fotos primeiro.")); return }
        case .exportar: guard let e = editor, !e.spreads.isEmpty else { return }; if e.task != nil { e.say(tr("Espere a tarefa atual terminar.")); return }
        case .versoes: guard editor != nil else { return }
        case .limpar: guard editor?.spreads.isEmpty == false else { return }
        default: break
        }
        if case .preferencias = d, dialog == .exportar { back = .exportar } else { back = nil }
        tour = nil; Tips.shared.hide(); Pops.shared.close(); withAnimation(Motion.open) { dialog = d }
    }
    func hide() { Pops.shared.close(); if dialog == .novo { Palette.shared.close() }; let b = back; back = nil; withAnimation(Motion.close) { dialog = b } }
    /// O álbum que recebe os comandos do menu. Com uma janela aberta por cima, nenhum.
    var live: Editor? { dialog == nil && !splash && notice == nil && tour == nil && !welcome ? editor : nil }
}

final class Delegate: NSObject, NSApplicationDelegate {
    private var monitors: [Any] = []
    @MainActor static weak var window: NSWindow?
    func applicationWillFinishLaunching(_ n: Notification) {
        // As barras de rolagem flutuam: não empurram o conteúdo quando aparecem.
        UserDefaults.standard.register(defaults: ["AppleShowScrollBars": "WhenScrolling"])
        UserDefaults.standard.set("WhenScrolling", forKey: "AppleShowScrollBars")
    }
    func applicationDidFinishLaunching(_ n: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        MainActor.assumeIsolated { Updates.shared.watch() }
        DispatchQueue.main.async {
            // Lembra o tamanho da janela; na primeira vez, ocupa a tela.
            guard let w = NSApp.windows.first(where: { $0.styleMask.contains(.resizable) }) else { return }
            Delegate.window = w
            if !w.setFrameUsingName("janela"), let s = w.screen ?? NSScreen.main { w.setFrame(s.visibleFrame, display: true) }
            w.setFrameAutosaveName("janela")
        }
        #if ROTEIRO
        if Files.test != nil { Task { @MainActor in await Script.run() } } else if Motion.slow > 1 { Task { @MainActor in await Script.slowly() } }
        #endif
        monitors.append(NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in MainActor.assumeIsolated { Keys.handle(e) ? nil : e } } as Any)
        monitors.append(NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { e in
            MainActor.assumeIsolated { Tips.shared.hide(); guard let w = e.window, w === Delegate.window, let h = w.contentView?.bounds.height else { return e }
                // Clicar fora de um campo termina a digitação, e as setas voltam a valer para a lâmina.
                if e.type == .leftMouseDown, w.firstResponder is NSText, let hit = w.contentView?.superview?.hitTest(e.locationInWindow), !(hit is NSText), !(hit is NSTextField) { w.makeFirstResponder(nil) }
                return Pops.shared.click(e, at: CGPoint(x: e.locationInWindow.x, y: h - e.locationInWindow.y)) ? nil : e }
        } as Any)
        NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Pops.shared.close() } }
        // Se o sistema interromper um arrasto no meio, ele não fica preso na tela.
        monitors.append(NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) { e in DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { MainActor.assumeIsolated { if DragState.shared.on, NSEvent.pressedMouseButtons & 1 == 0 { DragState.shared.cancel() } } }; return e } as Any)
        let ws = NSWorkspace.shared.notificationCenter
        for n in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] { ws.addObserver(forName: n, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Disk.shared.tick += 1; AppModel.shared.editor?.check() } } }
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { AppModel.shared.editor?.check(); Updates.shared.look(every: 900) } }
        monitors.append(NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { e in MainActor.assumeIsolated { Keys.wheel(e) ? nil : e } } as Any)
    }
    func application(_ a: NSApplication, open urls: [URL]) { if let u = urls.first { MainActor.assumeIsolated { AppModel.shared.open(u) } } }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
    func applicationShouldTerminate(_ s: NSApplication) -> NSApplication.TerminateReply {
        MainActor.assumeIsolated {
            guard let e = AppModel.shared.editor, e.exporting else { return .terminateNow }
            if AppModel.shared.leaving { return .terminateNow }
            AppModel.shared.quitting = true; return .terminateCancel
        }
    }
    func applicationWillTerminate(_ n: Notification) { MainActor.assumeIsolated { AppModel.shared.editor?.shut() } }
}

@MainActor enum Keys {
    private static var turned = Date.distantPast
    static func handle(_ ev: NSEvent) -> Bool {
        let m = AppModel.shared
        // Seletor de pasta, paleta de cores e avisos recebem as próprias teclas.
        guard NSApp.modalWindow == nil, ev.window == nil || ev.window === Delegate.window else { return false }
        Tips.shared.hide()
        if let c = Shortcuts.shared.capture { c(ev); return true }
        if let n = m.notice {
            // Confirmar uma ação pede um clique; um aviso simples aceita Return.
            if ev.keyCode == 53 || n.action == nil && [36, 76].contains(ev.keyCode) { n.close(); return true }
            return !ev.modifierFlags.contains(.command)
        }
        if m.welcome { if [36, 76, 53].contains(ev.keyCode) { m.endWelcome() }; return !ev.modifierFlags.contains(.command) }
        if m.tour != nil, !ev.modifierFlags.contains(.command) {
            switch ev.keyCode { case 53: m.endTour(skip: true); case 36, 49, 76, 124: m.moveTour(1); case 123: m.moveTour(-1); default: break }
            return true
        }
        if Pops.shared.pop != nil { return Pops.shared.key(ev) }
        if m.splash { m.splash = false; return !ev.modifierFlags.contains(.command) }
        if ev.keyCode == 53 {
            if DragState.shared.on { DragState.shared.cancel(); return true }
            if m.dialog != nil { m.hide(); return true }
            if let w = ev.window, w.firstResponder is NSText { w.makeFirstResponder(nil); return true }
        }
        guard m.dialog == nil, let e = m.editor, !(ev.window?.firstResponder is NSText), ev.window?.attachedSheet == nil else { return false }
        let f = ev.modifierFlags.intersection([.command, .shift, .option, .control]), ch = ev.charactersIgnoringModifiers?.lowercased() ?? ""
        if ev.keyCode == 53 {
            if e.quickLook != nil { withAnimation(Motion.close) { e.quickLook = nil } }
            else if e.libraryOpen { e.closeLibrary() }
            else if e.panning != nil { withAnimation(Motion.hover) { e.panning = nil } }
            else if e.mode != .montar { e.enter(.montar) }
            else { withAnimation(Motion.hover) { e.selection = []; e.picked = []; e.textSelection = nil } }
            return true
        }
        if f == .command, ev.keyCode == 126 { e.add(e.filtered.filter { e.picked.contains($0.id) }.map(\.id), to: e.active); return true }
        guard f.isEmpty || f == .shift || f == .option else { return false }
        if e.quickLook != nil { if ev.keyCode == 49 { withAnimation(Motion.close) { e.quickLook = nil } }; return true }
        if e.mode == .editar, let s = e.current, [123, 124, 125, 126].contains(ev.keyCode) {
            var r: [UUID: CGRect] = [:]
            for i in s.items where e.selection.contains(i.id) { r[i.id] = i.rect }
            for t in s.texts where t.id == e.textSelection { r[t.id] = t.rect }
            if !r.isEmpty {
                let d = (f == .shift ? 10 : 1) / CGFloat(e.spec.pixelHeight), x = ev.keyCode == 123 ? -d : ev.keyCode == 124 ? d : 0, y = ev.keyCode == 126 ? -d : ev.keyCode == 125 ? d : 0
                e.setRects(r.mapValues { $0.offsetBy(dx: x, dy: y) }, key: "seta"); return true
            }
        }
        switch ev.keyCode {
        case 123, 124:
            // Com a tecla segurada no Ver, as lâminas viram num ritmo constante, uma atrás da outra.
            if e.mode == .ver, ev.isARepeat { if Date().timeIntervalSince(turned) < Leaf.pace { return true } }
            turned = Date(); e.go(e.active + (ev.keyCode == 124 ? 1 : -1))
        case 125: if e.mode == .montar { e.step(1) }
        case 126: if e.mode == .montar { e.step(-1) }
        case 36, 76: e.enter(e.mode == .editar ? .montar : .editar)
        case 49:
            if e.mode != .ver, let p = e.selectedItem?.photoID ?? e.picked.first, e.photoMap[p]?.phrase == nil { withAnimation(Motion.open) { e.quickLook = p } }
            else { e.enter(e.mode == .ver ? .montar : .ver) }
        case 51, 117:
            if e.mode == .ver { return true }
            if let t = e.textSelection { e.removeText(t) } else if !e.selection.isEmpty { e.remove(e.selection) } else { return false }
        default:
            let cut = Shortcuts.shared.command(ch)
            if e.mode != .ver, !ev.isARepeat, !e.libraryOpen {
                switch cut { case .fotos: e.toggleBrowser(); return true; case .painel: e.toggleInspector(); return true; case .timeline where e.mode == .montar: e.toggleTimeline(); return true; default: break }
            }
            guard e.mode == .montar else { return false }
            switch cut {
            case .esquerdaAnterior: e.stepPage(.left, -1)
            case .esquerdaProximo: e.stepPage(.left, 1)
            case .direitaAnterior: e.stepPage(.right, -1)
            case .direitaProximo: e.stepPage(.right, 1)
            case .layouts: e.libraryOpen ? e.closeLibrary() : e.openLibrary()
            default: return false
            }
        }
        return true
    }

    private static var sum: CGFloat = 0, rolled = Date.distantPast
    static func wheel(_ ev: NSEvent) -> Bool {
        let m = AppModel.shared; Tips.shared.hide()
        if m.tour != nil || m.notice != nil || m.welcome { return true }
        // Rolar dentro do menu rola a lista dele; fora, fecha.
        if Pops.shared.pop != nil, let v = ev.window?.contentView { if Pops.shared.frame.contains(CGPoint(x: ev.locationInWindow.x, y: v.bounds.height - ev.locationInWindow.y)) { return false }; Pops.shared.close() }
        guard m.dialog == nil, !m.splash, let e = m.editor, e.quickLook == nil, ev.window === Delegate.window, let v = ev.window?.contentView, ev.window?.isMainWindow == true || ev.window?.isKeyWindow == true else { return false }
        let p = CGPoint(x: ev.locationInWindow.x, y: v.bounds.height - ev.locationInWindow.y)
        let k: CGFloat = ev.hasPreciseScrollingDeltas ? 1 : 12
        let d = (abs(ev.scrollingDeltaX) > abs(ev.scrollingDeltaY) ? ev.scrollingDeltaX : ev.scrollingDeltaY) * k
        if e.mode == .ver {
            // Rolar passa as lâminas, uma de cada vez.
            if ev.phase == .began || Date().timeIntervalSince(rolled) > 0.6 { sum = 0 }
            sum += d; guard ev.momentumPhase.isEmpty, abs(sum) > 50, Date().timeIntervalSince(rolled) > 0.3 else { return true }
            rolled = Date(); let n = e.active + (sum < 0 ? 1 : -1); sum = 0; if e.spreads.indices.contains(n) { e.go(n) }; return true
        }
        if e.mode == .montar, Geo.shared.canvas.contains(p) {
            if e.panning != nil, let id = e.panning {
                e.updateItem(id, key: "zoom") { $0.crop.scale = min(4, max(1, $0.crop.scale * (1 + min(0.05, max(-0.05, ev.scrollingDeltaY * k * 0.004))))) }; return true
            }
            if e.libraryOpen { return true }
            e.wheel(-d * Prefs.shared.wheel / (Geo.CanvasMetrics(size: Geo.shared.canvas.size, W: e.spec.W, scroll: 0).sw + Geo.CanvasMetrics.gap)); return true
        }
        if e.mode == .montar, e.showTimeline, Geo.shared.timeline.contains(p) {
            let t = Geo.TimelineMetrics(e), base = t.offset(e, Geo.shared.timeline.width) - e.timelineScroll, w = Geo.shared.timeline.width
            e.timelineScroll = min(max(e.timelineScroll + d * Prefs.shared.wheel, w / 2 - t.width - base), w / 2 - base); return true
        }
        return false
    }
}

@main struct LaminaApp: App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate
    @State private var m = AppModel.shared
    init() { Tongue.load() }
    var body: some Scene {
        Window("Auri Compose", id: "main") {
            Root().frame(minWidth: 1120, minHeight: 700)
        }
        .windowStyle(.hiddenTitleBar).defaultSize(width: 1500, height: 940)
        .commands {
            CommandGroup(replacing: .appInfo) { Button(tr("Sobre o Auri Compose")) { m.show(.preferencias(.sobre)) } }
            CommandGroup(replacing: .appSettings) { Button(tr("Preferências…")) { m.show(.preferencias(.geral)) }.keyboardShortcut(",") }
            CommandGroup(replacing: .newItem) {
                Button(tr("Novo projeto…")) { m.show(.novo) }.keyboardShortcut("n")
                Button(tr("Abrir…")) { m.pickProject() }.keyboardShortcut("o")
                Divider()
                Button(tr("Importar fotos…")) { m.editor?.pickFiles() }.keyboardShortcut("i").disabled(m.editor == nil)
                Button(tr("Exportar…")) { m.show(.exportar) }.keyboardShortcut("e", modifiers: [.command, .shift]).disabled(m.editor?.spreads.isEmpty ?? true)
                Divider()
                Button(tr("Versões anteriores…")) { m.show(.versoes) }.disabled(m.editor == nil)
                Button(tr("Voltar aos projetos")) { m.close() }.keyboardShortcut("w").disabled(m.editor == nil)
            }
            CommandGroup(replacing: .saveItem) { Button(tr("Salvar agora")) { m.editor?.saveNow(); m.editor?.say(tr("Projeto salvo.")) }.keyboardShortcut("s").disabled(m.editor == nil) }
            CommandGroup(replacing: .undoRedo) {
                Button(tr("Desfazer")) { if let t = NSApp.keyWindow?.firstResponder as? NSText { t.undoManager?.undo() } else { m.live?.undo() } }.keyboardShortcut("z")
                Button(tr("Refazer")) { if let t = NSApp.keyWindow?.firstResponder as? NSText { t.undoManager?.redo() } else { m.live?.redo() } }.keyboardShortcut("z", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .textEditing) {
                Button(tr("Selecionar todas as fotos")) { if let t = NSApp.keyWindow?.firstResponder as? NSText { t.selectAll(nil) } else if let e = m.live { e.picked = Set(e.filtered.map(\.id)) } }.keyboardShortcut("a")
                Button(tr("Copiar nomes das fotos usadas")) {
                    guard let e = m.editor else { return }
                    NSPasteboard.general.clearContents(); NSPasteboard.general.setString(e.shots.filter { e.useCount[$0.id] != nil }.map(\.name).joined(separator: ", "), forType: .string); e.say(tr("Nomes copiados. Cole na busca do Lightroom."))
                }.disabled(m.editor == nil)
            }
            CommandMenu(tr("Lâmina")) {
                Button(tr("Biblioteca de layouts")) { m.live.map { $0.libraryOpen ? $0.closeLibrary() : $0.openLibrary() } }.keyboardShortcut("l")
                Button(tr("Duplicar")) { m.live.map { $0.duplicate($0.active) } }.keyboardShortcut("d")
                Button(tr("Lâmina em branco depois desta")) { m.live.map { $0.blankSpread(at: $0.active + 1) } }
                Divider()
                Button(tr("Montagem automática…")) { m.show(.montagem) }.keyboardShortcut("r").disabled(m.editor == nil)
                Divider()
                Button(tr("Limpar lâmina")) { m.live?.clearSpread() }.disabled(m.editor == nil)
                Button(tr("Limpar o álbum inteiro…")) { m.show(.limpar) }.disabled(m.editor?.spreads.isEmpty ?? true)
                Divider()
                Button(tr("Apagar lâmina")) { if let t = NSApp.keyWindow?.firstResponder as? NSText { t.deleteToBeginningOfLine(nil) } else if let e = m.live, e.mode != .ver { e.removeSpread(e.active) } }.keyboardShortcut(.delete)
            }
            CommandGroup(replacing: .help) { Button(tr("Guia do Auri Compose")) { m.startTour() }.disabled(m.splash || m.notice != nil || m.welcome) }
            CommandGroup(before: .toolbar) {
                Picker(tr("Tema"), selection: Binding(get: { ThemeStore.shared.theme }, set: { ThemeStore.shared.theme = $0 })) { ForEach(Theme.allCases, id: \.self) { Text($0.title).tag($0) } }
                Button(tr("Mostrar ou esconder fotos  (\(Shortcuts.shared.show(.fotos)))")) { m.editor?.toggleBrowser() }.keyboardShortcut("1", modifiers: [.command, .option])
                Button(tr("Mostrar ou esconder timeline  (\(Shortcuts.shared.show(.timeline)))")) { m.editor?.toggleTimeline() }.keyboardShortcut("3", modifiers: [.command, .option])
                Button(tr("Mostrar ou esconder painel  (\(Shortcuts.shared.show(.painel)))")) { m.editor?.toggleInspector() }.keyboardShortcut("2", modifiers: [.command, .option])
            }
        }
    }
}

struct Root: View {
    @State private var m = AppModel.shared
    @State private var dropOver = false
    var body: some View {
        ZStack {
            Mira.bg.background { WindowSetup() }
            ZStack { if let e = m.editor { EditorView(e: e).id(ObjectIdentifier(e)).transition(.opacity) } else { HomeView().transition(.opacity) } }
                .overlayPreferenceValue(Spots.self) { s in TourLayer(spots: s) }
            if let d = m.dialog {
                Mira.veil.onTapGesture { m.hide() }.transition(.opacity)
                Group {
                    switch d {
                    case .novo: NewDialog()
                    case .exportar: if let e = m.editor { ExportDialog(e: e) }
                    case .montagem: if let e = m.editor { AssemblyDialog(e: e) }
                    case .versoes: if let e = m.editor { VersionsDialog(e: e) }
                    case .limpar: if let e = m.editor { ClearDialog(e: e) }
                    case .preferencias(let t): PrefsDialog(tab: t)
                    }
                }.transition(.dialog)
            }
            ZStack { if m.welcome { Mira.veil.transition(.opacity); WelcomeView().transition(.dialog) } }.zIndex(7)
            ZStack { if let n = m.notice { Mira.veil.onTapGesture(perform: n.close).transition(.opacity); NoticeView(n: n).id(n.id).transition(.dialog) } }.animation(Motion.open, value: m.notice?.id).zIndex(8)
            PopLayer().zIndex(9)
            TipLayer().zIndex(11)
            if m.splash { Splash { m.splash = false }.zIndex(10) }
            if dropOver { RoundedRectangle(cornerRadius: 12).strokeBorder(Mira.red, lineWidth: 2).padding(6).allowsHitTesting(false).transition(.opacity) }
        }
        .coordinateSpace(.named("root")).ignoresSafeArea()
        .preferredColorScheme(Mira.isLight ? .light : .dark).tint(Mira.t1)
        .dropDestination(for: URL.self) { urls, _ in
            if let p = urls.first(where: { AppModel.isProject($0) }) { m.open(p); return true }
            guard let e = m.editor else { m.show(.novo); return false }
            e.addFiles(urls); return true
        } isTargeted: { v in withAnimation(Motion.hover) { dropOver = v } }
    }
}

extension View {
    /// Guarda a posição da área na janela, para o arrasto saber onde está.
    func track(_ k: ReferenceWritableKeyPath<Geo, CGRect>) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .named("root")) } action: { Geo.shared[keyPath: k] = $0 }
    }
}
