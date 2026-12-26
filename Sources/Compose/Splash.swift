import SwiftUI

/// A marca: duas placas lado a lado, uma mais alta que a outra. A mesma conta do ícone.
struct Emblem: View {
    /// 0 = as duas alinhadas; 1 = no desnível do ícone. Só a altura muda.
    var split = 1.0
    var body: some View {
        GeometryReader { g in
            // Em 448 de largura por 364 de altura: páginas de 208 x 300, folga de 32 e desnível de 64.
            let k = g.size.width / 448, w = 208 * k, h = 300 * k, gap = 16 * k, off = 32 * k * split
            ZStack {
                Rectangle().fill(Mira.t1).frame(width: w, height: h).offset(x: -w / 2 - gap, y: -off)
                Rectangle().fill(Mira.red).frame(width: w, height: h).offset(x: w / 2 + gap, y: off)
            }.frame(width: g.size.width, height: g.size.height)
        }.accessibilityHidden(true)
    }
}

/// A abertura, com os tempos do Select: as placas deslizam na vertical, o nome aparece e a tela sai. Um clique ou uma tecla a dispensa.
struct Splash: View {
    let done: () -> Void
    @State private var split = 0.0
    @State private var named = false
    @State private var out = false
    var body: some View {
        ZStack {
            Mira.bg
            VStack(spacing: 34) {
                Emblem(split: split).frame(width: 150, height: 122)
                VStack(spacing: 9) {
                    Text("AURI").font(.ui(13, .medium)).kerning(7).padding(.leading, 7).foregroundStyle(Mira.mute)
                    Text("COMPOSE").font(.ui(38, .bold)).kerning(13).padding(.leading, 13).foregroundStyle(Mira.t1)
                }.opacity(named ? 1 : 0).offset(y: named ? 0 : 6)
            }
        }
        .opacity(out ? 0 : 1).contentShape(Rectangle()).onTapGesture(perform: leave)
        .accessibilityElement(children: .ignore).accessibilityLabel("Auri Compose")
        .task {
            if Motion.reduce { split = 1; named = true } else {
                try? await Task.sleep(for: .milliseconds(80))
                withAnimation(.timingCurve(0.3, 0, 0.15, 1, duration: 0.42 * Motion.slow)) { split = 1 }
                withAnimation(.easeOut(duration: 0.3 * Motion.slow).delay(0.2 * Motion.slow)) { named = true }
            }
            try? await Task.sleep(for: .milliseconds(Int(740 * Motion.slow)))
            leave()
        }
    }
    private func leave() {
        guard !out else { return }
        withAnimation(Motion.reduce ? nil : .easeOut(duration: 0.22)) { out = true }
        Task { try? await Task.sleep(for: .milliseconds(230)); done() }
    }
}
