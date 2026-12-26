import SwiftUI
import CryptoKit
import ComposeCore

/// Miniaturas e prévias. Os originais só são lidos.
final class ImageLoader: @unchecked Sendable {
    static let shared = ImageLoader()
    enum Tier: Int { case thumb = 512, preview = 2000, large = 4000 }
    private let cache = NSCache<NSString, CGImage>()
    private let queue = OperationQueue()
    private let dir = Files.caches.appendingPathComponent("Miniaturas", isDirectory: true)

    init() {
        queue.maxConcurrentOperationCount = 6; queue.qualityOfService = .userInitiated
        cache.totalCostLimit = 900_000_000
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    private func key(_ p: String, _ t: Tier) -> NSString { "\(t.rawValue)|\(p)" as NSString }
    func cached(_ path: String, _ t: Tier) -> CGImage? { cache.object(forKey: key(path, t)) }
    /// O melhor que já estiver na memória.
    func best(_ path: String, _ t: Tier) -> CGImage? { cached(path, t) ?? (t == .large ? cached(path, .preview) : nil) ?? cached(path, .thumb) }
    func forget(_ path: String) { for t in [Tier.thumb, .preview, .large] { cache.removeObject(forKey: key(path, t)) }; toned.removeAllObjects() }

    // Fotos com ajuste de tom, já prontas, para não piscar ao trocar de lâmina.
    private let toned: NSCache<NSString, CGImage> = { let c = NSCache<NSString, CGImage>(); c.totalCostLimit = 300_000_000; return c }()
    private func key(_ p: String, _ t: Tier, _ n: Tone) -> NSString { "\(t.rawValue)|\(n.brightness)|\(n.contrast)|\(n.bw.rawValue)|\(p)" as NSString }
    func best(_ path: String, _ t: Tier, _ n: Tone?) -> CGImage? {
        guard let n, !n.isNeutral else { return best(path, t) }
        for x in [t, .preview, .thumb] where x.rawValue <= t.rawValue { if let i = toned.object(forKey: key(path, x, n)) { return i } }
        return nil
    }
    func tint(_ i: CGImage, _ path: String, _ t: Tier, _ n: Tone) -> CGImage {
        if let c = toned.object(forKey: key(path, t, n)) { return c }
        let r = Toner.apply(i, n); toned.setObject(r, forKey: key(path, t, n), cost: r.bytesPerRow * r.height); return r
    }
    func warm(_ path: String, _ t: Tier, _ n: Tone?) async {
        guard let i = await load(path, t), let n, !n.isNeutral else { return }
        _ = await Task.detached { self.tint(i, path, t, n) }.value
    }

    func load(_ path: String, _ t: Tier) async -> CGImage? {
        if let c = cached(path, t) { return c }
        let op = Box()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { k in
                let b = BlockOperation()
                b.addExecutionBlock { [weak self, weak b] in
                    guard let self, b?.isCancelled == false else { k.resume(returning: nil); return }
                    let i = self.cached(path, t) ?? self.read(path, t)
                    if let i { self.cache.setObject(i, forKey: self.key(path, t), cost: i.bytesPerRow * i.height) }
                    k.resume(returning: i)
                }
                b.queuePriority = t == .thumb ? .normal : .high
                op.op = b; queue.addOperation(b)
            }
        } onCancel: { }
    }
    private final class Box: @unchecked Sendable { var op: Operation? }

    private func read(_ path: String, _ t: Tier) -> CGImage? {
        let u = URL(fileURLWithPath: path)
        guard t == .thumb, let a = try? FileManager.default.attributesOfItem(atPath: path) else { return Reader.image(u, maxPixels: t.rawValue) }
        let stamp = "\(path)|\((a[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)|\(a[.size] ?? 0)"
        let f = dir.appendingPathComponent(SHA256.hash(data: Data(stamp.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined() + ".jpg")
        if let i = Reader.image(f, maxPixels: t.rawValue) { return i }
        guard let i = Reader.image(u, maxPixels: t.rawValue) else { return nil }
        let j = NSMutableData()
        if let d = CGImageDestinationCreateWithData(j, "public.jpeg" as CFString, 1, nil) {
            CGImageDestinationAddImage(d, i, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
            // Troca de uma vez só, para nunca ficar uma miniatura pela metade.
            if CGImageDestinationFinalize(d) { try? (j as Data).write(to: f, options: .atomic) }
        }
        return i
    }
}

/// Olha cada foto uma vez e guarda o resultado. Fila própria: o Vision trava se ocupar as filas do sistema.
enum LookStore {
    private static let queue: OperationQueue = { let q = OperationQueue(); q.maxConcurrentOperationCount = 3; q.qualityOfService = .utility; return q }()
    static let dir = Files.make(Files.caches.appendingPathComponent("Olhar", isDirectory: true))
    static func look(_ p: Photo) async -> Look? {
        await withCheckedContinuation { k in queue.addOperation { autoreleasepool {
            let a = try? FileManager.default.attributesOfItem(atPath: p.path)
            guard let a else { k.resume(returning: nil); return }
            let id = SHA256.hash(data: Data("\(p.path)|\((a[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)|\(a[.size] ?? 0)".utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
            let f = dir.appendingPathComponent(id + ".olhar")
            if let d = try? Data(contentsOf: f), let l = try? PropertyListDecoder().decode(Look.self, from: d) { k.resume(returning: l); return }
            let l = Looker.look(p.url)
            if let l { let e = PropertyListEncoder(); e.outputFormat = .binary; try? e.encode(l).write(to: f, options: .atomic) }
            k.resume(returning: l)
        } } }
    }
}

enum Files {
    /// No roteiro de teste, tudo fica numa pasta à parte.
    static let test = ProcessInfo.processInfo.environment["COMPOSE_TESTE"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    static let support: URL = make(test?.appendingPathComponent("apoio", isDirectory: true) ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Lamina", isDirectory: true))
    static let caches: URL = make(test?.appendingPathComponent("cache", isDirectory: true) ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("com.lucashenrique.lamina", isDirectory: true))
    static func cacheSize() -> Int64 {
        guard let e = FileManager.default.enumerator(at: caches, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        return e.reduce(Int64(0)) { $0 + Int64((($1 as? URL).flatMap { try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize }) ?? 0) }
    }
    static func clearCaches() {
        for d in ["Miniaturas", "Olhar"] { let u = caches.appendingPathComponent(d, isDirectory: true); for f in (try? FileManager.default.contentsOfDirectory(at: u, includingPropertiesForKeys: nil)) ?? [] { try? FileManager.default.removeItem(at: f) } }
    }
    static func hash(_ s: String) -> String { SHA256.hash(data: Data(s.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined() }
    /// Nome que serve para pasta e arquivo em qualquer disco.
    static func safeName(_ s: String) -> String {
        var n = String(s.map { "/:\\?*\"<>|\n\r\t\0".contains($0) ? "-" : $0 }).trimmingCharacters(in: .whitespaces)
        while n.hasPrefix(".") { n.removeFirst() }
        while n.utf8.count > 180 { n.removeLast() }
        n = n.trimmingCharacters(in: .whitespaces); return n.isEmpty ? "Projeto" : n
    }
    static func make(_ u: URL) -> URL { try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u }
}

/// Mostra a miniatura na hora e troca pela prévia melhor quando ela chega.
struct PhotoImage: View {
    var path: String
    var tier = ImageLoader.Tier.thumb
    var tone: Tone?
    @State private var image: CGImage?
    @State private var failed = false
    @State private var disk = Disk.shared
    private var plain: Bool { tone?.isNeutral ?? true }
    var body: some View {
        let i = image ?? ImageLoader.shared.best(path, tier, tone)
        ZStack {
            Mira.pbg
            if let i { Image(decorative: i, scale: 1).resizable().interpolation(.high) }
            else if failed { Image(systemName: "photo.badge.exclamationmark").font(.system(size: 14)).foregroundStyle(Mira.mute) }
        }.task(id: "\(path)|\(tier.rawValue)|\(tone?.hashValue ?? 0)|\(disk.tick)") {
            failed = false
            if plain { image = ImageLoader.shared.best(path, tier) } else if let c = ImageLoader.shared.best(path, tier, tone) { image = c }
            if tier != .thumb, image == nil { await put(ImageLoader.shared.load(path, .thumb), .thumb) }
            if let n = await ImageLoader.shared.load(path, tier) { await put(n, tier) } else if image == nil { failed = true }
        }
    }
    private func put(_ i: CGImage?, _ k: ImageLoader.Tier) async {
        guard let i, !Task.isCancelled else { return }
        guard let t = tone, !t.isNeutral else { image = i; return }
        let p = path, r = await Task.detached(priority: .userInitiated) { ImageLoader.shared.tint(i, p, k, t) }.value
        if !Task.isCancelled { image = r }
    }
}

/// Uma frase com floreio, no mesmo desenho que vai para o papel.
struct PhraseView: View {
    var phrase: Phrase
    /// Quanto vale um ponto impresso nesta escala.
    var pt: CGFloat
    var body: some View { Canvas { c, s in c.withCGContext { phrase.draw(in: $0, CGRect(origin: .zero, size: s), pt: pt) } }.accessibilityLabel(phrase.text) }
}

/// Miniatura de qualquer item do álbum: foto ou frase.
struct Thumb: View {
    var p: Photo?
    var body: some View {
        if let f = p?.phrase { GeometryReader { g in PhraseView(phrase: f, pt: g.size.height / 470).background(Color(hex: 0xFAF9F6)) } }
        else { PhotoImage(path: p?.path ?? "") }
    }
}

/// Muda quando um disco entra, sai ou uma foto é trocada: as imagens na tela se atualizam sozinhas.
@MainActor @Observable final class Disk { static let shared = Disk(); var tick = 0 }
