import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Leitura das fotos. Nunca grava nada no arquivo original.
public enum Reader {
    static let kinds: [UTType] = [.jpeg, .png, .tiff, .heic, .heif, UTType("com.adobe.photoshop-image") ?? .image]

    public static func collect(_ urls: [URL]) -> [URL] {
        var out: [URL] = []
        for u in urls {
            var dir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: u.path, isDirectory: &dir) else { continue }
            if dir.boolValue {
                let e = FileManager.default.enumerator(at: u, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles, .skipsPackageDescendants])
                while let f = e?.nextObject() as? URL { if accepts(f) { out.append(f) } }
            } else if accepts(u) { out.append(u) }
        }
        return out.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    static func accepts(_ u: URL) -> Bool {
        guard let t = UTType(filenameExtension: u.pathExtension.lowercased()) else { return false }
        return kinds.contains { t.conforms(to: $0) && $0 != .image }
    }

    public static func photo(_ url: URL) -> Photo? {
        guard let s = CGImageSourceCreateWithURL(url as CFURL, nil),
              let p = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any],
              let w = p[kCGImagePropertyPixelWidth] as? Int, let h = p[kCGImagePropertyPixelHeight] as? Int, w > 0, h > 0 else { return nil }
        let turned = (p[kCGImagePropertyOrientation] as? Int ?? 1) >= 5
        var ph = Photo(path: url.path, width: turned ? h : w, height: turned ? w : h)
        ph.hasProfile = p[kCGImagePropertyProfileName] != nil
        if let e = p[kCGImagePropertyExifDictionary] as? [CFString: Any] {
            if let d = e[kCGImagePropertyExifDateTimeOriginal] as? String {
                ph.date = date(d, sub: e[kCGImagePropertyExifSubsecTimeOriginal] as? String)
            }
            var x: [String] = []
            if let t = e[kCGImagePropertyExifExposureTime] as? Double, t > 0 { x.append(t < 0.4 ? "1/\(Int((1 / t).rounded()))" : "\(t) s") }
            if let f = e[kCGImagePropertyExifFNumber] as? Double { x.append("f/" + String(format: "%g", f).replacingOccurrences(of: ".", with: ",")) }
            if let i = (e[kCGImagePropertyExifISOSpeedRatings] as? [Int])?.first { x.append("ISO \(i)") }
            if !x.isEmpty { ph.exposure = x.joined(separator: " ") }
        }
        ph.camera = (p[kCGImagePropertyTIFFDictionary] as? [CFString: Any])?[kCGImagePropertyTIFFModel] as? String
        if let m = CGImageSourceCopyMetadataAtIndex(s, 0, nil) {
            if let r = CGImageMetadataCopyStringValueWithPath(m, nil, "xmp:Rating" as CFString) as String?, let n = Double(r) { ph.stars = min(5, max(0, Int(n))) }
            if let l = CGImageMetadataCopyStringValueWithPath(m, nil, "xmp:Label" as CFString) as String? { ph.label = label(l) }
        }
        return ph
    }

    /// O Lightroom grava o nome da cor no idioma da pessoa. Aqui valem português, inglês e espanhol.
    static func label(_ s: String) -> String? {
        switch s.lowercased().folding(options: .diacriticInsensitive, locale: nil) {
        case "red", "vermelho", "vermelha", "rojo": "vermelho"
        case "yellow", "amarelo", "amarela", "amarillo": "amarelo"
        case "green", "verde": "verde"
        case "blue", "azul": "azul"
        case "purple", "roxo", "roxa", "purpura", "morado": "roxo"
        default: nil
        }
    }

    static func date(_ s: String, sub: String?) -> Date? {
        let n = s.split(whereSeparator: { ":/- T".contains($0) }).compactMap { Int($0.prefix(4)) }
        guard n.count >= 6, n[0] > 1900 else { return nil }
        var c = DateComponents(); (c.year, c.month, c.day, c.hour, c.minute, c.second) = (n[0], n[1], n[2], n[3], n[4], n[5])
        c.timeZone = .current
        let f = Double("0." + (sub ?? "0").trimmingCharacters(in: .whitespaces)) ?? 0
        return Calendar(identifier: .gregorian).date(from: c)?.addingTimeInterval(f)
    }

    public static var exifFields: [(String, String)] { [("perfil", tr("Perfil de cor")), ("dim", tr("Dimensões")), ("vel", tr("Velocidade")), ("abe", tr("Abertura##camera")), ("iso", "ISO"), ("comp", tr("Compensação")), ("focal", tr("Distância focal")), ("hora", tr("Data e hora")), ("cam", tr("Câmera")), ("lente", tr("Lente")), ("flash", "Flash")] }

    /// Dados da câmera para o painel, lidos na hora.
    public static func exif(_ url: URL) -> [String: String] {
        guard let s = CGImageSourceCreateWithURL(url as CFURL, nil), let p = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any] else { return [:] }
        let e = p[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        func dec(_ v: Double) -> String { String(format: "%g", (v * 10).rounded() / 10).replacingOccurrences(of: ".", with: Language.english ? "." : ",") }
        var o: [String: String] = ["perfil": p[kCGImagePropertyProfileName] as? String ?? tr("Sem perfil")]
        if let t = e[kCGImagePropertyExifExposureTime] as? Double, t > 0 { o["vel"] = t < 0.4 ? "1/\(Int((1 / t).rounded()))" : dec(t) + " s" }
        if let f = e[kCGImagePropertyExifFNumber] as? Double { o["abe"] = "f/" + dec(f) }
        if let i = (e[kCGImagePropertyExifISOSpeedRatings] as? [Int])?.first { o["iso"] = "\(i)" }
        if let c = e[kCGImagePropertyExifExposureBiasValue] as? Double { o["comp"] = dec(c) + " EV" }
        if let f = e[kCGImagePropertyExifFocalLength] as? Double { o["focal"] = dec(f) + " mm" }
        if let l = e[kCGImagePropertyExifLensModel] as? String { o["lente"] = l }
        if let f = e[kCGImagePropertyExifFlash] as? Int { o["flash"] = f & 1 == 1 ? tr("Disparou") : tr("Não") }
        return o
    }

    /// Tamanho da foto como ela aparece, sem abrir a imagem.
    public static func size(_ u: URL) -> (Int, Int)? {
        guard let s = CGImageSourceCreateWithURL(u as CFURL, nil), let p = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any], let w = p[kCGImagePropertyPixelWidth] as? Int, let h = p[kCGImagePropertyPixelHeight] as? Int, w > 0, h > 0 else { return nil }
        return (p[kCGImagePropertyOrientation] as? Int ?? 1) >= 5 ? (h, w) : (w, h)
    }

    /// Um JPG cortado no meio (cópia interrompida, HD que caiu) ainda abre, com um pedaço cinza. Aqui ele é percebido.
    public static func complete(_ u: URL) -> Bool {
        guard let h = try? FileHandle(forReadingFrom: u) else { return false }
        defer { try? h.close() }
        guard let a = try? h.read(upToCount: 3), a.count == 3 else { return false }
        guard a[0] == 0xFF, a[1] == 0xD8, a[2] == 0xFF else { return true }
        // Fim da imagem: FF D9. Alguns programas põem dados depois dele, então procura no último trecho.
        guard let end = try? h.seekToEnd() else { return false }
        let n = min(end, 1 << 20); try? h.seek(toOffset: end - n)
        guard let t = try? h.readToEnd() else { return false }
        return t.range(of: Data([0xFF, 0xD9]), options: .backwards) != nil
    }

    /// Imagem reduzida, já girada para o lado certo.
    public static func image(_ url: URL, maxPixels: Int) -> CGImage? {
        guard let s = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(s, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ] as CFDictionary)
    }
}
