import Testing
import Foundation
@testable import ComposeCore

@Suite(.serialized) struct LanguageTests {
    @Test func tabelaInteira() {
        for (pt, en) in Language.table {
            #expect(pt.components(separatedBy: "{").count == en.components(separatedBy: "{").count, "valores: \(pt)")
            #expect(pt.hasPrefix(" ") == en.hasPrefix(" ") && pt.hasSuffix(" ") == en.hasSuffix(" "), "espaços: \(pt)")
        }
    }
    @Test func frases() {
        #expect(Words("Montar \(3) \("lâminas")").raw == "Montar 3 lâminas")
        #expect(Words("Abertura##camera").raw == "Abertura")
        #expect(tr("Abertura##camera") == "Abertura")
        #expect(Language.fill("{2} de {1}", ["a", "b"]) == "b de a")
        #expect(tr("Texto que não está na tabela \(1)") == "Texto que não está na tabela 1")
    }
}
