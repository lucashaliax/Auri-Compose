import SwiftUI
import ComposeCore

/// Os atalhos de uma tecla que a pessoa pode trocar.
enum Shortcut: String, CaseIterable {
    case fotos, timeline, painel, layouts, esquerdaAnterior, esquerdaProximo, direitaAnterior, direitaProximo
    var title: String {
        switch self {
        case .fotos: tr("Mostrar ou esconder fotos"); case .timeline: tr("Mostrar ou esconder timeline"); case .painel: tr("Mostrar ou esconder painel"); case .layouts: tr("Biblioteca de layouts")
        case .esquerdaAnterior: tr("Página esquerda: anterior"); case .esquerdaProximo: tr("Página esquerda: próximo"); case .direitaAnterior: tr("Página direita: anterior"); case .direitaProximo: tr("Página direita: próximo")
        }
    }
    var standard: String { switch self { case .fotos: "r"; case .timeline: "t"; case .painel: "i"; case .layouts: "l"; case .esquerdaAnterior: "q"; case .esquerdaProximo: "a"; case .direitaAnterior: "w"; case .direitaProximo: "s" } }
}

@MainActor @Observable final class Shortcuts {
    static let shared = Shortcuts()
    /// Só o que difere do padrão. Vazio quer dizer sem tecla.
    private var changed = UserDefaults.standard.dictionary(forKey: "atalhos") as? [String: String] ?? [:] { didSet { UserDefaults.standard.set(changed, forKey: "atalhos") } }
    /// Quem espera a próxima tecla, nas Preferências.
    @ObservationIgnored var capture: ((NSEvent) -> Void)?

    subscript(_ s: Shortcut) -> String { changed[s.rawValue] ?? s.standard }
    /// Como aparece na tela.
    func show(_ s: Shortcut) -> String { self[s].uppercased() }
    func command(_ key: String) -> Shortcut? { key.isEmpty ? nil : Shortcut.allCases.first { self[$0] == key } }
    var isStandard: Bool { changed.isEmpty }
    func restore() { changed = [:] }
    /// Devolve quem já usa a tecla, se houver, e então não muda nada.
    func set(_ s: Shortcut, _ key: String) -> Shortcut? {
        if let o = command(key), o != s { return o }
        changed[s.rawValue] = key == s.standard ? nil : key; return nil
    }
    /// Letra, número ou sinal, sem ⌘, ⌃ nem ⌥. Setas, Return, espaço e Esc são do app.
    static func read(_ e: NSEvent) -> String? {
        guard e.modifierFlags.intersection([.command, .control, .option]).isEmpty, let c = e.charactersIgnoringModifiers?.lowercased(), c.count == 1, let u = c.unicodeScalars.first, u.value > 32, u.value != 127, !(0xF700...0xF8FF).contains(u.value) else { return nil }
        return c
    }
}

struct ShortcutPrefs: View {
    @State private var keys = Shortcuts.shared
    @State private var waiting: Shortcut?
    @State private var note = ""
    private static var fixed: [(String, String)] { [(tr("Layout anterior e próximo"), "↑ ↓"), (tr("Lâmina anterior e próxima"), "← →"), (tr("Editar a lâmina"), "Return"), (tr("Ver o álbum ou a foto"), tr("Espaço##tecla")), (tr("Tirar da lâmina"), "Del"), (tr("Voltar ou fechar"), "Esc")] }
    var body: some View {
        let all = Shortcut.allCases
        VStack(alignment: .leading, spacing: 14) {
            Text(note.isEmpty ? tr("Clique numa tecla e aperte a nova.") : note).font(.ui(12)).foregroundStyle(note.isEmpty || waiting != nil ? Mira.mute : Mira.t1).lineLimit(1)
            HStack(alignment: .top, spacing: 28) { column(Array(all[..<4])); column(Array(all[4...])) }
            Rectangle().fill(Mira.line).frame(height: 1)
            SectionLabel(tr("Sempre iguais"))
            HStack(alignment: .top, spacing: 28) { fixed(Array(Self.fixed[..<3])); fixed(Array(Self.fixed[3...])) }
        }.onDisappear { keys.capture = nil }
    }
    private func cap(_ s: String, _ on: Bool, _ faint: Bool) -> some View {
        Text(s).font(.mono(11, .medium)).foregroundStyle(faint ? Mira.dim : Mira.t1).padding(.horizontal, 8).frame(minWidth: 26, minHeight: 21)
            .background(RoundedRectangle(cornerRadius: 4).fill(Mira.lcd)).overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(on ? Mira.t1 : Mira.line2))
    }
    private func fixed(_ l: [(String, String)]) -> some View {
        VStack(spacing: 2) { ForEach(l, id: \.0) { t, k in HStack { Text(t).font(.ui(12)).foregroundStyle(Mira.mute); Spacer(); Text(k).font(.mono(11)).foregroundStyle(Mira.mute) }.padding(.horizontal, 8).frame(height: 26) } }.frame(maxWidth: .infinity)
    }
    private func column(_ l: [Shortcut]) -> some View {
        VStack(spacing: 2) {
            ForEach(l, id: \.self) { s in
                let on = waiting == s, k = keys.show(s)
                Button { on ? stop() : ask(s) } label: { HStack { Text(s.title).font(.ui(12)).foregroundStyle(Mira.t1).lineLimit(1); Spacer(minLength: 6); cap(on ? tr("Aperte") : k.isEmpty ? tr("Sem") : k, on, k.isEmpty && !on) }.padding(.horizontal, 8).frame(height: 30) }
                    .buttonStyle(LineButton()).accessibilityLabel("\(s.title): \(k.isEmpty ? tr("sem tecla") : k)").accessibilityHint(tr("Troca a tecla"))
            }
        }.frame(maxWidth: .infinity)
    }
    private func stop() { waiting = nil; note = ""; keys.capture = nil }
    private func ask(_ s: Shortcut) {
        waiting = s; note = tr("Aperte a nova tecla. Esc cancela, Delete deixa sem tecla.")
        keys.capture = { e in
            if e.keyCode == 53 { return stop() }
            guard let k = e.keyCode == 51 || e.keyCode == 117 ? "" : Shortcuts.read(e) else { note = tr("Esta tecla não pode ser usada. Tente outra."); return }
            let o = keys.set(s, k); stop()
            if let o { note = tr("\(k.uppercased()) já é de “\(o.title)”. Troque aquela primeiro.") }
        }
    }
}
