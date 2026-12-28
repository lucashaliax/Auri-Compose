import SwiftUI
import ComposeCore

/// A língua do app, guardada neste Mac. Sem escolha, segue a do sistema: português ou inglês.
enum Tongue {
    static func load() {
        #if ROTEIRO
        if let l = ProcessInfo.processInfo.environment["COMPOSE_LINGUA"] { Language.shared.current = l == "en" ? .english : .portugues; return }
        #endif
        let saved = UserDefaults.standard.string(forKey: "lingua").flatMap(AppLanguage.init(rawValue:))
        Language.shared.current = saved ?? (Locale.preferredLanguages.first?.hasPrefix("pt") == false ? .english : .portugues)
    }
    static func set(_ l: AppLanguage) {
        Language.shared.current = l
        UserDefaults.standard.set(l.rawValue, forKey: "lingua")
        // As janelas do macOS, como a de escolher arquivos, acompanham na próxima abertura.
        UserDefaults.standard.set([l == .english ? "en" : "pt-BR"], forKey: "AppleLanguages")
    }
    static var binding: Binding<AppLanguage> { Binding(get: { Language.shared.current }, set: { set($0) }) }
}

extension AppModel {
    /// Uma vez só: língua e tema, antes do guia.
    func offerWelcome() {
        guard Files.test == nil else { return }
        if UserDefaults.standard.bool(forKey: "escolheu") { offerTour() } else { withAnimation(Motion.open) { welcome = true } }
    }
    func endWelcome() {
        guard welcome else { return }
        Tongue.set(Language.shared.current); ThemeStore.shared.theme = ThemeStore.shared.theme
        if Files.test == nil { UserDefaults.standard.set(true, forKey: "escolheu") }
        withAnimation(Motion.close) { welcome = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.offerTour() }
    }
}

struct WelcomeView: View {
    var body: some View {
        DialogFrame(title: tr("Antes de começar"), width: 520, close: AppModel.shared.endWelcome) {
            VStack(alignment: .leading, spacing: 20) {
                Text(tr("Escolha a língua e o tema. Dá para mudar depois, em Preferências.")).font(.ui(12)).foregroundStyle(Mira.t2)
                VStack(alignment: .leading, spacing: 9) { SectionLabel(tr("Língua")); Seg(items: AppLanguage.allCases.map { ($0, $0.rawValue) }, value: Tongue.binding, fill: true) }
                VStack(alignment: .leading, spacing: 9) { SectionLabel(tr("Tema")); HStack(spacing: 12) { ForEach(Theme.allCases, id: \.self) { ThemeCard(theme: $0) } } }
            }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
        } footer: { Spacer(); Button(tr("Continuar"), action: AppModel.shared.endWelcome).buttonStyle(MainButton()) }
            .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
    }
}

/// Um tema em miniatura. "Sistema" mostra os dois.
struct ThemeCard: View {
    var theme: Theme
    @State private var over = false
    var body: some View {
        let on = ThemeStore.shared.theme == theme
        Button { withAnimation(Motion.open) { ThemeStore.shared.theme = theme } } label: {
            VStack(spacing: 9) {
                ZStack {
                    mini(light: theme == .claro)
                    if theme == .sistema { mini(light: true).mask(alignment: .trailing) { GeometryReader { g in Rectangle().frame(width: g.size.width / 2).frame(maxWidth: .infinity, alignment: .trailing) } } }
                }.frame(height: 88).clipShape(RoundedRectangle(cornerRadius: 6)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(on ? Mira.t1 : Mira.line2, lineWidth: on ? 2 : 1))
                Text(theme.title).font(.ui(12, on ? .semibold : .medium)).foregroundStyle(on || over ? Mira.t1 : Mira.mute)
            }.contentShape(Rectangle())
        }.buttonStyle(PressButton()).onHover { over = $0 }.animation(Motion.hover, value: over).frame(maxWidth: .infinity).accessibilityLabel(theme.title).accessibilityAddTraits(on ? .isSelected : [])
    }
    private func mini(light: Bool) -> some View {
        let bg = Color(hex: light ? 0xE1E2E3 : 0x2A2A28), panel = Color(hex: light ? 0xD5D6D8 : 0x31312E), line = Color(hex: light ? 0xA4A7AB : 0x52524C), ink = Color(hex: light ? 0x1B1C1D : 0xEFECE5)
        return ZStack(alignment: .top) {
            bg
            HStack(spacing: 4) { RoundedRectangle(cornerRadius: 1.5).fill(ink).frame(width: 26, height: 3); Spacer(); RoundedRectangle(cornerRadius: 2).fill(ink).frame(width: 16, height: 7) }.padding(.horizontal, 8).frame(height: 16).background(panel)
            HStack(spacing: 2) { RoundedRectangle(cornerRadius: 1).fill(line); VStack(spacing: 2) { RoundedRectangle(cornerRadius: 1).fill(line); RoundedRectangle(cornerRadius: 1).fill(line) } }.padding(6).background(.white).frame(width: 84, height: 44).padding(.top, 30)
        }
    }
}
