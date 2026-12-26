import Testing
import Foundation
import CryptoKit
@testable import ComposeCore

/// Impressão digital de todos os layouts e da ordem deles. Muda só quando o motor muda de propósito.
@Test func layoutsContinuamOsMesmos() {
    var h = SHA256()
    for s in ["H", "V", "HV", "VHV", "HVHV", "VHHVVH", "HVHHVVHV", "HHHHHHHH", "VVVVVV", "HVHVHVHVHVHV"] { for l in LayoutEngine(spec: album).layouts(for: fotos(s)) { h.update(data: Data((l.id + LayoutEngine.signature(l.rects)).utf8)) } }
    let d = h.finalize().prefix(8).map { String(format: "%02x", $0) }.joined(); print("prova: impressão dos layouts \(d)"); #expect(d == "baaeb93dce13225d")
}
