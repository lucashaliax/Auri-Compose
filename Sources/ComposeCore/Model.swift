import Foundation
import CoreGraphics

// Medidas da lâmina: a altura vale sempre 1. A largura é a proporção da lâmina (2 num álbum quadrado).

public struct Photo: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var path: String
    public var width: Int
    public var height: Int
    public var date: Date?
    public var stars = 0
    public var label: String?
    public var camera: String?
    public var exposure: String?
    public var hasProfile = true
    /// Onde está o assunto, de 0 a 1, com o zero no alto à esquerda. `nil` enquanto não foi procurado.
    public var subject: CGRect?
    /// Uma frase ocupa o lugar de uma foto na lâmina.
    public var phrase: Phrase?

    public init(path: String, width: Int, height: Int) {
        self.path = path; self.width = width; self.height = height
    }
    public init(phrase: Phrase) { path = ""; width = 1000; height = 1000; self.phrase = phrase }
    public var url: URL { URL(fileURLWithPath: path) }
    public var name: String { if let f = phrase { return f.text.isEmpty ? tr("Frase") : f.text }; return url.deletingPathExtension().lastPathComponent }
    public var folder: String { url.deletingLastPathComponent().lastPathComponent }
    public var aspect: CGFloat { CGFloat(max(width, 1)) / CGFloat(max(height, 1)) }
    public var orientation: Character { aspect > 1.05 ? "H" : aspect < 0.95 ? "V" : "Q" }
}

/// Enquadramento. `cx` e `cy` são o ponto da foto que fica no meio do quadro; `nil` é automático.
public struct Crop: Codable, Hashable, Sendable {
    public var scale: CGFloat = 1
    public var cx: CGFloat?
    public var cy: CGFloat?
    public var angle: CGFloat = 0
    public init() {}
    public init(scale: CGFloat, cx: CGFloat?, cy: CGFloat?, angle: CGFloat = 0) {
        self.scale = scale; self.cx = cx; self.cy = cy; self.angle = angle
    }
}

/// Ajustes de tonalidade, só no álbum. A foto original não muda.
public struct Tone: Codable, Hashable, Sendable {
    public enum BW: String, Codable, CaseIterable, Sendable { case original, neutro, suave, contraste, quente
        public var title: String { switch self { case .original: "Original"; case .neutro: tr("P&B neutro"); case .suave: tr("P&B suave"); case .contraste: tr("P&B contrastado"); case .quente: tr("P&B quente") } }
    }
    public var brightness: Double = 0
    public var contrast: Double = 0
    public var bw = BW.original
    public init() {}
    public var isNeutral: Bool { self == Tone() }
}

public enum LayoutFilter: String, Codable, CaseIterable, Sendable { case todos, semQuadrados, so32
    public var title: String { switch self { case .todos: tr("Todos os modelos"); case .semQuadrados: tr("Sem molduras quadradas"); case .so32: tr("Só molduras 3:2") } }
    public var short: String { switch self { case .todos: tr("Todos"); case .semQuadrados: tr("Sem quadrados"); case .so32: tr("Só 3:2") } }
    /// Se um quadro com esta proporção é permitido.
    public func allows(_ a: CGFloat) -> Bool {
        switch self { case .todos: true; case .semQuadrados: a < 0.9 || a > 1.11; case .so32: abs(a - 1.5) < 0.05 || abs(a - 2 / 3) < 0.025 }
    }
}

public enum Unit: String, Codable, CaseIterable, Sendable { case cm, mm, pol
    public var title: String { switch self { case .cm: tr("Centímetros"); case .mm: tr("Milímetros"); case .pol: tr("Polegadas") } }
    public func show(_ cm: CGFloat) -> Double { Double(self == .cm ? cm : self == .mm ? cm * 10 : cm / 2.54) }
    public func toCM(_ v: Double) -> CGFloat { CGFloat(self == .cm ? v : self == .mm ? v / 10 : v * 2.54) }
}

public struct Item: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var photoID: UUID
    public var rect: CGRect = .zero
    public var crop = Crop()
    public var opacity: CGFloat = 1
    public var borderPt: CGFloat = 0
    public var borderHex = 0x000000
    public var radiusPt: CGFloat?
    public var tone: Tone?
    public init(photoID: UUID) { self.photoID = photoID }
}

public struct TextItem: Codable, Identifiable, Hashable, Sendable {
    public enum Align: String, Codable, Sendable, CaseIterable { case left, center, right }
    public var id = UUID()
    public var text = tr("Texto")
    public var rect: CGRect
    public var font = "Inter Tight"
    public var sizePt: CGFloat = 24
    public var hex = 0x1B1C1D
    public var align = Align.center
    public init(rect: CGRect) { self.rect = rect }
}

public struct Spread: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var items: [Item] = []
    public var texts: [TextItem] = []
    /// Receita do layout calculado. Vazio quando a lâmina foi mexida à mão.
    public var layoutID: String?
    public var backgroundHex: Int?
    public var gapPt: CGFloat?
    public var backgroundPhoto: UUID?
    public var backgroundOpacity: CGFloat = 1
    public init() {}
}

public struct AlbumSpec: Codable, Hashable, Sendable {
    public var name: String
    public var widthCM: CGFloat
    public var heightCM: CGFloat
    public var dpi: CGFloat = 300
    public var trimCM: CGFloat = 0
    public var safeCM: CGFloat = 0.5
    public var gapPt: CGFloat = 4
    public var backgroundHex = 0xFFFFFF
    public var minPages = 20
    public var maxPages = 100
    public var allowCross = true
    // Opcionais, para os projetos antigos continuarem abrindo.
    public var imageBorderPt: CGFloat?
    public var imageBorderHex: Int?
    public var layoutFilter: LayoutFilter?
    public var profile: String?
    public var unit: Unit?
    public var filter: LayoutFilter { get { layoutFilter ?? .todos } set { layoutFilter = newValue } }
    public var units: Unit { get { unit ?? .cm } set { unit = newValue } }
    public var adobe: Bool { get { profile == "adobe" } set { profile = newValue ? "adobe" : "sRGB" } }

    public init(name: String, widthCM: CGFloat, heightCM: CGFloat) {
        self.name = name; self.widthCM = widthCM; self.heightCM = heightCM
    }
    /// Largura da lâmina, com a altura valendo 1.
    public var W: CGFloat { widthCM / heightCM }
    public func units(pt: CGFloat) -> CGFloat { pt / 72 * 2.54 / heightCM }
    public func units(cm: CGFloat) -> CGFloat { cm / heightCM }
    public var pixelWidth: Int { Int((widthCM / 2.54 * dpi).rounded()) }
    public var pixelHeight: Int { Int((heightCM / 2.54 * dpi).rounded()) }

    /// Tamanhos do álbum fechado. A lâmina tem o dobro da largura.
    public static let squares: [AlbumSpec] = [
        .init(name: "20 × 20", widthCM: 40, heightCM: 20), .init(name: "25 × 25", widthCM: 50, heightCM: 25),
        .init(name: "30 × 30", widthCM: 60.96, heightCM: 30.48), .init(name: "35 × 35", widthCM: 70, heightCM: 35),
    ]
    public static let wides: [AlbumSpec] = [
        .init(name: "25 × 20", widthCM: 50, heightCM: 20), .init(name: "30 × 20", widthCM: 60, heightCM: 20),
        .init(name: "35 × 25", widthCM: 70, heightCM: 25), .init(name: "40 × 30", widthCM: 80, heightCM: 30),
    ]
    public static var standard: AlbumSpec { squares[2] }
}

public struct Project: Codable, Identifiable, Sendable {
    public var version = 1
    public var id = UUID()
    public var name: String
    public var created = Date()
    public var modified = Date()
    public var exported: Date?
    public var spec: AlbumSpec
    public var photos: [Photo] = []
    public var spreads: [Spread] = []
    public init(name: String, spec: AlbumSpec) { self.name = name; self.spec = spec }

    public static func load(_ url: URL) throws -> Project {
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        let raw = try Data(contentsOf: url)
        struct Head: Decodable { var version: Int }
        if let h = try? d.decode(Head.self, from: raw), h.version > 1 { throw ProjectError.newer }
        var p = try d.decode(Project.self, from: raw); p.heal(); return p
    }
    public func save(_ url: URL) throws {
        try Safe.write(data(), to: url)
    }
}
