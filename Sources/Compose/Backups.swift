import Foundation
import ComposeCore

/// Cópias de segurança neste Mac, uma pasta por projeto. Servem quando o arquivo se danifica ou o disco some.
enum Backups {
    static let queue = DispatchQueue(label: "lamina.gravar", qos: .userInitiated)
    static let root = Files.make(Files.support.appendingPathComponent("Copias", isDirectory: true))
    static func folder(_ u: URL) -> URL { Files.make(root.appendingPathComponent(Files.hash(u.standardizedFileURL.path), isDirectory: true)) }
    static func pending(_ u: URL) -> URL { folder(u).appendingPathComponent("pendente.lamina") }

    static func last(_ u: URL) -> URL { folder(u).appendingPathComponent("ultima.lamina") }

    /// Primeiro guarda neste Mac, depois grava no lugar certo. Só então a cópia pendente deixa de ser necessária.
    static func commit(_ d: Data, _ u: URL) throws {
        let p = pending(u)
        try? d.write(to: p, options: .atomic)
        try Safe.write(d, to: u)
        // A última versão gravada fica sempre guardada aqui também.
        if rename(p.path, last(u).path) != 0 { try? FileManager.default.removeItem(at: p) }
        keep(d, u, every: 600)
    }
    /// Guarda uma versão com data. Ficam as 20 últimas.
    static func keep(_ d: Data, _ u: URL, every: TimeInterval) {
        let l = dated(u)
        // Abrir e fechar sem mudar nada não cria versão repetida.
        if let f = l.first, (try? Data(contentsOf: f)) == d { return }
        if let t = l.first.flatMap({ try? FileManager.default.attributesOfItem(atPath: $0.path)[.modificationDate] as? Date }), Date().timeIntervalSince(t) < every { return }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        try? d.write(to: folder(u).appendingPathComponent(f.string(from: Date()) + ".lamina"), options: .atomic)
        for o in dated(u).dropFirst(20) { try? FileManager.default.removeItem(at: o) }
    }
    struct Version: Identifiable, Sendable { var id: String, project: Project, date: Date }
    /// Versões que ainda abrem, da mais nova para a mais antiga.
    static func versions(_ u: URL) -> [Version] { dated(u).compactMap { f in (try? Project.load(f)).map { Version(id: f.lastPathComponent, project: $0, date: $0.modified) } }.sorted { $0.date > $1.date } }
    static func dated(_ u: URL) -> [URL] { list(folder(u)).filter { !["pendente.lamina", "ultima.lamina"].contains($0.lastPathComponent) } }
    private static func list(_ d: URL) -> [URL] { ((try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "lamina" }.sorted { $0.lastPathComponent > $1.lastPathComponent } }

    /// A melhor cópia de um projeto que não abre mais. Se a pasta mudou de lugar, procura pelo nome.
    static func rescue(_ u: URL) -> Project? {
        let near = [pending(u), last(u)] + dated(u)
        if let p = near.lazy.compactMap({ try? Project.load($0) }).max(by: { $0.modified < $1.modified }) { return p }
        let name = u.deletingPathExtension().lastPathComponent
        let all = ((try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []).flatMap(list)
        return all.lazy.compactMap { try? Project.load($0) }.filter { Files.safeName($0.name) == name }.max { $0.modified < $1.modified }
    }
    /// Mudanças que não chegaram ao arquivo, porque o disco caiu ou o app foi interrompido.
    static func unsaved(_ u: URL, than p: Project) -> Project? {
        let f = pending(u)
        guard let q = try? Project.load(f) else { return nil }
        if q.id == p.id, q.modified >= p.modified, q.spreads != p.spreads || q.photos != p.photos || q.spec != p.spec { return q }
        if let d = try? Data(contentsOf: f) { keep(d, u, every: 0) }
        try? FileManager.default.removeItem(at: f); return nil
    }
}
