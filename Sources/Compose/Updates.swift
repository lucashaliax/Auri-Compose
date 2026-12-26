import AppKit

/// Procura versão nova no GitHub, só quando a pessoa pede: o app não fala com a rede por conta própria.
/// O repositório é privado. Quem conversa com o GitHub é o programa `gh`, já conectado à conta; o app não guarda senha nem chave.
@MainActor @Observable final class Updates {
    static let shared = Updates()
    enum State: Equatable { case idle, checking, latest, found(String), failed(String) }
    private(set) var state = State.idle
    static let page = URL(string: "https://github.com/lucashaliax/auri-compose/releases")!
    private static func info(_ k: String) -> String { Bundle.main.object(forInfoDictionaryKey: k) as? String ?? "" }
    static var version: String { info("CFBundleShortVersionString") }
    static var build: String { info("CFBundleVersion") }

    var text: String {
        switch state {
        case .idle: ""
        case .checking: "Procurando…"
        case .latest: "Você já tem a versão mais nova."
        case .found(let v): "A versão \(v) está disponível. Abra no GitHub para baixar."
        case .failed(let s): s
        }
    }
    func check() {
        guard state != .checking else { return }
        guard let gh = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh", NSHomeDirectory() + "/.local/bin/gh"].first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else { state = .failed("Este Mac não está conectado ao GitHub. Abra a página para ver as versões."); return }
        state = .checking
        Task {
            let tag = await Task.detached { Self.latest(gh) }.value
            guard let tag, tag.hasPrefix("v") else { state = .failed("Não consegui falar com o GitHub. Confira a internet e tente de novo."); return }
            let v = String(tag.dropFirst()); state = Self.newer(v, than: Self.version) ? .found(v) : .latest
        }
    }
    nonisolated static func newer(_ a: String, than b: String) -> Bool { a.compare(b, options: .numeric) == .orderedDescending }
    private nonisolated static func latest(_ gh: String) -> String? {
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: gh); p.arguments = ["api", "repos/lucashaliax/auri-compose/releases/latest", "--jq", ".tag_name"]
        p.standardOutput = out; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return nil }
        let stop = DispatchWorkItem { p.terminate() }; DispatchQueue.global().asyncAfter(deadline: .now() + 20, execute: stop)
        let d = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit(); stop.cancel()
        return p.terminationStatus == 0 ? String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) : nil
    }
}
