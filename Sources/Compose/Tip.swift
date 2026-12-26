import SwiftUI

/// O balão de ajuda do app: aparece com o mouse parado por 0,6 s, embaixo do que explica, com a tecla ao lado.
@MainActor @Observable final class Tips {
    struct Shown: Equatable { let owner: UUID, text: String, key: String, place: CGRect }
    static let shared = Tips()
    private(set) var shown: Shown?
    @ObservationIgnored private var waiting: Task<Void, Never>?
    @ObservationIgnored private var next: UUID?

    /// Espera sempre o mesmo tempo, também ao passar de um balão para outro.
    func enter(_ owner: UUID, _ text: String, _ key: String, at place: @escaping () -> CGRect) {
        guard !text.isEmpty, next != owner else { return }
        hide(); next = owner
        waiting = Task {
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            shown = Shown(owner: owner, text: text, key: key, place: place())
        }
    }
    /// O texto mudou com o mouse parado.
    func update(_ owner: UUID, _ text: String, _ key: String) { if let s = shown, s.owner == owner { if text.isEmpty { hide() } else { shown = Shown(owner: owner, text: text, key: key, place: s.place) } } }
    func leave(_ owner: UUID) { if next == owner { hide() } }
    func hide() { waiting?.cancel(); next = nil; if shown != nil { shown = nil } }
}

extension View {
    /// `spot`: só um pedaço da área, quando o balão fala dele.
    func tip(_ text: String, _ key: String = "", spot: CGRect? = nil) -> some View { modifier(Tipped(text: text, key: key, spot: spot)) }
}

private struct Tipped: ViewModifier {
    final class Place { var frame = CGRect.zero, spot: CGRect?, over = false; let id = UUID()
        var rect: CGRect { spot.map { $0.offsetBy(dx: frame.minX, dy: frame.minY) } ?? frame }
    }
    let text: String, key: String, spot: CGRect?
    @State private var place = Place()
    func body(content: Content) -> some View {
        let place = place
        content.onGeometryChange(for: CGRect.self) { $0.frame(in: .named("root")) } action: { place.frame = $0 }
            .onHover { over in
                place.over = over; place.spot = spot
                if over { Tips.shared.enter(place.id, text, key) { place.rect } } else { Tips.shared.leave(place.id) }
            }
            .onChange(of: "\(text)|\(key)|\(spot?.minX ?? 0)") {
                let moved = place.spot != spot; place.spot = spot
                if place.over, moved { Tips.shared.leave(place.id); Tips.shared.enter(place.id, text, key) { place.rect } } else { Tips.shared.update(place.id, text, key) }
            }
            .onDisappear { Tips.shared.leave(place.id) }
            .accessibilityHint(text)
    }
}

/// Por cima de tudo, na janela inteira.
struct TipLayer: View {
    var body: some View {
        ZStack {
            if let s = Tips.shared.shown {
                Spot(place: s.place) {
                    // A pontinha que aponta para o botão.
                    Rectangle().fill(Mira.t1).frame(width: 8, height: 8).rotationEffect(.degrees(45))
                    HStack(spacing: 9) {
                        Text(s.text).font(.ui(12, .medium)).fixedSize(horizontal: s.text.count < 40, vertical: true).frame(width: s.text.count < 40 ? nil : 300, alignment: .leading)
                        if !s.key.isEmpty { Text(s.key).font(.mono(10)).opacity(0.7) }
                    }.foregroundStyle(Mira.ink).padding(.horizontal, 9).padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Mira.t1).shadow(color: Mira.menuShade, radius: 9, y: 5))
                }.transition(.opacity)
            }
        }.animation(Motion.hover, value: Tips.shared.shown == nil)
            .frame(maxWidth: .infinity, maxHeight: .infinity).allowsHitTesting(false).accessibilityHidden(true)
    }
    /// Embaixo do botão; sem espaço, em cima. Nunca sai da janela.
    private struct Spot: Layout {
        let place: CGRect
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { proposal.replacingUnspecifiedDimensions() }
        func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            let size = subviews[1].sizeThatFits(.unspecified), below = place.maxY + 6 + size.height < b.height - 4
            let x = min(max(8, place.midX - size.width / 2), max(8, b.width - size.width - 8)), y = below ? place.maxY + 6 : place.minY - 6 - size.height
            subviews[1].place(at: CGPoint(x: b.minX + x, y: b.minY + y), proposal: .unspecified)
            subviews[0].place(at: CGPoint(x: b.minX + min(max(x + 12, place.midX), x + size.width - 12), y: b.minY + (below ? y + 1 : y + size.height - 1)), anchor: .center, proposal: .unspecified)
        }
    }
}
