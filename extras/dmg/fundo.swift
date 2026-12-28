// Desenha o fundo da janela do DMG, em 1x e 2x. Uso: fundo pasta-das-fontes saida.tiff
import AppKit
import CoreText
let a = CommandLine.arguments
for f in (try? FileManager.default.subpathsOfDirectory(atPath: a[1])) ?? [] where f.hasSuffix(".ttf") || f.hasSuffix(".otf") { CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: a[1] + "/" + f) as CFURL, .process, nil) }
let W = 680.0, H = 560.0, cut = 214.0      // em cima, os ícones; embaixo, as instruções
func c(_ h: Int) -> NSColor { NSColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
func font(_ s: CGFloat, _ w: NSFont.Weight = .regular) -> NSFont { NSFontManager.shared.font(withFamily: "Inter Tight", traits: [], weight: w == .semibold ? 9 : 5, size: s) ?? .systemFont(ofSize: s, weight: w) }
func text(_ s: String, _ x: Double, _ y: Double, _ w: Double, _ f: NSFont, _ k: NSColor) {
    let p = NSMutableParagraphStyle(); p.lineSpacing = 2.5
    let t = NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: k, .paragraphStyle: p])
    t.draw(with: CGRect(x: x, y: y, width: w, height: 200), options: [.usesLineFragmentOrigin])
}
let pt = ("Na primeira vez que abrir", ["Arraste o Auri Compose para Aplicativos e abra. O Mac avisa que não conseguiu verificar o app: feche o aviso, sem mover para o Lixo.", "Abra Ajustes do Sistema > Privacidade e Segurança. No fim da página, clique em “Abrir Mesmo Assim” e confirme com a sua senha.", "Se o app pedir acesso a uma pasta ou a um HD, clique em Permitir. É só na primeira vez."])
let en = ("The first time you open it", ["Drag Auri Compose to Applications and open it. The Mac says it could not verify the app: close the message, do not move it to the Trash.", "Open System Settings > Privacy & Security. At the bottom of the page, click “Open Anyway” and confirm with your password.", "If the app asks for access to a folder or a drive, click Allow. This happens only the first time."])
var reps: [NSBitmapImageRep] = []
for k in [1, 2] {
    let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W) * k, pixelsHigh: Int(H) * k, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    r.size = NSSize(width: W, height: H)
    let g = NSGraphicsContext(bitmapImageRep: r)!, z = g.cgContext
    z.translateBy(x: 0, y: H); z.scaleBy(x: 1, y: -1)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: z, flipped: true)
    // Cinza médio: o nome dos ícones aparece com o Mac claro ou escuro.
    c(0x85827B).setFill(); CGRect(x: 0, y: 0, width: W, height: cut).fill()
    c(0x2A2A28).setFill(); CGRect(x: 0, y: cut, width: W, height: H - cut).fill()
    c(0x52524C).setFill(); for x in stride(from: 0.0, to: W, by: 4) { CGRect(x: x, y: cut, width: 1, height: 3).fill() }
    // Seta do app para Aplicativos.
    let p = NSBezierPath(); p.lineWidth = 2.5; p.lineCapStyle = .round; p.lineJoinStyle = .round
    p.move(to: NSPoint(x: 212, y: 92)); p.line(to: NSPoint(x: 258, y: 92)); p.move(to: NSPoint(x: 247, y: 81)); p.line(to: NSPoint(x: 258, y: 92)); p.line(to: NSPoint(x: 247, y: 103)); c(0x2A2A28).setStroke(); p.stroke()
    for (x, t) in [(28.0, pt), (354.0, en)] {
        text(t.0, x, cut + 26, 298, font(15, .semibold), c(0xEFECE5))
        for (i, s) in t.1.enumerated() {
            let y = cut + 58 + Double(i) * 68
            c(0xE8483D).setFill(); CGRect(x: x, y: y + 2, width: 3, height: 14).fill()
            text("\(i + 1)", x + 11, y, 16, font(12, .semibold), c(0xEFECE5)); text(s, x + 27, y, 271, font(12), c(0xD4D0C7))
        }
    }
    g.flushGraphics(); reps.append(r)
}
try! NSBitmapImageRep.tiffRepresentationOfImageReps(in: reps, using: .lzw, factor: 0)!.write(to: URL(fileURLWithPath: a[2]))
