import SwiftUI
import ComposeCore

/// O guia de quem abre o app pela primeira vez. Em duas partes: na tela dos álbuns e no primeiro álbum aberto.
struct Tour: Equatable {
    enum Part { case inicio, album }
    struct Stop { let spot: String, title: String, text: String }       // sem alvo: no meio da tela
    let part: Part
    var step = 0
    @MainActor var stops: [Stop] {
        switch part {
        case .inicio: [
            Stop(spot: "", title: tr("Boas-vindas ao Auri Compose"), text: tr("Das fotos escolhidas ao álbum pronto para a gráfica: importe, monte as lâminas e exporte. Este guia leva meio minuto.")),
            Stop(spot: "novo", title: tr("Comece por aqui"), text: tr("Dê um nome e escolha o tamanho do álbum. Cada projeto ganha uma pasta só dele, e o app salva sozinho.")),
            Stop(spot: "abrir", title: tr("Ou abra um que já existe"), text: tr("Os álbuns recentes ficam nesta tela. O guia continua quando você abrir o primeiro.")),
        ]
        case .album: [
            Stop(spot: tr("fotos"), title: tr("Traga as fotos"), text: tr("Arraste as fotos ou uma pasta para cá. Os originais ficam onde estão e nunca são alterados.")),
            Stop(spot: "mesa", title: tr("Monte as lâminas"), text: tr("Arraste as fotos para o papel e o layout se arruma sozinho. Dois cliques numa foto abrem a edição livre.")),
            Stop(spot: "layouts", title: tr("Troque o layout"), text: tr("As setas ↑ e ↓ passam os layouts. A tecla \(Shortcuts.shared.show(.layouts)) abre a biblioteca com todos.")),
            Stop(spot: "montagem", title: tr("Ou deixe o app montar"), text: tr("A montagem automática separa os momentos do dia e distribui as fotos. Depois você muda o que quiser.")),
            Stop(spot: "modos", title: tr("Veja como vai ficar"), text: tr("Em Ver, o álbum passa página por página, como no papel.")),
            Stop(spot: "exportar", title: tr("Mande para a gráfica"), text: tr("Exporte as lâminas prontas para impressão, ou uma prova leve para o casal.")),
        ]
        }
    }
}

extension AppModel {
    private var seen: Int? { get { UserDefaults.standard.object(forKey: "guia") as? Int } set { UserDefaults.standard.set(newValue, forKey: "guia") } }
    /// Só aparece sozinho para quem é novo. Quem já tem álbuns conhece o app.
    func offerTour() {
        guard Files.test == nil, tour == nil, dialog == nil, notice == nil, !splash, !welcome else { return }
        if editor != nil { if seen == 0 || seen == 1 { startTour() } } else if seen == 0 || seen == nil && Recents.shared.list.isEmpty { startTour() } else if seen == nil { seen = 2 }
    }
    func startTour() {
        if dialog != nil { hide(); dialog = nil }
        if let e = editor { if e.mode != .montar { e.enter(.montar) }; e.closeLibrary(); e.showBrowser = true; e.tab = .fotos }
        withAnimation(Motion.open) { tour = Tour(part: editor == nil ? .inicio : .album) }
    }
    func moveTour(_ d: Int) {
        guard let t = tour else { return }
        let n = t.step + d
        if n >= t.stops.count { endTour() } else if n >= 0 { withAnimation(Motion.open) { tour?.step = n } }
    }
    /// Terminar a primeira parte deixa a segunda para o primeiro álbum; pular encerra as duas.
    func endTour(skip: Bool = false) {
        guard let t = tour else { return }
        if Files.test == nil { seen = skip || t.part == .album ? 2 : 1 }
        withAnimation(Motion.close) { tour = nil }
    }
}

struct Spots: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) { value.merge(nextValue()) { $1 } }
}
extension View { func spot(_ id: String) -> some View { transformAnchorPreference(key: Spots.self, value: .bounds) { $0[id] = $1 } } }

/// O véu com a janela aberta no que está sendo explicado, e o cartão ao lado.
struct TourLayer: View {
    let spots: [String: Anchor<CGRect>]
    @State private var m = AppModel.shared
    private static let width: CGFloat = 330, height: CGFloat = 176
    var body: some View {
        GeometryReader { g in
            if let t = m.tour {
                let all = t.stops, s = all[min(t.step, all.count - 1)], hole = spots[s.spot].map { g[$0].insetBy(dx: -7, dy: -7).intersection(CGRect(origin: .zero, size: g.size)) }, p = Self.place(hole, g.size)
                ZStack(alignment: .topLeading) {
                    Path { q in q.addRect(CGRect(origin: .zero, size: g.size)); if let hole { q.addRoundedRect(in: hole, cornerSize: CGSize(width: 9, height: 9)) } }.fill(Mira.veil, style: FillStyle(eoFill: true))
                        .contentShape(Rectangle()).onTapGesture { m.moveTour(1) }.accessibilityHidden(true)
                    if let hole { RoundedRectangle(cornerRadius: 9).strokeBorder(Mira.t1, lineWidth: 1.5).frame(width: hole.width, height: hole.height).offset(x: hole.minX, y: hole.minY).allowsHitTesting(false) }
                    card(s, t, all.count).frame(width: Self.width, height: Self.height).menuPanel().offset(x: p.x, y: p.y)
                }.transition(.opacity)
            }
        }
    }
    private func card(_ s: Tour.Stop, _ t: Tour, _ n: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(s.title).font(.ui(15, .semibold)).foregroundStyle(Mira.t1).accessibilityAddTraits(.isHeader)
            Text(s.text).font(.ui(12)).lineSpacing(3).foregroundStyle(Mira.t2).fixedSize(horizontal: false, vertical: true).padding(.top, 9)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                HStack(spacing: 5) { ForEach(0..<n, id: \.self) { k in RoundedRectangle(cornerRadius: 1).fill(k == t.step ? Mira.t1 : Mira.faint).frame(width: 14, height: 3) } }.accessibilityLabel(tr("\(t.step + 1) de \(n)"))
                Spacer()
                Button(tr("Pular")) { m.endTour(skip: true) }.buttonStyle(PlainButton(width: 64, bare: true)).opacity(t.step < n - 1 ? 1 : 0).disabled(t.step == n - 1)
                Button(t.step == n - 1 ? tr("Começar") : tr("Próximo")) { m.moveTour(1) }.buttonStyle(MainButton(width: 84))
            }
        }.padding(16).accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
    }
    /// Embaixo do que explica; em cima, se não couber; dentro, se for uma área grande; sem alvo, no meio.
    private static func place(_ h: CGRect?, _ s: CGSize) -> CGPoint {
        guard let h else { return CGPoint(x: (s.width - width) / 2, y: (s.height - height) / 2) }
        let x = min(max(12, h.midX - width / 2), s.width - width - 12)
        if h.maxY + 14 + height < s.height { return CGPoint(x: x, y: h.maxY + 14) }
        return CGPoint(x: x, y: h.minY - height - 14 > 12 ? h.minY - height - 14 : max(12, h.midY - height / 2))
    }
}
