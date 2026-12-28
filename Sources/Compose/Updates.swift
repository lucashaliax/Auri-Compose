import SwiftUI
import ComposeCore

/// Procura versões novas, publicadas no GitHub: sozinho, enquanto o app está aberto, ou quando a pessoa pede. Instalar é sempre um clique dela.
/// É a única coisa que o app faz na internet, e dá para desligar em Preferências.
/// Quem conversa com o GitHub é o `curl` do macOS, como no Select: sem conta, senha nem chave. Só lê a página pública das versões, e nada da pessoa nem dos álbuns é enviado.
@MainActor @Observable final class Updates {
    static let shared = Updates()
    enum State: Equatable { case idle, checking, latest, found(String), installing(String), failed(String) }
    private(set) var state = State.idle
    nonisolated static let page = URL(string: "https://github.com/lucashaliax/Auri-Compose/releases")!
    private nonisolated static let file = "AuriCompose.zip", curl = "/usr/bin/curl"
    private static func info(_ k: String) -> String { Bundle.main.object(forInfoDictionaryKey: k) as? String ?? "" }
    static var version: String { info("CFBundleShortVersionString") }
    static var build: String { info("CFBundleVersion") }

    /// A janela de aviso, uma vez por versão e só na tela inicial. Dentro de um álbum, basta o botão no topo.
    var announce = false
    /// Só na prova da atualização: libera a busca automática no app de teste.
    @ObservationIgnored static var trying = false
    @ObservationIgnored private var looked = Date.distantPast

    /// Ao abrir e, depois, de hora em hora.
    func watch() {
        guard Files.test == nil else { return }
        Task { try? await Task.sleep(for: .seconds(4)); while true { look(every: 3000); try? await Task.sleep(for: .seconds(3600)) } }
    }
    /// Procura sem mostrar nada. Sem internet, fica como está.
    func look(every s: Double) {
        guard Files.test == nil || Self.trying, Prefs.shared.autoUpdate, !working, Date().timeIntervalSince(looked) > s else { return }
        looked = Date()
        Task {
            guard let v = await Task.detached(operation: { Self.newest() }).value, !working, Self.newer(v, than: Self.version) else { return }
            found(v)
        }
    }
    func found(_ v: String) {
        let m = AppModel.shared
        withAnimation(Motion.open) { state = .found(v) }
        if m.editor == nil, m.dialog == nil, m.tour == nil, !m.welcome, !m.splash, UserDefaults.standard.string(forKey: "avisada") != v { UserDefaults.standard.set(v, forKey: "avisada"); announce = true }
    }
    /// O endereço "última versão" leva ao da versão mais nova, que termina com o número dela.
    nonisolated static func newest(_ page: URL = page) -> String? {
        guard let t = try? run(curl, ["-fsSLI", "--proto", "=https", "--proto-redir", "=https", "--max-time", "20", "-o", "/dev/null", "-w", "%{url_effective}", page.appending(path: "latest").absoluteString], limit: 25),
              let u = URL(string: t), u.host() == page.host(), u.deletingLastPathComponent().lastPathComponent == "tag" else { return nil }
        return number(u.lastPathComponent)
    }
    /// "v1.2" vira "1.2". Só números e pontos: o texto entra no endereço do download.
    nonisolated static func number(_ tag: String) -> String? { tag.wholeMatch(of: #/v(\d+(\.\d+)*)/#).map { String($0.1) } }

    var working: Bool { switch state { case .checking, .installing: true; default: false } }
    var text: String {
        switch state {
        case .idle: ""
        case .checking: tr("Procurando…")
        case .latest: tr("Você já tem a versão mais nova.")
        case .found(let v): tr("A versão \(v) está disponível. O app fecha e abre de novo sozinho.")
        case .installing(let v): tr("Baixando e conferindo a versão \(v)…")
        case .failed(let s): s
        }
    }

    func check() {
        guard !working else { return }
        state = .checking
        Task {
            guard let v = await Task.detached(operation: { Self.newest() }).value else { state = .failed(tr("Não consegui falar com o GitHub. Confira a internet e tente de novo.")); return }
            state = Self.newer(v, than: Self.version) ? .found(v) : .latest
        }
    }
    nonisolated static func newer(_ a: String, than b: String) -> Bool { a.compare(b, options: .numeric) == .orderedDescending }

    /// Baixa, confere a assinatura, troca o app e abre de novo. O atual só sai do lugar depois de tudo conferido.
    func install(_ version: String) {
        guard !working else { return }
        let busy = tr("O app está trabalhando. Espere terminar e tente de novo.")
        guard AppModel.shared.editor?.task == nil else { if case .preferencias = AppModel.shared.dialog { state = .failed(busy) } else { state = .found(version); AppModel.shared.problem = busy }; return }
        state = .installing(version)
        let here = Bundle.main.bundleURL
        Task {
            do {
                let new = try await Task.detached { try Self.fetch(version, for: here) }.value
                defer { try? FileManager.default.removeItem(at: new.deletingLastPathComponent()) }
                guard AppModel.shared.editor?.task == nil else { if case .preferencias = AppModel.shared.dialog { state = .failed(busy) } else { state = .found(version); AppModel.shared.problem = busy }; return }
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
            } catch {
                let t = (error as? Problem)?.text ?? tr("Não foi possível trocar o app nesta pasta. Nada foi mudado.")
                // Fora das Preferências, o motivo aparece num aviso, e o botão continua valendo.
                if case .preferencias = AppModel.shared.dialog { state = .failed(t) } else { state = .found(version); AppModel.shared.problem = t }
            }
        }
    }
    struct Problem: Error { let text: String }

    nonisolated static func fetch(_ version: String, for here: URL) throws -> URL {
        // No mesmo disco do app, para a troca ser uma só.
        let folder = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: here, create: true)
        do {
            let from = page.appending(path: "download/v\(version)/\(file)"), zip = folder.appending(path: file)
            do { try run(curl, ["-fsSL", "--proto", "=https", "--proto-redir", "=https", "-o", zip.path, from.absoluteString], limit: 900) } catch { throw Problem(text: tr("O download não terminou. Tente de novo.")) }
            do { try run("/usr/bin/ditto", ["-x", "-k", zip.path, folder.path], limit: 120) } catch { throw Problem(text: tr("O download não terminou. Tente de novo.")) }
            guard let new = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first(where: { $0.pathExtension == "app" }) else { throw Problem(text: tr("O download não terminou. Tente de novo.")) }
            guard trusted(new), Bundle(url: new)?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String == version else { throw Problem(text: tr("A versão baixada não tem a assinatura do Auri Compose. Nada foi mudado.")) }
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
    @discardableResult private nonisolated static func run(_ tool: String, _ arguments: [String], limit: Double) throws -> String {
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: tool); p.arguments = arguments; p.standardOutput = out; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
        try p.run()
        let stop = DispatchWorkItem { p.terminate() }; DispatchQueue.global().asyncAfter(deadline: .now() + limit, execute: stop)
        let d = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit(); stop.cancel()
        guard p.terminationStatus == 0 else { throw CocoaError(.executableLoad) }
        return String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
