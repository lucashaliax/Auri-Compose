import Foundation

public enum AppLanguage: String, CaseIterable, Sendable { case portugues = "Português", english = "English" }

/// A língua em uso. Quem chama `tr` ao desenhar é redesenhado quando ela muda.
@Observable public final class Language: @unchecked Sendable {
    public static let shared = Language()
    public var current = AppLanguage.portugues
    public static var english: Bool { shared.current == .english }
    public static var locale: Locale { Locale(identifier: english ? "en_US" : "pt_BR") }

    /// Português → inglês. As frases com valores usam `{}`; `{1}` e `{2}` trocam a ordem deles.
    public static let table: [String: String] = Dictionary(uniqueKeysWithValues: English.lines.split(separator: "\n").map { line in
        let p = line.components(separatedBy: " => ")
        precondition(p.count == 2, "\(line)")
        return (p[0].replacingOccurrences(of: "\\n", with: "\n"), p[1].replacingOccurrences(of: "\\n", with: "\n"))
    })
    static func fill(_ text: String, _ values: [String]) -> String {
        guard !values.isEmpty else { return text }
        var out = "", rest = Substring(text), next = 0
        while let open = rest.range(of: #"\{[0-9]?\}"#, options: .regularExpression) {
            out += rest[..<open.lowerBound]
            let k = Int(rest[open].dropFirst().dropLast()).map { $0 - 1 } ?? next
            out += values.indices.contains(k) ? values[k] : ""
            next += 1; rest = rest[open.upperBound...]
        }
        return out + rest
    }
    /// "Abertura##camera": a mesma palavra com dois sentidos. O que vem depois de ## não aparece.
    static func text(_ key: String) -> String { (english ? table[key] : nil) ?? key.components(separatedBy: "##")[0] }
}

/// Uma frase da tela: o texto fixo é a chave da tradução; os valores entram depois.
public struct Words: ExpressibleByStringInterpolation {
    var key = "", values: [String] = []
    public struct StringInterpolation: StringInterpolationProtocol {
        var key = "", values: [String] = []
        public init(literalCapacity: Int, interpolationCount: Int) {}
        public mutating func appendLiteral(_ s: String) { key += s }
        public mutating func appendInterpolation(_ v: some CustomStringConvertible) { key += "{}"; values.append(v.description) }
    }
    /// Em português, já com os valores: serve de nome fixo, igual nas duas línguas.
    public var raw: String { Language.fill(key.components(separatedBy: "##")[0], values) }
    public init(stringLiteral s: String) { key = s }
    public init(stringInterpolation s: StringInterpolation) { key = s.key; values = s.values }
}

/// O texto na língua da interface.
public func tr(_ w: Words) -> String { Language.fill(Language.text(w.key), w.values) }
/// Para nomes que também servem de chave no app.
public func tr(key: String) -> String { Language.text(key) }
