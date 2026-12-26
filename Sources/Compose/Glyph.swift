import SwiftUI

/// Os ícones do app, desenhados aqui: caixa de 20 × 20, contorno de 1,6, pontas redondas, uma cor só. O mesmo traço do Select.
enum Glyph: CaseIterable {
    case back, right, down, undo, redo, reset, sync, plus, minus, cross, check, minusCircle, trash, folder, search, gear, info, keys, cursor
    case spark, star, heart, heartFull, heartOff, eyeOff, warning, merge, crop, resize, expand, arrow, toStart, photo, photoOff, photos
    case addRect, addStack, copy, gallery, spread, timeline, panel, front, behind, quote, text, scissors, focus, funnel, none, person, eraser

    private static let circle = "M17.5 10C17.5 14.14 14.14 17.5 10 17.5C5.86 17.5 2.5 14.14 2.5 10C2.5 5.86 5.86 2.5 10 2.5C14.14 2.5 17.5 5.86 17.5 10Z"
    private static let box = "M4 3.5L16 3.5C16.8 3.5 17.5 4.2 17.5 5L17.5 15C17.5 15.8 16.8 16.5 16 16.5L4 16.5C3.2 16.5 2.5 15.8 2.5 15L2.5 5C2.5 4.2 3.2 3.5 4 3.5Z"
    private static let pair = "M7.5 6.5L16 6.5C16.8 6.5 17.5 7.2 17.5 8L17.5 15.5C17.5 16.3 16.8 17 16 17L7.5 17C6.7 17 6 16.3 6 15.5L6 8C6 7.2 6.7 6.5 7.5 6.5ZM14 3L4 3C3.2 3 2.5 3.7 2.5 4.5L2.5 13"
    private static let love = "M10 16.8C5 13 2.5 10.4 2.5 7.3C2.5 5 4.3 3.5 6.2 3.5C7.8 3.5 9.2 4.4 10 5.9C10.8 4.4 12.2 3.5 13.8 3.5C15.7 3.5 17.5 5 17.5 7.3C17.5 10.4 15 13 10 16.8Z"

    /// Contorno, parte cheia e pontos.
    private var data: (line: String, fill: String, dots: String) {
        switch self {
        case .back: ("M12 4.5L6.5 10L12 15.5", "", "")
        case .right: ("M8 4.5L13.5 10L8 15.5", "", "")
        case .down: ("M5 7.5L10 12.5L15 7.5", "", "")
        case .undo: ("M7 3.5L3 7.5L7 11.5M3 7.5L12.2 7.5C14.8 7.5 16.9 9.6 16.9 12.2C16.9 14.8 14.8 16.9 12.2 16.9L8 16.9", "", "")
        case .redo: ("M13 3.5L17 7.5L13 11.5M17 7.5L7.8 7.5C5.2 7.5 3.1 9.6 3.1 12.2C3.1 14.8 5.2 16.9 7.8 16.9L12 16.9", "", "")
        case .reset: ("M3.8 3.8L3.8 7.9L7.9 7.9M4.1 7.7C5.1 5.2 7.4 3.5 10.2 3.5C13.8 3.5 16.7 6.4 16.7 10C16.7 13.6 13.8 16.5 10.2 16.5C7.5 16.5 5.2 14.9 4.2 12.6", "", "")
        case .sync: ("M16.4 8.2C15.6 5.5 13 3.5 10 3.5C7.6 3.5 5.5 4.8 4.4 6.7M4 3.2L4 7L7.8 7M3.6 11.8C4.4 14.5 7 16.5 10 16.5C12.4 16.5 14.5 15.2 15.6 13.3M16 16.8L16 13L12.2 13", "", "")
        case .plus: ("M10 4L10 16M4 10L16 10", "", "")
        case .minus: ("M4 10L16 10", "", "")
        case .cross: ("M5 5L15 15M15 5L5 15", "", "")
        case .check: ("M4 10.5L8 14.5L16 5.5", "", "")
        case .minusCircle: (Self.circle + "M6.7 10L13.3 10", "", "")
        case .trash: ("M3.5 5.5L16.5 5.5M7.5 5.5L7.5 3.8C7.5 3.1 8 2.5 8.7 2.5L11.3 2.5C12 2.5 12.5 3.1 12.5 3.8L12.5 5.5M5 5.5L5.7 15.8C5.8 16.8 6.5 17.5 7.5 17.5L12.5 17.5C13.5 17.5 14.2 16.8 14.3 15.8L15 5.5M8.3 9L8.3 13.8M11.7 9L11.7 13.8", "", "")
        case .folder: ("M2.5 5.5C2.5 4.7 3.1 4 4 4L7.5 4L9.5 6L16 6C16.9 6 17.5 6.7 17.5 7.5L17.5 14.5C17.5 15.3 16.9 16 16 16L4 16C3.1 16 2.5 15.3 2.5 14.5Z", "", "")
        case .search: ("M14 8.5C14 11.5 11.5 14 8.5 14C5.5 14 3 11.5 3 8.5C3 5.5 5.5 3 8.5 3C11.5 3 14 5.5 14 8.5ZM12.6 12.6L17 17", "", "")
        case .gear: ("M3 5.5L10 5.5M14 5.5L17 5.5M3 14.5L6 14.5M10 14.5L17 14.5M14 5.5C14 6.6 13.1 7.5 12 7.5C10.9 7.5 10 6.6 10 5.5C10 4.4 10.9 3.5 12 3.5C13.1 3.5 14 4.4 14 5.5ZM10 14.5C10 15.6 9.1 16.5 8 16.5C6.9 16.5 6 15.6 6 14.5C6 13.4 6.9 12.5 8 12.5C9.1 12.5 10 13.4 10 14.5Z", "", "")
        case .info: (Self.circle + "M10 9.3L10 13.6", "", "M10 6.4L10 6.41")
        case .keys: ("M3.5 5L16.5 5C17.6 5 18.5 5.9 18.5 7L18.5 13.5C18.5 14.6 17.6 15.5 16.5 15.5L3.5 15.5C2.4 15.5 1.5 14.6 1.5 13.5L1.5 7C1.5 5.9 2.4 5 3.5 5ZM5 8.5L5 8.51M8.3 8.5L8.3 8.51M11.6 8.5L11.6 8.51M15 8.5L15 8.51M6.5 12.2L13.5 12.2", "", "")
        case .cursor: ("M4.5 2.8L4.5 15.5L8 12.4L10.4 17.4L12.8 16.2L10.4 11.4L15.2 11Z", "", "")
        case .spark: ("", "M10 1.5C10.7 6.6 13.4 9.3 18.5 10C13.4 10.7 10.7 13.4 10 18.5C9.3 13.4 6.6 10.7 1.5 10C6.6 9.3 9.3 6.6 10 1.5Z", "")
        case .star: ("", "M10 1.8L12.6 7.1L18.4 7.9L14.2 12L15.2 17.8L10 15L4.8 17.8L5.8 12L1.6 7.9L7.4 7.1Z", "")
        case .heart: (Self.love, "", "")
        case .heartFull: (Self.love, Self.love, "")
        case .heartOff: (Self.love + "M3 17.5L17 2.5", "", "")
        case .eyeOff: ("M1.5 9C4 12 7 13.2 10 13.2C13 13.2 16 12 18.5 9M4 11.7L2.5 13.7M10 13.2L10 15.8M16 11.7L17.5 13.7", "", "")
        case .warning: ("M10 3L17.8 16.5L2.2 16.5ZM10 8L10 11.6", "", "M10 14L10 14.01")
        case .merge: ("M4.5 3L4.5 5.5C4.5 9 10 8.5 10 12.5L10 17M15.5 3L15.5 5.5C15.5 9 10 8.5 10 12.5M7 14L10 17L13 14", "", "")
        case .crop: ("M5.5 2L5.5 14.5L18 14.5M2 5.5L14.5 5.5L14.5 18", "", "")
        case .resize: ("M3.5 7.5L3.5 5C3.5 4.2 4.2 3.5 5 3.5L15 3.5C15.8 3.5 16.5 4.2 16.5 5L16.5 15C16.5 15.8 15.8 16.5 15 16.5L12.5 16.5M3.5 11L9 11L9 16.5L3.5 16.5Z", "", "")
        case .expand: ("M12 3L17 3L17 8M17 3L11.5 8.5M8 17L3 17L3 12M3 17L8.5 11.5", "", "")
        case .arrow: ("M3.5 10L16.5 10M11.5 5L16.5 10L11.5 15", "", "")
        case .toStart: ("M3 4L3 16M17 10L6.5 10M11 5.5L6.5 10L11 14.5", "", "")
        case .photo: (Self.box + "M3 14.2L7.5 9.5L11 13L13.4 10.6L17 14.2", "", "M13.2 7.3L13.21 7.3")
        case .photoOff: (Self.box + "M2.5 17.8L17.5 2.2", "", "")
        case .photos: (Self.pair + "M6.4 14.8L10 11.2L12.4 13.6L14 12L17 15", "", "")
        case .addRect: (Self.box + "M10 7L10 13M7 10L13 10", "", "")
        case .addStack: (Self.pair + "M11.75 9.2L11.75 14.3M9.2 11.75L14.3 11.75", "", "")
        case .copy: (Self.pair, "", "")
        case .gallery: (Self.box + "M2.5 11.5L17.5 11.5M7.5 11.5L7.5 16.5M12.5 11.5L12.5 16.5", "", "")
        case .spread: (Self.box + "M10 3.5L10 16.5", "", "")
        case .timeline: ("M2 6.5L18 6.5M2 13.5L18 13.5M6.5 6.5L6.5 13.5M11 6.5L11 13.5M15 6.5L15 13.5", "", "")
        case .panel: (Self.box + "M12.5 3.5L12.5 16.5", "", "")
        case .front: ("M10 2.5L17.5 6.5L10 10.5L2.5 6.5ZM2.5 10L10 14L17.5 10M2.5 13.5L10 17.5L17.5 13.5", "M10 2.5L17.5 6.5L10 10.5L2.5 6.5Z", "")
        case .behind: ("M10 2.5L17.5 6.5L10 10.5L2.5 6.5ZM10 9.5L17.5 13.5L10 17.5L2.5 13.5Z", "M10 9.5L17.5 13.5L10 17.5L2.5 13.5Z", "")
        case .quote: ("M3 4L3 16M7 5L17 5M7 10L17 10M7 15L13 15", "", "")
        case .text: ("M4 6L4 3.5L16 3.5L16 6M10 3.5L10 16.5M7.5 16.5L12.5 16.5", "", "")
        case .scissors: ("M7.5 5C7.5 6.4 6.4 7.5 5 7.5C3.6 7.5 2.5 6.4 2.5 5C2.5 3.6 3.6 2.5 5 2.5C6.4 2.5 7.5 3.6 7.5 5ZM7.5 15C7.5 16.4 6.4 17.5 5 17.5C3.6 17.5 2.5 16.4 2.5 15C2.5 13.6 3.6 12.5 5 12.5C6.4 12.5 7.5 13.6 7.5 15ZM7 6.5L17.5 14.5M7 13.5L17.5 5.5", "", "")
        case .focus: ("M2.5 6.5L2.5 2.5L6.5 2.5M13.5 2.5L17.5 2.5L17.5 6.5M17.5 13.5L17.5 17.5L13.5 17.5M6.5 17.5L2.5 17.5L2.5 13.5M12.6 10C12.6 11.44 11.44 12.6 10 12.6C8.56 12.6 7.4 11.44 7.4 10C7.4 8.56 8.56 7.4 10 7.4C11.44 7.4 12.6 8.56 12.6 10Z", "", "")
        case .funnel: ("M2.5 3.5L17.5 3.5L11.8 10.5L11.8 16.5L8.2 14.5L8.2 10.5Z", "", "")
        case .none: (Self.circle + "M4.7 4.7L15.3 15.3", "", "")
        case .person: ("M13.5 6.5C13.5 8.4 11.9 10 10 10C8.1 10 6.5 8.4 6.5 6.5C6.5 4.6 8.1 3 10 3C11.9 3 13.5 4.6 13.5 6.5ZM3.5 17C4 13.8 6.6 12.5 10 12.5C13.4 12.5 16 13.8 16.5 17", "", "")
        case .eraser: ("M8 16.5L17 16.5M4 12.5L11.5 4.3L16.5 8.9L9.7 16.5L7.2 16.5Z", "", "")
        }
    }
    /// Cada desenho é lido uma vez só.
    static let paths: [Glyph: (line: Path, fill: Path, dots: Path)] = Dictionary(uniqueKeysWithValues: allCases.map { let d = $0.data; return ($0, (read(d.line), read(d.fill), read(d.dots))) })

    /// Lê M, L, C e Z, sempre com coordenadas absolutas.
    static func read(_ s: String) -> Path {
        var p = Path(), op: Character = "M", n: [CGFloat] = [], w = ""
        func number() { if let v = Double(w) { n.append(CGFloat(v)) }; w = "" }
        func flush() {
            switch op {
            case "M": if n.count == 2 { p.move(to: CGPoint(x: n[0], y: n[1])) }
            case "L": if n.count == 2 { p.addLine(to: CGPoint(x: n[0], y: n[1])) }
            case "C": if n.count == 6 { p.addCurve(to: CGPoint(x: n[4], y: n[5]), control1: CGPoint(x: n[0], y: n[1]), control2: CGPoint(x: n[2], y: n[3])) }
            default: p.closeSubpath()
            }
            n = []
        }
        guard !s.isEmpty else { return p }
        for c in s.dropFirst() { if c.isLetter { number(); flush(); op = c } else if c == " " { number() } else { w.append(c) } }
        number(); flush(); return p
    }
}

struct Ico: View {
    var g: Glyph, side: CGFloat, weight: CGFloat
    init(_ g: Glyph, _ side: CGFloat = 16, weight: CGFloat = 1.6) { self.g = g; self.side = side; self.weight = weight }
    private struct Drawn: Shape { let p: Path; func path(in r: CGRect) -> Path { p.applying(CGAffineTransform(scaleX: r.width / 20, y: r.height / 20)) } }
    private func pen(_ w: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: w * side / 20, lineCap: .round, lineJoin: .round) }
    var body: some View {
        if let d = Glyph.paths[g] {
            ZStack {
                Drawn(p: d.line).stroke(style: pen(weight))
                if !d.fill.isEmpty { Drawn(p: d.fill).fill() }
                if !d.dots.isEmpty { Drawn(p: d.dots).stroke(style: pen(2.6)) }
            }.frame(width: side, height: side).accessibilityHidden(true)
        }
    }
}
