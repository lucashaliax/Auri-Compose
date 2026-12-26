import Foundation

/// Gravação que aguenta queda de energia e HD desconectado no meio.
public enum Safe {
    /// Grava ao lado, espera o disco confirmar, confere e só então troca pelo arquivo antigo.
    public static func write(_ d: Data, to url: URL) throws {
        let u = url.resolvingSymlinksInPath()
        let t = u.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString.prefix(8)).parcial")
        do {
            try d.write(to: t)
            let h = try FileHandle(forWritingTo: t)
            if fcntl(h.fileDescriptor, F_FULLFSYNC) != 0 { try? h.synchronize() }
            try h.close()
            guard try Data(contentsOf: t) == d else { throw CocoaError(.fileWriteUnknown) }
            guard rename(t.path, u.path) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        } catch { try? FileManager.default.removeItem(at: t); throw error }
    }

    /// Listas do app (projetos recentes, layouts, tamanhos): se a atual estiver danificada, vale a anterior.
    public static func load<T: Decodable>(_ t: T.Type, _ u: URL) -> T? {
        for f in [u, u.appendingPathExtension("anterior")] { if let d = try? Data(contentsOf: f), let v = try? JSONDecoder().decode(T.self, from: d) { return v } }
        return nil
    }
    public static func store<T: Codable>(_ v: T, _ u: URL) {
        guard let d = try? JSONEncoder().encode(v) else { return }
        if let old = try? Data(contentsOf: u), old != d {
            let b = u.appendingPathExtension("anterior")
            if (try? JSONDecoder().decode(T.self, from: old)) != nil { try? old.write(to: b, options: .atomic) }
            else { try? old.write(to: u.appendingPathExtension("danificado"), options: .atomic) }
        }
        try? d.write(to: u, options: .atomic)
    }
}

public enum ProjectError: Error { case newer }

extension Project {
    public func data() throws -> Data {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys]
        return try e.encode(self)
    }

    /// Conserta valores impossíveis, para um arquivo estranho nunca derrubar o app nem a exportação. Devolve se mudou algo.
    @discardableResult public mutating func heal() -> Bool {
        var n = 0
        func lim(_ v: inout CGFloat, _ r: ClosedRange<CGFloat>, _ d: CGFloat) { let k = v.isFinite ? min(max(v, r.lowerBound), r.upperBound) : d; if k != v { v = k; n += 1 } }
        func opt(_ v: inout CGFloat?, _ r: ClosedRange<CGFloat>) { guard var x = v else { return }; if !x.isFinite { v = nil; n += 1 } else { lim(&x, r, r.lowerBound); v = x } }
        func fix(_ v: inout Int, _ r: ClosedRange<Int>) { let k = min(max(v, r.lowerBound), r.upperBound); if k != v { v = k; n += 1 } }

        if !(spec.widthCM.isFinite && spec.heightCM.isFinite && (2...400).contains(spec.widthCM) && (2...400).contains(spec.heightCM) && (0.5...8).contains(spec.W)) {
            spec.widthCM = AlbumSpec.standard.widthCM; spec.heightCM = AlbumSpec.standard.heightCM; n += 1
        }
        lim(&spec.dpi, 36...1200, 300); lim(&spec.trimCM, 0...5, 0); lim(&spec.safeCM, 0...10, 0.5); lim(&spec.gapPt, 0...200, 4); opt(&spec.imageBorderPt, 0...200)
        // Uma lâmina gigante com muitos pontos não cabe na memória.
        if spec.pixelWidth > 40000 || spec.pixelHeight > 40000 { spec.dpi = 300; if spec.pixelWidth > 40000 { spec.dpi = 72 }; n += 1 }

        var seen = Set<UUID>()
        let c0 = photos.count
        photos.removeAll { !seen.insert($0.id).inserted || ($0.phrase == nil && $0.path.isEmpty) }
        n += c0 - photos.count
        for i in photos.indices {
            fix(&photos[i].width, 1...200_000); fix(&photos[i].height, 1...200_000); fix(&photos[i].stars, 0...5)
            if let s = photos[i].subject, !(s.minX.isFinite && s.minY.isFinite && s.width.isFinite && s.height.isFinite && s.width >= 0 && s.height >= 0 && s.minX >= -0.01 && s.minY >= -0.01 && s.maxX <= 1.01 && s.maxY <= 1.01) { photos[i].subject = nil; n += 1 }
            if var f = photos[i].phrase { lim(&f.sizePt, 1...400, 20); lim(&f.flourishScale, 0.05...8, 1); photos[i].phrase = f }
        }
        let kind = Dictionary(photos.map { ($0.id, $0.phrase == nil) }, uniquingKeysWith: { a, _ in a })

        var sids = Set<UUID>(), iids = Set<UUID>()
        for i in spreads.indices {
            if !sids.insert(spreads[i].id).inserted { spreads[i].id = UUID(); sids.insert(spreads[i].id); n += 1 }
            let k0 = spreads[i].items.count
            spreads[i].items.removeAll { kind[$0.photoID] == nil }
            if spreads[i].items.count != k0 { spreads[i].layoutID = nil; n += 1 }
            if let b = spreads[i].backgroundPhoto, kind[b] != true { spreads[i].backgroundPhoto = nil; n += 1 }
            lim(&spreads[i].backgroundOpacity, 0...1, 1); opt(&spreads[i].gapPt, 0...200)
            func box(_ r: inout CGRect) -> Bool {
                let ok = [r.origin.x, r.origin.y, r.size.width, r.size.height].allSatisfy { $0.isFinite && abs($0) < 40 } && r.size.width > 0.0005 && r.size.height > 0.0005
                if !ok { r = CGRect(x: 0.2, y: 0.2, width: 0.6, height: 0.6); n += 1 }
                return ok
            }
            for k in spreads[i].items.indices {
                if !iids.insert(spreads[i].items[k].id).inserted { spreads[i].items[k].id = UUID(); iids.insert(spreads[i].items[k].id); n += 1 }
                if !box(&spreads[i].items[k].rect) { spreads[i].layoutID = nil }
                lim(&spreads[i].items[k].crop.scale, 1...20, 1); opt(&spreads[i].items[k].crop.cx, 0...1); opt(&spreads[i].items[k].crop.cy, 0...1); lim(&spreads[i].items[k].crop.angle, -180...180, 0)
                lim(&spreads[i].items[k].opacity, 0...1, 1); lim(&spreads[i].items[k].borderPt, 0...200, 0); opt(&spreads[i].items[k].radiusPt, 0...2000)
                if let t = spreads[i].items[k].tone, !(abs(t.brightness) <= 1 && abs(t.contrast) <= 1) { spreads[i].items[k].tone = nil; n += 1 }
            }
            for k in spreads[i].texts.indices {
                if !iids.insert(spreads[i].texts[k].id).inserted { spreads[i].texts[k].id = UUID(); iids.insert(spreads[i].texts[k].id); n += 1 }
                _ = box(&spreads[i].texts[k].rect); lim(&spreads[i].texts[k].sizePt, 1...1000, 24)
            }
        }
        return n > 0
    }
}
