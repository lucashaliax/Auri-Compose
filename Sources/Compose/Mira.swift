import SwiftUI
import AppKit

// Linguagem visual "Mira", a mesma do Select.

enum Theme: String, CaseIterable { case preto, grafite, claro, sistema
    var title: String { switch self { case .preto: "Preto"; case .grafite: "Grafite"; case .claro: "Claro"; case .sistema: "Sistema" } }
}

@Observable final class ThemeStore {
    static let shared = ThemeStore()
    var theme = Theme(rawValue: UserDefaults.standard.string(forKey: "tema") ?? "") ?? .preto {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "tema") }
    }
    private var dark = ThemeStore.systemDark
    private static var systemDark: Bool { UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark" }
    /// O tema que vai para a tela. Em "Sistema", preto ou claro, conforme o macOS.
    var look: Theme { theme == .sistema ? dark ? .preto : .claro : theme }
    private init() {
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil, queue: .main) { [weak self] _ in self?.dark = Self.systemDark }
    }
}

enum Mira {
    private static func t(_ b: Int, _ g: Int, _ l: Int) -> Color {
        switch ThemeStore.shared.look { case .grafite: Color(hex: g); case .claro: Color(hex: l); default: Color(hex: b) }
    }
    static var bg: Color { t(0x0E0E0D, 0x2A2A28, 0xE1E2E3) }
    static var panel: Color { t(0x141413, 0x31312E, 0xD5D6D8) }
    static var rail: Color { t(0x121211, 0x2E2E2B, 0xDBDCDE) }
    static var raised: Color { t(0x1C1C1A, 0x3A3A37, 0xEAEBEC) }
    static var raised2: Color { t(0x252523, 0x44443F, 0xF1F2F3) }
    static var lcd: Color { t(0x0A0A09, 0x20201E, 0xECEDEE) }
    static var line: Color { t(0x242422, 0x3E3E3A, 0xC3C5C8) }
    static var line2: Color { t(0x33322F, 0x52524C, 0xA4A7AB) }
    static var t1: Color { t(0xECE9E2, 0xEFECE5, 0x1B1C1D) }
    static var t2: Color { t(0xC9C5BC, 0xD4D0C7, 0x36383A) }
    static var mute: Color { t(0xA9A59C, 0xBAB6AD, 0x55585B) }
    static var dim: Color { t(0x8D8980, 0xA9A59C, 0x6B6E72) }
    static var faint: Color { t(0x4A4945, 0x5E5D57, 0x9DA0A4) }
    static var ink: Color { t(0x121211, 0x1E1E1C, 0xF3F4F5) }
    static var pbg: Color { t(0x1A1A18, 0x353532, 0xCED0D2) }
    static var segTrack: Color { t(0x0A0A09, 0x20201E, 0xC9CBCE) }
    static var segOn: Color { t(0x252523, 0x44443F, 0xFAFAFB) }
    static var red: Color { t(0xE0352B, 0xE8483D, 0xC8302A) }
    static var veil: Color { switch ThemeStore.shared.look { case .claro: Color(hex: 0x46494D).opacity(0.5); case .grafite: .black.opacity(0.6); default: .black.opacity(0.66) } }
    static var isLight: Bool { ThemeStore.shared.look == .claro }
    static var menuShade: Color { isLight ? Color(hex: 0x141618).opacity(0.2) : .black.opacity(0.45) }
    static var dialogShade: Color { isLight ? Color(hex: 0x141618).opacity(0.28) : .black.opacity(0.7) }
    static func label(_ s: String) -> Color {
        switch s { case "vermelho": Color(hex: 0xC9574C); case "amarelo": Color(hex: 0xC9A03F); case "verde": Color(hex: 0x5F9F5C); case "azul": Color(hex: 0x4F78BE); default: Color(hex: 0x8A6BB0) }
    }
}

extension Color {
    init(hex: Int) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
    var hexValue: Int {
        guard let c = NSColor(self).usingColorSpace(.sRGB) else { return 0 }
        return Int((c.redComponent * 255).rounded()) << 16 | Int((c.greenComponent * 255).rounded()) << 8 | Int((c.blueComponent * 255).rounded())
    }
}

extension Font {
    static func ui(_ s: CGFloat, _ w: Font.Weight = .regular) -> Font { .custom("Inter Tight", fixedSize: s).weight(w) }
    static func mono(_ s: CGFloat, _ w: Font.Weight = .regular) -> Font { .custom("IBM Plex Mono", fixedSize: s).weight(w) }
}

/// Uma velocidade só, a do guia: 0,16 s para abrir e trocar, 0,11 s para fechar. A troca de layout tem a dela.
enum Motion {
    static var reduce: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    /// Só nos testes: câmera lenta, para olhar cada instante.
    static let slow: Double = {
        #if ROTEIRO
        Double(ProcessInfo.processInfo.environment["COMPOSE_LENTO"] ?? "") ?? 1
        #else
        1
        #endif
    }()
    /// Só as fotos trocando de layout na lâmina: arrancam logo e assentam devagar.
    static var move: Animation? { reduce ? nil : .timingCurve(0.25, 0.8, 0.25, 1, duration: 0.26 * slow) }
    /// Todo o resto que abre, entra ou troca de tela.
    static var open: Animation? { reduce ? nil : .easeOut(duration: 0.16 * slow) }
    static var close: Animation? { reduce ? nil : .easeIn(duration: 0.11 * slow) }
    /// Cor de fundo sob o mouse, sinais e seleção.
    static var hover: Animation? { reduce ? nil : .easeOut(duration: 0.1 * slow) }
    static var progress: Animation? { reduce ? nil : .linear(duration: 0.3 * slow) }
}

/// "1 foto", "2.300 fotos".
func count(_ n: Int, _ one: String, _ many: String) -> String { n == 1 ? "1 \(one)" : "\(num(n)) \(many)" }
func num(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "pt_BR"))) }
func dec(_ v: Double, _ d: Int = 1) -> String { v.formatted(.number.precision(.fractionLength(0...d)).locale(Locale(identifier: "pt_BR"))) }

// MARK: Componentes

struct Knurl: View {
    var body: some View {
        Canvas { c, s in
            var p = Path()
            for x in stride(from: 0, to: s.width, by: 4) { p.addRect(CGRect(x: x, y: 0, width: 1, height: s.height)) }
            c.fill(p, with: .color(Mira.line2))
        }.frame(height: 3).allowsHitTesting(false)
    }
}

struct SectionLabel: View {
    var s: String
    init(_ s: String) { self.s = s }
    var body: some View { Text(s.uppercased()).font(.ui(10, .medium)).tracking(1.6).foregroundStyle(Mira.dim).lineLimit(1) }
}

struct Dot: View { var body: some View { Circle().fill(Mira.red).frame(width: 7, height: 7) } }

/// Medidas únicas do app. Nenhum botão muda de tamanho pelo estado nem pelo texto do momento.
enum Size {
    static let control: CGFloat = 30
    /// Botões do rodapé das janelas.
    static let second: CGFloat = 132, main: CGFloat = 132
    /// Tamanho das janelas de diálogo. A de novo projeto é mais enxuta. Nenhuma muda enquanto está aberta.
    static let dialog = CGSize(width: 640, height: 396), slim = CGSize(width: 460, height: 380)
}

struct PlainButton: ButtonStyle {
    /// `bare`: sem contorno, para ações discretas.
    var on = false, width: CGFloat?, fill = false, bare = false
    @State private var over = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.ui(12, .medium)).foregroundStyle(enabled ? Mira.t1 : Mira.dim).lineLimit(1)
            .padding(.horizontal, width == nil && !fill ? 11 : 0).frame(width: width, height: Size.control).frame(maxWidth: fill ? .infinity : nil)
            .background(RoundedRectangle(cornerRadius: 6).fill(on || over && enabled ? Mira.raised2 : .clear))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(on ? Mira.t1 : bare ? .clear : Mira.line2, lineWidth: 1))
            .opacity(enabled ? c.isPressed ? 0.7 : 1 : 0.55).contentShape(Rectangle()).onHover { over = $0 }.animation(Motion.hover, value: over).animation(Motion.hover, value: enabled)
    }
}

struct MainButton: ButtonStyle {
    var width: CGFloat = Size.main
    @State private var over = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.ui(12, .semibold)).foregroundStyle(Mira.ink).lineLimit(1).minimumScaleFactor(0.85).padding(.horizontal, 8).frame(width: width, height: Size.control)
            .background(RoundedRectangle(cornerRadius: 6).fill(Mira.t1)).opacity(!enabled ? 0.4 : c.isPressed ? 0.75 : over ? 0.9 : 1).contentShape(Rectangle()).onHover { over = $0 }.animation(Motion.hover, value: over).animation(Motion.hover, value: enabled)
    }
}

/// Linha clicável e botão de ícone: a cor de fundo é de quem usa; aqui, só o apertar.
struct PressButton: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.opacity(c.isPressed ? 0.7 : 1) } }
struct LineButton: ButtonStyle {
    var on = false
    @State private var over = false
    func makeBody(configuration c: Configuration) -> some View { c.label.background(RoundedRectangle(cornerRadius: 4).fill(on || over ? Mira.raised2 : .clear)).contentShape(Rectangle()).onHover { over = $0 }.animation(Motion.hover, value: over) }
}

/// Põe tudo lado a lado com a mesma largura: a do texto mais comprido.
struct EqualRow: Layout {
    var fill = false
    private func cell(_ s: Subviews) -> CGSize { s.map { $0.sizeThatFits(.unspecified) }.reduce(.zero) { CGSize(width: max($0.width, $1.width.rounded(.up)), height: max($0.height, $1.height)) } }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { let c = cell(subviews); return CGSize(width: fill ? proposal.width ?? c.width * CGFloat(subviews.count) : c.width * CGFloat(subviews.count), height: c.height) }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var c = cell(subviews); if fill { c.width = b.width / CGFloat(max(1, subviews.count)) }
        for (i, v) in subviews.enumerated() { v.place(at: CGPoint(x: b.minX + CGFloat(i) * c.width, y: b.minY), proposal: ProposedViewSize(c)) }
    }
}

struct IconButton: View {
    var icon: Glyph, name: String, key = "", on = false, framed = true
    var action: () -> Void
    @State private var over = false
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        Button(action: action) {
            Ico(icon).foregroundStyle(enabled ? Mira.t1 : Mira.dim)
                .frame(width: Size.control, height: Size.control)
                .background(RoundedRectangle(cornerRadius: 6).fill(on || (over && enabled) ? Mira.raised2 : .clear))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(on ? Mira.t1 : framed ? Mira.line2 : .clear, lineWidth: 1))
                .opacity(enabled ? 1 : 0.55).contentShape(Rectangle())
        }.buttonStyle(PressButton()).onHover { over = $0 }.animation(Motion.hover, value: over)
            .tip(name, key).accessibilityLabel(name)
    }
}

struct Seg<T: Hashable>: View {
    var items: [(T, String)]
    @Binding var value: T
    /// Ocupa toda a largura, em partes iguais.
    var fill = false
    @Namespace private var ns
    var body: some View {
        EqualRow(fill: fill) {
            ForEach(items, id: \.0) { v, s in
                Button { withAnimation(Motion.open) { value = v } } label: {
                    Text(s).font(.ui(12, .medium)).lineLimit(1).foregroundStyle(value == v ? Mira.t1 : Mira.mute).padding(.horizontal, 11).frame(maxWidth: .infinity).frame(height: Size.control - 4)
                        .background { if value == v { RoundedRectangle(cornerRadius: 4).fill(Mira.segOn).overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Mira.isLight ? Mira.line2 : .clear)).matchedGeometryEffect(id: "on", in: ns) } }
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(value == v ? .isSelected : []).measured("aba " + s)
            }
        }.padding(2).background(RoundedRectangle(cornerRadius: 6).fill(Mira.segTrack)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Mira.line)).fixedSize(horizontal: !fill, vertical: true)
    }
}

struct Check: View {
    var name: String
    @Binding var on: Bool
    var body: some View {
        Button { on.toggle() } label: {
            HStack(spacing: 9) {
                RoundedRectangle(cornerRadius: 3).fill(on ? Mira.t1 : .clear).overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(on ? Mira.t1 : Mira.dim))
                    .overlay { if on { Ico(.check, 12, weight: 2.4).foregroundStyle(Mira.ink) } }.frame(width: 14, height: 14)
                Text(name).font(.ui(12)).foregroundStyle(Mira.t1)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).animation(Motion.hover, value: on).accessibilityValue(on ? "ligado" : "desligado")
    }
}

struct Field: View {
    var hint: String
    @Binding var text: String
    var icon: Glyph?
    /// Já abre com o cursor aqui.
    var auto = false
    @FocusState private var focus: Bool
    var body: some View {
        HStack(spacing: 7) {
            if let icon { Ico(icon, 14).foregroundStyle(Mira.dim) }
            TextField("", text: $text, prompt: Text(hint).foregroundStyle(Mira.dim)).textFieldStyle(.plain).font(.mono(12)).foregroundStyle(Mira.t1).focused($focus)
        }.padding(.horizontal, 9).frame(height: Size.control).background(RoundedRectangle(cornerRadius: 6).fill(Mira.lcd)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(focus ? Mira.t1 : Mira.line2)).onAppear { if auto { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { focus = true } } }
    }
}

/// Campo de número: digita e aperta Enter, ou sai do campo.
struct NumField: View {
    var name: String, value: Double, unit = "", digits = 2, width: CGFloat = 74
    var set: (Double) -> Void
    @State private var s = ""
    @FocusState private var focus: Bool
    private func commit() { if let v = Double(s.replacingOccurrences(of: ",", with: ".")), v.isFinite, abs(v) < 1e6 { if abs(v - value) > 1e-6 { set(v) } }; s = show }
    private var show: String { value.formatted(.number.precision(.fractionLength(0...digits)).grouping(.never).locale(Locale(identifier: "pt_BR"))) }
    var body: some View {
        HStack(spacing: 4) {
            TextField("", text: $s).textFieldStyle(.plain).font(.mono(11)).foregroundStyle(Mira.t1).focused($focus).onSubmit(commit).accessibilityLabel(name)
            if !unit.isEmpty { Text(unit).font(.mono(10)).foregroundStyle(Mira.dim) }
        }.padding(.horizontal, 9).frame(width: width > 0 ? width : nil, height: Size.control).background(RoundedRectangle(cornerRadius: 6).fill(Mira.lcd)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(focus ? Mira.t1 : Mira.line2))
            .onAppear { s = show }.onChange(of: value) { if !focus { s = show } }.onChange(of: focus) { if !focus { commit() } }
    }
}

struct Slide: View {
    @Binding var value: Double
    var range: ClosedRange<Double>
    var name = ""
    var reset: Double?
    var ended: () -> Void = {}
    var body: some View {
        GeometryReader { g in
            let w = max(1, g.size.width - 12), f = (min(max(value, range.lowerBound), range.upperBound) - range.lowerBound) / (range.upperBound - range.lowerBound)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 1.5).fill(Mira.line2).frame(height: 3)
                RoundedRectangle(cornerRadius: 1.5).fill(Mira.t1).frame(width: 6 + w * f, height: 3)
                Circle().fill(Mira.t1).frame(width: 12, height: 12).offset(x: w * f)
            }.frame(maxHeight: .infinity).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { d in
                    if let r = reset, (NSApp.currentEvent?.clickCount ?? 1) == 2 { value = r; return }
                    value = range.lowerBound + (range.upperBound - range.lowerBound) * min(max((d.location.x - 6) / w, 0), 1)
                }.onEnded { _ in ended() })
        }.frame(height: 18).accessibilityElement().accessibilityLabel(name).accessibilityValue(dec(value, 2))
            .accessibilityAdjustableAction { d in let s = (range.upperBound - range.lowerBound) / 20; value = min(max(value + (d == .increment ? s : -s), range.lowerBound), range.upperBound) }
    }
}

/// Quadradinho de cor do app. Clicar abre a paleta do macOS.
struct ColorDot: View {
    var name: String, hex: Int, set: (Int) -> Void
    @State private var over = false
    var body: some View {
        Button { Palette.shared.open(hex, set) } label: {
            RoundedRectangle(cornerRadius: 4).fill(Color(hex: hex)).padding(3).frame(width: 44, height: 24)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(over ? Mira.t1 : Mira.line2)).contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { over = $0 }.animation(Motion.hover, value: over).accessibilityLabel(name)
    }
}

@MainActor final class Palette: NSObject {
    static let shared = Palette()
    private var set: ((Int) -> Void)?
    func open(_ hex: Int, _ f: @escaping (Int) -> Void) {
        let p = NSColorPanel.shared
        set = nil; p.showsAlpha = false; p.isContinuous = true; p.color = NSColor(Color(hex: hex)); p.setTarget(self); p.setAction(#selector(changed)); set = f; p.makeKeyAndOrderFront(nil)
    }
    /// Ao trocar de álbum ou de janela, a paleta não pode continuar mexendo no que ficou para trás.
    func close() { set = nil; if NSColorPanel.sharedColorPanelExists { NSColorPanel.shared.orderOut(nil) } }
    @objc private func changed(_ p: NSColorPanel) { set?(Color(nsColor: p.color).hexValue) }
}

/// Menu suspenso no estilo do app, com a seta e o valor atual.
struct Pick<T: Hashable>: View {
    var name: String, items: [(T, String)]
    @Binding var value: T
    var width: CGFloat = 126
    @State private var spot = CGRect.zero
    @State private var over = false
    @State private var pops = Pops.shared
    var body: some View {
        let open = pops.pop?.owner == name && pops.pop?.spot == spot
        Button { Pops.shared.pick(items.map { v, s in PopItem(s, on: v == value) { value = v } }, under: spot, owner: name) } label: {
            HStack { Text(items.first { $0.0 == value }?.1 ?? name).font(.ui(12, .medium)).foregroundStyle(Mira.t1).lineLimit(1); Spacer(minLength: 4); Ico(.down, 12).foregroundStyle(Mira.mute).rotationEffect(.degrees(open ? 180 : 0)) }
                .padding(.horizontal, 12).frame(width: width, height: Size.control).background(RoundedRectangle(cornerRadius: 6).fill(open || over ? Mira.raised2 : Mira.raised)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(open ? Mira.t1 : Mira.line2)).contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { over = $0 }.animation(Motion.hover, value: over)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("root")) } action: { spot = $0 }
            .accessibilityLabel(name).accessibilityValue(items.first { $0.0 == value }?.1 ?? "")
    }
}

/// A moldura de toda janela do app: cabeçalho, corpo e rodapé.
struct DialogFrame<C: View, F: View>: View {
    var title: String, width: CGFloat, close: () -> Void
    @ViewBuilder var content: C
    @ViewBuilder var footer: F
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) { Text(title).font(.ui(14, .semibold)).foregroundStyle(Mira.t1).lineLimit(1).accessibilityAddTraits(.isHeader); Spacer(); IconButton(icon: .cross, name: "Fechar", key: "Esc", framed: false, action: close) }
                .padding(.leading, 20).padding(.trailing, 10).frame(height: 46).background(Mira.panel).overlay(alignment: .bottom) { Knurl() }
            content
            Rectangle().fill(Mira.line).frame(height: 1)
            HStack(spacing: 8) { footer }.padding(.horizontal, 20).frame(height: 54).background(Mira.panel)
        }.frame(width: width).background(Mira.bg).clipShape(RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Mira.line2).allowsHitTesting(false))
            .shadow(color: Mira.dialogShade, radius: 45, y: 34)
    }
}

struct DialogShell<C: View, F: View>: View {
    var title: String, size = Size.dialog, close: () -> Void
    @ViewBuilder var content: C
    @ViewBuilder var footer: F
    var body: some View {
        DialogFrame(title: title, width: size.width, close: close) {
            VStack(alignment: .leading, spacing: 14) { content }.frame(width: size.width - 40, height: size.height, alignment: .topLeading).clipped().padding(20)
        } footer: { footer }.measured("janela \(title.prefix(8))")
    }
}

struct InfoRow: View {
    var k: String, v: String
    init(_ k: String, _ v: String) { self.k = k; self.v = v }
    var body: some View {
        VStack(spacing: 0) {
            HStack { Text(k).font(.ui(11)).foregroundStyle(Mira.mute); Spacer(); Text(v).font(.mono(11)).foregroundStyle(Mira.t2).lineLimit(1).truncationMode(.middle).textSelection(.enabled) }.frame(height: 24)
            Rectangle().fill(Mira.line).frame(height: 1)
        }
    }
}

extension View {
    /// Nos testes, anota o tamanho de cada peça, para provar que ela nunca muda.
    @ViewBuilder func measured(_ n: String) -> some View {
        #if ROTEIRO
        onGeometryChange(for: CGSize.self) { $0.size } action: { Ruler.sizes[n, default: []].insert("\(Int(($0.width * 2).rounded()))x\(Int(($0.height * 2).rounded()))") }
        #else
        self
        #endif
    }
    /// Faz a área agir como a barra da janela: arrasta e, com dois cliques, faz o que a pessoa escolheu nos Ajustes do macOS.
    func titleBar() -> some View {
        contentShape(Rectangle()).gesture(WindowDragGesture()).simultaneousGesture(TapGesture(count: 2).onEnded {
            switch UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") { case "None": break; case "Minimize": NSApp.keyWindow?.performMiniaturize(nil); default: NSApp.keyWindow?.performZoom(nil) }
        }).allowsWindowActivationEvents(true)
    }
}

/// Teclas apertadas no momento do clique, e não depois dele.
enum Mods { static var now: NSEvent.ModifierFlags { (NSApp.currentEvent?.modifierFlags ?? []).union(NSEvent.modifierFlags) } }

#if ROTEIRO
@MainActor enum Ruler { static var sizes: [String: Set<String>] = [:] }
#endif
