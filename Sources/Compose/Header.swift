import SwiftUI
import ComposeCore
import AppKit

/// O cabeçalho da janela: 52 de altura, com os três botões do macOS no meio dele, como no Select.
struct WindowHeader<C: View>: View {
    /// A tela com seta de voltar encosta um pouco mais: a seta já tem a própria folga.
    var lead: CGFloat = 94
    @ViewBuilder var content: C
    @State private var w = WindowState.shared
    var body: some View {
        HStack(spacing: 10) { content }.padding(.leading, w.full ? lead - 78 : lead).padding(.trailing, 14)
            .frame(maxWidth: .infinity, alignment: .leading).frame(height: WindowState.header)
            .background { Mira.panel.titleBar().accessibilityHidden(true) }.overlay(alignment: .bottom) { Knurl() }
    }
}

@MainActor @Observable final class WindowState {
    static let shared = WindowState()
    static let header: CGFloat = 52
    var full = false
}

/// Deixa os três botões do sistema na altura do nosso cabeçalho.
struct WindowSetup: NSViewRepresentable {
    final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let w = window else { return }
            w.titleVisibility = .hidden; w.titlebarAppearsTransparent = true; w.titlebarSeparatorStyle = .none; w.styleMask.insert(.fullSizeContentView)
            bar(); insets()
            // Fechar a janela é sair do app. Passando por aqui, a pergunta da exportação vem antes de a janela sumir.
            if let b = w.standardWindowButton(.closeButton) { b.target = NSApp; b.action = #selector(NSApplication.terminate(_:)) }
            let c = NotificationCenter.default
            c.addObserver(self, selector: #selector(enter), name: NSWindow.willEnterFullScreenNotification, object: w)
            c.addObserver(self, selector: #selector(exit), name: NSWindow.willExitFullScreenNotification, object: w)
            c.addObserver(self, selector: #selector(bar), name: NSWindow.didExitFullScreenNotification, object: w)
        }
        /// Uma barra de ferramentas vazia deixa a faixa do sistema com a altura do cabeçalho. Escondida na tela cheia, é refeita na saída.
        @objc private func bar() { let b = NSToolbar(identifier: "topo"); b.allowsUserCustomization = false; window?.toolbar = b; window?.toolbarStyle = .unified }
        /// A faixa do sistema não conta como margem: o cabeçalho é nosso.
        private func insets() { guard let w = window, let v = w.contentView else { return }; v.additionalSafeAreaInsets.top = WindowState.shared.full ? 0 : -(w.frame.height - w.contentLayoutRect.height) }
        @objc private func enter() { window?.toolbar = nil; WindowState.shared.full = true; insets() }
        @objc private func exit() { WindowState.shared.full = false; insets() }
    }
    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ v: Probe, context: Context) {}
}

/// Rodapé fino, com totais.
struct FootBar<C: View>: View {
    var side: CGFloat = 14
    @ViewBuilder var content: C
    var body: some View {
        HStack(spacing: 24) { content }.font(.mono(11)).foregroundStyle(Mira.mute).lineLimit(1).padding(.horizontal, side).frame(maxWidth: .infinity).frame(height: 34)
            .background(Mira.panel).overlay(alignment: .top) { Rectangle().fill(Mira.line).frame(height: 1) }
    }
}

/// Os discos ligados onde há álbuns, com o espaço livre.
struct DiskList: View {
    struct Item: Identifiable, Sendable { let id: String, name: String, free: Int64, total: Int64 }
    var paths: [String]
    @State private var list: [Item] = []
    @State private var disk = Disk.shared
    var body: some View {
        HStack(spacing: 24) {
            ForEach(list) { d in
                HStack(spacing: 10) {
                    Text(d.name).font(.ui(11)).foregroundStyle(Mira.t2)
                    ZStack(alignment: .leading) { RoundedRectangle(cornerRadius: 1.5).fill(Mira.line2); RoundedRectangle(cornerRadius: 1.5).fill(Mira.t1).frame(width: 60 * (1 - CGFloat(d.free) / CGFloat(max(1, d.total)))) }.frame(width: 60, height: 3)
                    Text(tr("\(d.free.formatted(.byteCount(style: .file).locale(Language.locale))) livres"))
                }.accessibilityElement(children: .combine)
            }
        }.task(id: "\(disk.tick)|\(paths.count)") { let p = paths; list = await Task.detached(priority: .utility) { Self.read(p) }.value }
    }
    nonisolated static func read(_ paths: [String]) -> [Item] {
        var out: [Item] = []
        for p in paths + [NSHomeDirectory()] {
            guard let v = try? URL(fileURLWithPath: p).resourceValues(forKeys: [.volumeURLKey, .volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey]), let u = v.volume, let t = v.volumeTotalCapacity, let f = v.volumeAvailableCapacity, !out.contains(where: { $0.id == u.path }) else { continue }
            out.append(Item(id: u.path, name: v.volumeName ?? tr("Disco"), free: Int64(f), total: Int64(t)))
        }
        return Array(out.prefix(4))
    }
}
