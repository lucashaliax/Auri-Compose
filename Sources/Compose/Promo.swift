#if ROTEIRO
import SwiftUI
import AppKit
import ComposeCore

/// As imagens promocionais do GitHub: telas reais do app, com cenas ilustradas no lugar das fotos.
/// Uso: COMPOSE_PROVA=promo ./testar.sh pasta-das-cenas
@MainActor enum Promo {
    static func run(_ base: URL) async {
        let m = AppModel.shared, win = Script.win!
        Tongue.set(.portugues); ThemeStore.shared.theme = .grafite; win.setContentSize(NSSize(width: 1440, height: 900)); await Script.wait(0.6)
        UserDefaults.standard.set(214.0, forKey: "alturaFotos")
        let u = base.appendingPathComponent("Ana & Leo.lamina"); var p = Project(name: "Ana & Leo", spec: .standard)
        p.photos = Reader.collect([URL(fileURLWithPath: ProcessInfo.processInfo.environment["COMPOSE_FOTOS"]!)]).compactMap(Reader.photo); try! p.save(u); m.open(u); await Script.wait(0.8)
        let e = m.editor!; Delegate.window = win
        func id(_ n: String) -> UUID { e.shots.first { $0.name.hasPrefix(n) }!.id }
        // O layout que mais enche o papel, sem foto passando pela dobra.
        func put(_ l: [String], cross: Bool = false) {
            e.newSpread(at: e.spreads.count, photos: l.map(id)); let f = e.spec.W / 2
            let best = e.layouts(e.current!).filter { x in cross || !x.rects.contains { $0.minX < f - 0.01 && $0.maxX > f + 0.01 } }.max { a, b in a.rects.reduce(0) { $0 + $1.width * $1.height } < b.rects.reduce(0) { $0 + $1.width * $1.height } }
            if let best { e.choose(best) }
        }
        Prefs.shared.limit = 1000
        for l in [["19", "06", "02"], ["01", "03", "11", "15"], ["17", "08", "07", "05"]] { put(l) }
        for _ in 0..<60 { await Script.wait(0.1); if e.shots.allSatisfy({ $0.subject != nil }) { break } }
        e.selection = []; e.thumb = 118; e.showInspector = false

        e.go(1); await Script.wait(1.5); let one = Script.image()
        for l in [["04", "24", "18"], ["09", "10", "23", "16"], ["13", "12", "14", "22", "21"]] { put(l) }
        e.go(2); e.openLibrary(); await Script.wait(1.2); let two = Script.image(); e.closeLibrary()
        e.go(4); e.tab = .frases; e.placePhrase(.citacao, .newSpread); await Script.wait(0.5)
        if let k = e.current, let q = k.items.first { e.add([id("15")], to: e.active); _ = q }
        e.selection = []; await Script.wait(1.2); let three = Script.image()
        e.selection = []; e.undo(); e.go(2); e.enter(.ver); await Script.wait(2); let four = Script.image()

        for (n, i, t, s) in [(1, one, "Do casamento inteiro ao álbum montado", "A montagem automática separa os momentos do dia e distribui as fotos em lâminas, prontas para você ajustar."),
                             (2, two, "Centenas de layouts para cada lâmina", "Passe o mouse e veja na hora. Troque com as setas, ou arraste uma foto sobre a outra para mudar de lugar."),
                             (3, three, "Frases e floreios dentro do álbum", "Escolha um modelo e escreva. A frase entra na lâmina, no espaço de uma foto, com a letra e o floreio que você quiser."),
                             (4, four, "Veja como no papel e mande para a gráfica", "As páginas viram como num álbum de verdade. Depois, exporte em JPG, PDF, PDF/X-3 ou PSD, com cada arquivo conferido.")] {
            guard let c = i?.cgImage else { Script.check("tela \(n)", false); continue }
            let r = ImageRenderer(content: Card(shot: c, title: t, text: s)); r.scale = 1.5
            if let g = r.cgImage, let d = NSBitmapImageRep(cgImage: g).representation(using: .jpeg, properties: [.compressionFactor: 0.9]) { try? d.write(to: Script.out.appendingPathComponent("promo-\(n).jpg")); Script.check("imagem \(n): \(g.width) × \(g.height)", true) }
        }
        Script.log("TUDO CERTO"); exit(0)
    }
    struct Card: View {
        let shot: CGImage, title: String, text: String
        var body: some View {
            let w: CGFloat = 1380, h = w * CGFloat(shot.height) / CGFloat(shot.width)
            ZStack(alignment: .top) {
                Mira.lcd
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline) { Text(title).font(.ui(46, .semibold)).foregroundStyle(Mira.t1); Spacer(); Brand() }
                    Text(text).font(.ui(20)).foregroundStyle(Mira.mute)
                }.frame(width: w).padding(.top, 58)
                Image(decorative: shot, scale: 1).resizable().interpolation(.high).frame(width: w, height: h)
                    .overlay(alignment: .topLeading) { HStack(spacing: 8.6) { ForEach([0xFF5F57, 0xFEBC2E, 0x28C840], id: \.self) { Circle().fill(Color(hex: $0)).frame(width: 13.4, height: 13.4) } }.padding(.leading, 18.5).padding(.top, 18.2) }
                    .clipShape(RoundedRectangle(cornerRadius: 14)).overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Mira.line2)).shadow(color: .black.opacity(0.6), radius: 40, y: 24).padding(.top, 194)
            }.frame(width: 1600, height: 1000, alignment: .top).clipped()
        }
    }
}
#endif
