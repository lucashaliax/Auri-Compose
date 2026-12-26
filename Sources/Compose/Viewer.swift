import SwiftUI
import ComposeCore

/// Uma lâmina virando. `lo` é a da esquerda e `hi` a que vem depois; a mesma folha dura leva as duas metades, frente e verso.
struct Turn: Identifiable, Equatable {
    let id = UUID()
    var from: Int, to: Int
    var forward: Bool { to > from }
    var lo: Int { min(from, to) }
    var hi: Int { max(from, to) }
}

/// Conta da folha rígida: gira na dobra, sem entortar, com a perspectiva centrada no álbum.
struct Hinge {
    var w: CGFloat, h: CGFloat
    var depth: CGFloat { w * 6.5 }
    func matrix(_ q: CGFloat, back: Bool) -> ProjectionTransform {
        let a = q * .pi, ax: CGFloat = back ? w : 0
        var p = CATransform3DIdentity; p.m34 = -1 / depth
        var m = CATransform3DMakeTranslation(-ax, -h / 2, 0)
        m = CATransform3DConcat(m, CATransform3DMakeRotation(back ? .pi - a : -a, 0, 1, 0))
        m = CATransform3DConcat(m, p)
        return ProjectionTransform(CATransform3DConcat(m, CATransform3DMakeTranslation(ax, h / 2, 0)))
    }
}

/// Frente ou verso da folha. Cada lado só aparece na metade do giro em que está virado para quem olha.
struct Face: ViewModifier, Animatable {
    var q: CGFloat, back: Bool, hinge: Hinge
    var animatableData: CGFloat { get { q } set { q = newValue } }
    func body(content: Content) -> some View {
        let s = sin(q * .pi)
        content.overlay(Color.black.opacity(Double(s) * (back ? 0.16 : 0.34)))
            .projectionEffect(hinge.matrix(q, back: back)).opacity(back == (q > 0.5) ? 1 : 0)
    }
}

/// A espessura do papelão, visível enquanto a folha está de pé.
struct Edge: Shape {
    var q: CGFloat, hinge: Hinge, thick: CGFloat
    var animatableData: CGFloat { get { q } set { q = newValue } }
    func path(in r: CGRect) -> Path {
        let a = q * .pi, c = cos(a), s = sin(a), w = hinge.w, h = hinge.h
        guard s > 0.01 else { return Path() }
        func k(_ z: CGFloat) -> CGFloat { 1 / (1 - z / hinge.depth) }
        let k1 = k(w * s), k2 = k(w * s - thick * c), x1 = w + w * c * k1 - (c > 0 ? 2.5 : -1) * min(1, abs(c) * 4), x2 = w + (w * c + thick * s) * k2
        return Path { p in
            p.move(to: CGPoint(x: x1, y: h / 2 - h / 2 * k1)); p.addLine(to: CGPoint(x: x2, y: h / 2 - h / 2 * k2))
            p.addLine(to: CGPoint(x: x2, y: h / 2 + h / 2 * k2)); p.addLine(to: CGPoint(x: x1, y: h / 2 + h / 2 * k1)); p.closeSubpath()
        }
    }
}

/// Sombra que a folha joga na página de baixo.
struct Cast: ViewModifier, Animatable {
    var q: CGFloat, right: Bool
    var animatableData: CGFloat { get { q } set { q = newValue } }
    func body(content: Content) -> some View {
        let s = sin(q * .pi), near = right ? 1 - q : q
        content.overlay(LinearGradient(colors: [.black.opacity(0.5), .black.opacity(0.12)], startPoint: right ? .leading : .trailing, endPoint: right ? .trailing : .leading).opacity(Double(s * near) * 0.9).allowsHitTesting(false))
    }
}

struct Leaf: View {
    var e: Editor, t: Turn, k: Int, hinge: Hinge, done: () -> Void
    @State private var q: CGFloat
    static let time = 0.62 * Motion.slow
    /// Intervalo entre uma lâmina e a próxima com a tecla segurada.
    static let pace = 0.15
    init(e: Editor, t: Turn, k: Int, hinge: Hinge, done: @escaping () -> Void) { self.e = e; self.t = t; self.k = k; self.hinge = hinge; self.done = done; _q = State(initialValue: t.forward ? 0 : 1) }
    var body: some View {
        // Cada face vira uma imagem só: girar várias ao mesmo tempo fica leve.
        let z = Double(k + 1) * (t.forward ? 1 : -1)
        Half(e: e, i: t.lo, right: true, hinge: hinge).drawingGroup().modifier(Face(q: q, back: false, hinge: hinge)).offset(x: hinge.w / 2).zIndex(100 - z)
        Half(e: e, i: t.hi, right: false, hinge: hinge).drawingGroup().modifier(Face(q: q, back: true, hinge: hinge)).offset(x: -hinge.w / 2).zIndex(100 + z)
        Edge(q: q, hinge: hinge, thick: max(3, hinge.h * 0.009)).fill(LinearGradient(colors: [Color(hex: 0xF3EFE6), Color(hex: 0xC9C2B4)], startPoint: .leading, endPoint: .trailing)).frame(width: hinge.w * 2, height: hinge.h).zIndex(200)
            .onAppear {
                #if ROTEIRO
                // Folha congelada num ponto do giro, para olhar.
                if let p = ProcessInfo.processInfo.environment["COMPOSE_PARADA"]?.split(separator: ",").compactMap({ Double($0) }), !p.isEmpty { q = p[min(k, p.count - 1)]; return }
                #endif
                withAnimation(.timingCurve(0.42, 0.02, 0.28, 1, duration: Leaf.time)) { q = t.forward ? 1 : 0 } completion: { done() }
            }
    }
}

/// Metade de uma lâmina: a página esquerda ou a direita.
struct Half: View {
    var e: Editor, i: Int, right: Bool, hinge: Hinge, tier = ImageLoader.Tier.preview
    var body: some View {
        Group { if e.spreads.indices.contains(i) { Paper(e: e, s: e.spreads[i], height: hinge.h, tier: tier).id(e.spreads[i].id) } else { Color(hex: e.spec.backgroundHex) } }
            .frame(width: hinge.w, height: hinge.h, alignment: right ? .trailing : .leading).clipped().allowsHitTesting(false)
    }
}

/// O álbum aberto na mesa. As lâminas são duras: giram inteiras na dobra, uma por uma.
struct Viewer: View {
    var e: Editor
    @State private var rest = 0
    @State private var turns: [Turn] = []
    @State private var shade: CGFloat = 0
    var body: some View {
        GeometryReader { g in
            let H = max(120, min(g.size.height * 0.84, (g.size.width - 170) / e.spec.W)), hinge = Hinge(w: H * e.spec.W / 2, h: H), n = e.spreads.count
            ZStack {
                Mira.lcd
                if n == 0 { Text("O álbum ainda não tem lâminas.").font(.ui(13)).foregroundStyle(Mira.mute) } else {
                    book(hinge, n).contentShape(Rectangle()).onTapGesture { p in step(p.x > hinge.w + 14 ? 1 : -1) }.accessibilityElement().accessibilityLabel("Lâmina \(e.active + 1) de \(n)")
                    HStack {
                        IconButton(icon: "chevron.left", name: "Lâmina anterior", key: "←", framed: false) { step(-1) }.disabled(e.active == 0); Spacer()
                        IconButton(icon: "chevron.right", name: "Próxima lâmina", key: "→", framed: false) { step(1) }.disabled(e.active >= n - 1)
                    }.padding(.horizontal, 22)
                    Text("\(min(e.active, n - 1) + 1) / \(n)").font(.mono(11.5)).foregroundStyle(Mira.dim).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 14)
                }
            }.frame(width: g.size.width, height: g.size.height).clipped()
        }
        .onAppear { rest = min(e.active, max(0, e.spreads.count - 1)) }
        .onChange(of: e.active) { a, b in turn(min(a, e.spreads.count - 1), min(b, e.spreads.count - 1)) }
        .onChange(of: e.spreads.count) { turns = []; rest = min(e.active, max(0, e.spreads.count - 1)) }
        .task(id: e.active) { await warm() }
    }
    private func step(_ d: Int) { let n = e.active + d; if e.spreads.indices.contains(n) { e.go(n) } }

    private func book(_ hinge: Hinge, _ n: Int) -> some View {
        // Por baixo das folhas: à esquerda a que já passou, à direita a que está chegando.
        let first = turns.first, last = turns.last, fwd = first?.forward ?? true
        let l = first == nil ? rest : fwd ? first!.lo : last!.lo, r = first == nil ? rest : fwd ? last!.hi : first!.hi
        return ZStack {
            Pile(count: l, right: false, h: hinge.h).offset(x: -hinge.w - 7).zIndex(-2)
            Pile(count: n - 1 - r, right: true, h: hinge.h).offset(x: hinge.w + 7).zIndex(-2)
            Rectangle().fill(.black).frame(width: hinge.w * 2 - 6, height: hinge.h - 6).shadow(color: .black.opacity(0.55), radius: 26, y: 14).zIndex(-3)
            Half(e: e, i: l, right: false, hinge: hinge, tier: turns.isEmpty ? .large : .preview).modifier(Shade(turns: turns, right: false)).offset(x: -hinge.w / 2).zIndex(0)
            Half(e: e, i: r, right: true, hinge: hinge, tier: turns.isEmpty ? .large : .preview).modifier(Shade(turns: turns, right: true)).offset(x: hinge.w / 2).zIndex(0)
            ForEach(Array(turns.enumerated()), id: \.element.id) { k, t in Leaf(e: e, t: t, k: k, hinge: hinge) { finish(t) } }
        }.frame(width: hinge.w * 2 + 28, height: hinge.h)
    }

    private func turn(_ a: Int, _ b: Int) {
        guard a != b, a >= 0, b >= 0 else { return }
        if Motion.reduce { turns = []; rest = b; return }
        // Apertar várias vezes seguidas põe várias folhas no ar. Mudar de lado, ou passar de doze, assenta as que estavam virando.
        if let l = turns.last, l.forward != (b > a) || turns.count >= 12 || l.to != a { turns = []; rest = a }
        turns.append(Turn(from: a, to: b))
    }
    private func finish(_ t: Turn) {
        guard let k = turns.firstIndex(where: { $0.id == t.id }) else { return }
        rest = t.to; turns.removeSubrange(0...k)
    }
    /// Deixa prontas as fotos das lâminas vizinhas, para nenhuma aparecer em branco durante o giro.
    private func warm() async {
        // Várias ao mesmo tempo e mais longe para os dois lados: com a tecla segurada, as próximas já estão prontas.
        for d in [[0, 1, -1], [2, -2, 3], [-3, 4, 5]] {
            if Task.isCancelled { return }
            await withTaskGroup(of: Void.self) { g in for k in d { for (p, t) in e.pictures(e.active + k) { g.addTask { await ImageLoader.shared.warm(p, .preview, t) } } } }
        }
    }
}

/// Sombra nas páginas paradas, acompanhando a folha que se move por cima.
struct Shade: ViewModifier {
    var turns: [Turn], right: Bool
    @State private var q: CGFloat = 0
    func body(content: Content) -> some View {
        content.modifier(Cast(q: q, right: right)).onChange(of: turns) { old, new in
            guard let t = new.last, t.id != old.last?.id else { return }
            #if ROTEIRO
            if let p = ProcessInfo.processInfo.environment["COMPOSE_PARADA"]?.split(separator: ",").compactMap({ Double($0) }), let v = p.last { q = v; return }
            #endif
            var x = Transaction(); x.disablesAnimations = true; withTransaction(x) { q = t.forward ? 0 : 1 }
            withAnimation(.timingCurve(0.42, 0.02, 0.28, 1, duration: Leaf.time)) { q = t.forward ? 1 : 0 }
        }
    }
}

/// As lâminas empilhadas de cada lado. A pilha cresce conforme o álbum avança.
struct Pile: View {
    var count: Int, right: Bool, h: CGFloat
    var body: some View {
        Canvas { c, s in
            for j in 0..<min(max(count, 0), 10) {
                let x = CGFloat(j) * 1.4, r = CGRect(x: right ? x : s.width - x - 1.4, y: CGFloat(j) * 0.7, width: 1.4, height: h - CGFloat(j) * 1.4)
                c.fill(Path(r), with: .color(Color(hex: j % 2 == 0 ? 0xBDB6A8 : 0xE9E4DA)))
            }
        }.frame(width: 14, height: h).allowsHitTesting(false)
    }
}
