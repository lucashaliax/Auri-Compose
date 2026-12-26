import AppKit

/// Procura e instala versões novas, publicadas no GitHub. Só quando a pessoa pede: o app não fala com a rede por conta própria.
/// O repositório é privado. Quem conversa com o GitHub é o programa `gh`, já conectado à conta; o app não guarda senha nem chave.
@MainActor @Observable final class Updates {
    static let shared = Updates()
    enum State: Equatable { case idle, checking, latest, found(String), installing(String), failed(String) }
    private(set) var state = State.idle
    static let page = URL(string: "https://github.com/lucashaliax/auri-compose/releases")!
    private nonisolated static let repo = "lucashaliax/auri-compose", file = "AuriCompose.zip"
    private static func info(_ k: String) -> String { Bundle.main.object(forInfoDictionaryKey: k) as? String ?? "" }
    static var version: String { info("CFBundleShortVersionString") }
    static var build: String { info("CFBundleVersion") }

    var working: Bool { switch state { case .checking, .installing: true; default: false } }
    var text: String {
        switch state {
        case .idle: ""
        case .checking: "Procurando…"
        case .latest: "Você já tem a versão mais nova."
        case .found(let v): "A versão \(v) está disponível. O app fecha e abre de novo sozinho."
        case .installing(let v): "Baixando e conferindo a versão \(v)…"
        case .failed(let s): s
        }
    }
    private static var gh: String? { [NSHomeDirectory() + "/.local/bin/gh", "/opt/homebrew/bin/gh", "/usr/local/bin/gh"].first { FileManager.default.isExecutableFile(atPath: $0) } }

    func check() {
        guard !working else { return }
        guard let gh = Self.gh else { state = .failed("Este Mac não está conectado ao GitHub. Abra a página para ver as versões."); return }
        state = .checking
        Task {
            let tag = await Task.detached { try? Self.run(gh, ["api", "repos/\(Self.repo)/releases/latest", "--jq", ".tag_name"], limit: 20) }.value
            guard let tag, tag.hasPrefix("v") else { state = .failed("Não consegui falar com o GitHub. Confira a internet e tente de novo."); return }
            let v = String(tag.dropFirst()); state = Self.newer(v, than: Self.version) ? .found(v) : .latest
        }
    }
    nonisolated static func newer(_ a: String, than b: String) -> Bool { a.compare(b, options: .numeric) == .orderedDescending }

    /// Baixa, confere a assinatura, troca o app e abre de novo. O atual só sai do lugar depois de tudo conferido.
    func install(_ version: String) {
        guard !working, let gh = Self.gh else { return }
        let busy = "O app está trabalhando. Espere terminar e tente de novo."
        guard AppModel.shared.editor?.task == nil else { state = .failed(busy); return }
        state = .installing(version)
        let here = Bundle.main.bundleURL
        Task {
            do {
                let new = try await Task.detached { try Self.fetch(gh, version, for: here) }.value
                defer { try? FileManager.default.removeItem(at: new.deletingLastPathComponent()) }
                guard AppModel.shared.editor?.task == nil else { state = .failed(busy); return }
                AppModel.shared.editor?.saveNow()
                _ = try FileManager.default.replaceItemAt(here, withItemAt: new)
                #if ROTEIRO
                state = .latest
                #else
                let p = Process()
                p.executableURL = URL(fileURLWithPath: "/bin/sh")
                p.arguments = ["-c", "while kill -0 \"$0\" 2>/dev/null; do sleep 0.2; done; touch \"$1\"; open \"$1\"", "\(ProcessInfo.processInfo.processIdentifier)", here.path]
                try p.run()
                NSApp.terminate(nil)
                #endif
            } catch { state = .failed((error as? Problem)?.text ?? "Não foi possível trocar o app nesta pasta. Nada foi mudado.") }
        }
    }
    private struct Problem: Error { let text: String }

    private nonisolated static func fetch(_ gh: String, _ version: String, for here: URL) throws -> URL {
        // No mesmo disco do app, para a troca ser uma só.
        let folder = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: here, create: true)
        do {
            do { _ = try run(gh, ["release", "download", "v" + version, "-R", repo, "-p", file, "-D", folder.path], limit: 900) } catch { throw Problem(text: "O download não terminou. Tente de novo.") }
            _ = try run("/usr/bin/ditto", ["-x", "-k", folder.appending(path: file).path, folder.path], limit: 120)
            guard let new = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first(where: { $0.pathExtension == "app" }) else { throw Problem(text: "O download não terminou. Tente de novo.") }
            guard trusted(new), Bundle(url: new)?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String == version else { throw Problem(text: "A versão baixada não tem a assinatura do Auri Compose. Nada foi mudado.") }
            return new
        } catch { try? FileManager.default.removeItem(at: folder); throw error }
    }
    /// Íntegro e assinado por quem assinou este aqui. Sem isso, qualquer arquivo posto no GitHub viraria o app.
    private nonisolated static func trusted(_ app: URL) -> Bool {
        var me: SecCode?, mine: SecStaticCode?, rule: SecRequirement?, new: SecStaticCode?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me, SecCodeCopyStaticCode(me, [], &mine) == errSecSuccess, let mine,
              SecCodeCopyDesignatedRequirement(mine, [], &rule) == errSecSuccess, let rule,
              SecStaticCodeCreateWithPath(app as CFURL, [], &new) == errSecSuccess, let new else { return false }
        return SecStaticCodeCheckValidity(new, SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckNestedCode | kSecCSCheckAllArchitectures), rule) == errSecSuccess
    }
    private nonisolated static func run(_ tool: String, _ arguments: [String], limit: Double) throws -> String {
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: tool); p.arguments = arguments; p.standardOutput = out; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
        try p.run()
        let stop = DispatchWorkItem { p.terminate() }; DispatchQueue.global().asyncAfter(deadline: .now() + limit, execute: stop)
        let d = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit(); stop.cancel()
        guard p.terminationStatus == 0 else { throw CocoaError(.executableLoad) }
        return String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
