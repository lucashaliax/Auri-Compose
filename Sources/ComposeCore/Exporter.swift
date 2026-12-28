import Foundation
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

public struct ExportOptions: Sendable {
    public enum Format: String, CaseIterable, Sendable { case jpg, pdf, pdfx, psd
        public var title: String { switch self { case .jpg: "JPG"; case .pdf: "PDF"; case .pdfx: "PDF/X-3"; case .psd: tr("PSD (uma camada)") } }
        var isPDF: Bool { self == .pdf || self == .pdfx }
    }
    public enum Profile: String, CaseIterable, Sendable { case sRGB, adobeRGB }
    public var format = Format.jpg
    public var profile = Profile.sRGB
    public var quality: CGFloat = 1
    public var singlePages = false
    /// Nitidez de saída, de 0 a 3.
    public var sharpness = 2
    /// Números das lâminas, começando em zero. `nil` exporta todas.
    public var only: [Int]?
    /// Prova: imagem leve, com número em cada foto.
    public var proof = false
    public var watermark = ""
    public init() {}

    var space: CGColorSpace { CGColorSpace(name: profile == .sRGB || proof ? CGColorSpace.sRGB : CGColorSpace.adobeRGB1998)! }
}

public struct ExportError: LocalizedError {
    public var errorDescription: String?
    init(_ s: String) { errorDescription = s }
}

public enum Exporter {
    /// Entende "1, 3, 5-8".
    public static func range(_ s: String, count: Int) -> [Int]? {
        var out = Set<Int>()
        for p in s.split(whereSeparator: { ",; ".contains($0) }) {
            let n = p.split(separator: "-").map { Int($0) }
            guard let a = n.first ?? nil, let b = n.last ?? nil, n.count <= 2, a >= 1, b >= a, b <= count else { return nil }
            out.formUnion((a - 1)...(b - 1))
        }
        return out.isEmpty ? nil : out.sorted()
    }

    public static func missing(_ p: Project) -> [Photo] {
        let used = Set(p.spreads.flatMap { $0.items.map(\.photoID) + [$0.backgroundPhoto].compactMap { $0 } })
        return p.photos.filter { $0.phrase == nil && used.contains($0.id) && !FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Exporta para a pasta e devolve os arquivos criados, já conferidos.
    public static func run(_ p: Project, to dir: URL, options o: ExportOptions, progress: @Sendable (Int, Int) -> Bool) throws -> [URL] {
        let lost = missing(p)
        guard lost.isEmpty else { throw ExportError(tr("\(lost.count) fotos não foram encontradas, como \(lost[0].name). Confira se o HD está conectado.")) }
        let list = (o.only ?? Array(p.spreads.indices)).filter { p.spreads.indices.contains($0) }
        guard !list.isEmpty else { throw ExportError(tr("Não há lâminas para exportar.")) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let width = o.proof ? 2400 : p.spec.pixelWidth
        let height = o.proof ? Int((2400 / p.spec.W).rounded()) : p.spec.pixelHeight
        let dpi = o.proof ? 144 : p.spec.dpi
        var out: [URL] = []
        var pdf: CGContext?
        let base = p.name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        let pdfURL = free(dir.appendingPathComponent(base + (o.proof ? tr(" prova") : "") + ".pdf"))
        let pt = CGSize(width: p.spec.widthCM / 2.54 * 72, height: p.spec.heightCM / 2.54 * 72)
        if o.format.isPDF {
            var box = CGRect(origin: .zero, size: CGSize(width: o.singlePages ? pt.width / 2 : pt.width, height: pt.height))
            pdf = CGContext(pdfURL as CFURL, mediaBox: &box, pdfInfo(p.name, x: o.format == .pdfx))
            guard pdf != nil else { throw ExportError(tr("Não foi possível criar o PDF nesta pasta.")) }
        }
        for (k, i) in list.enumerated() {
            guard progress(k, list.count) else {
                pdf?.closePDF(); out.forEach { try? FileManager.default.removeItem(at: $0) }
                if pdf != nil { try? FileManager.default.removeItem(at: pdfURL) }
                throw CancellationError()
            }
            try autoreleasepool {
                let img = Toner.sharpen(try render(p, i, width: width, height: height, options: o), o.proof ? 1 : o.sharpness, space: o.space)
                let half = width / 2
                let pieces = o.singlePages ? [CGRect(x: 0, y: 0, width: half, height: height), CGRect(x: width - half, y: 0, width: half, height: height)] : [CGRect(x: 0, y: 0, width: width, height: height)]
                for (j, r) in pieces.enumerated() {
                    let im = o.singlePages ? img.cropping(to: r)! : img
                    let data = try jpeg(im, quality: o.proof ? 0.82 : o.quality, dpi: dpi)
                    if let pdf {
                        // O JPG entra inteiro no PDF, sem compactar de novo.
                        guard let src = CGDataProvider(data: data as CFData), let ready = CGImage(jpegDataProviderSource: src, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { throw ExportError(tr("Falha ao montar o PDF.")) }
                        let b = CGRect(x: 0, y: 0, width: o.singlePages ? pt.width / 2 : pt.width, height: pt.height)
                        pdf.beginPDFPage(o.format == .pdfx ? pageBoxes(b, trim: p.spec.trimCM / 2.54 * 72) : nil); pdf.draw(ready, in: b); pdf.endPDFPage()
                    } else {
                        let n = o.singlePages ? i * 2 + j + 1 : i + 1
                        let u = dir.appendingPathComponent(String(format: "%03d.", n) + (o.format == .psd && !o.proof ? "psd" : "jpg"))
                        try (o.format == .psd && !o.proof ? psd(im, dpi: dpi) : data).write(to: u, options: .atomic)
                        guard let s = CGImageSourceCreateWithURL(u as CFURL, nil), let q = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any],
                              q[kCGImagePropertyPixelWidth] as? Int == im.width, q[kCGImagePropertyPixelHeight] as? Int == im.height
                        else { throw ExportError(tr("O arquivo \(u.lastPathComponent) não passou na conferência.")) }
                        out.append(u)
                    }
                }
            }
        }
        if let pdf {
            pdf.closePDF()
            if o.format == .pdfx { try PDFX.mark(pdfURL) }
            guard let d = CGPDFDocument(pdfURL as CFURL), d.numberOfPages == list.count * (o.singlePages ? 2 : 1) else { throw ExportError(tr("O PDF não passou na conferência.")) }
            out = [pdfURL]
        }
        _ = progress(list.count, list.count)
        return out
    }

    /// Pasta nova a cada exportação, para nunca passar por cima de arquivos que já existem.
    public static func freshFolder(in parent: URL, name: String) -> URL {
        free(parent.appendingPathComponent(name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-"), isDirectory: true))
    }

    static func free(_ u: URL) -> URL {
        var v = u, n = 2
        while FileManager.default.fileExists(atPath: v.path) {
            v = u.deletingLastPathComponent().appendingPathComponent(u.pathExtension == "pdf" ? "\(u.deletingPathExtension().lastPathComponent) \(n).pdf" : "\(u.lastPathComponent) \(n)"); n += 1
        }
        return v
    }

    static func psd(_ i: CGImage, dpi: CGFloat) throws -> Data {
        let d = NSMutableData()
        guard let w = CGImageDestinationCreateWithData(d, "com.adobe.photoshop-image" as CFString, 1, nil) else { throw ExportError(tr("Este Mac não grava PSD.")) }
        CGImageDestinationAddImage(w, i, [kCGImagePropertyDPIWidth: dpi, kCGImagePropertyDPIHeight: dpi] as CFDictionary)
        guard CGImageDestinationFinalize(w) else { throw ExportError(tr("Falha ao gravar o PSD.")) }
        return d as Data
    }

    /// O PDF/X-3 leva junto o perfil da impressão a que se destina.
    static func pdfInfo(_ title: String, x: Bool) -> CFDictionary {
        guard x, let icc = try? Data(contentsOf: URL(fileURLWithPath: "/System/Library/ColorSync/Profiles/Generic CMYK Profile.icc")), let cs = CGColorSpace(iccData: icc as CFData) else { return [kCGPDFContextTitle: title] as CFDictionary }
        let intent: [CFString: Any] = [kCGPDFXOutputIntentSubtype: "GTS_PDFX", kCGPDFXOutputConditionIdentifier: "Custom", kCGPDFXOutputCondition: "CMYK", kCGPDFXInfo: "Generic CMYK", kCGPDFXDestinationOutputProfile: cs]
        return [kCGPDFContextTitle: title, kCGPDFContextCreator: "Auri Compose", kCGPDFContextOutputIntent: intent] as CFDictionary
    }
    static func pageBoxes(_ b: CGRect, trim: CGFloat) -> CFDictionary {
        func box(_ r: CGRect) -> CFData { var q = r; return Data(bytes: &q, count: MemoryLayout<CGRect>.size) as CFData }
        return [kCGPDFContextMediaBox: box(b), kCGPDFContextBleedBox: box(b), kCGPDFContextTrimBox: box(b.insetBy(dx: trim, dy: trim))] as CFDictionary
    }

    static func jpeg(_ i: CGImage, quality: CGFloat, dpi: CGFloat) throws -> Data {
        let d = NSMutableData()
        guard let w = CGImageDestinationCreateWithData(d, UTType.jpeg.identifier as CFString, 1, nil) else { throw ExportError(tr("Falha ao criar o JPG.")) }
        CGImageDestinationAddImage(w, i, [kCGImageDestinationLossyCompressionQuality: quality, kCGImagePropertyDPIWidth: dpi, kCGImagePropertyDPIHeight: dpi] as CFDictionary)
        guard CGImageDestinationFinalize(w) else { throw ExportError(tr("Falha ao gravar o JPG.")) }
        return d as Data
    }

    public static func color(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
        CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, components: [CGFloat(hex >> 16 & 255) / 255, CGFloat(hex >> 8 & 255) / 255, CGFloat(hex & 255) / 255, a])!
    }

    /// Desenha uma lâmina inteira.
    public static func render(_ p: Project, _ index: Int, width: Int, height: Int, options o: ExportOptions) throws -> CGImage {
        guard let c = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: o.space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { throw ExportError(tr("Memória insuficiente para a lâmina \(index + 1).")) }
        c.interpolationQuality = .high
        // Só muda a cor que o perfil de saída não alcança; todas as outras ficam exatas.
        c.setRenderingIntent(.relativeColorimetric)
        let s = p.spreads[index], u = CGFloat(height), ux = CGFloat(width) / p.spec.W
        let photos = Dictionary(p.photos.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        c.setFillColor(color(s.backgroundHex ?? p.spec.backgroundHex)); c.fill(CGRect(x: 0, y: 0, width: width, height: height))
        // Daqui em diante o zero fica no alto, como na tela.
        c.translateBy(x: 0, y: u); c.scaleBy(x: 1, y: -1)

        func draw(_ ph: Photo, _ f: CGRect, _ crop: Crop, _ alpha: CGFloat, _ tone: Tone? = nil, _ radius: CGFloat = 0) throws {
            var fit = PhotoFit(frame: f.size, aspect: ph.aspect, crop: crop, subject: ph.subject)
            let need = Int(max(fit.size.width, fit.size.height).rounded(.up))
            guard var im = Reader.image(ph.url, maxPixels: max(16, min(need, max(ph.width, ph.height)))) else { throw ExportError(tr("Não foi possível abrir a foto \(ph.name).")) }
            guard Reader.complete(ph.url) else { throw ExportError(tr("A foto \(ph.name) está danificada: o arquivo está incompleto. Exporte essa foto de novo no Lightroom.")) }
            // Se a foto foi trocada por outra com corte diferente, vale a proporção de agora.
            let real = CGFloat(im.width) / CGFloat(max(im.height, 1))
            if abs(real / ph.aspect - 1) > 0.01 { fit = PhotoFit(frame: f.size, aspect: real, crop: crop, subject: ph.subject) }
            if let tone { im = Toner.apply(im, tone) }
            c.saveGState()
            if radius > 0 { c.addPath(CGPath(roundedRect: f, cornerWidth: min(radius, f.width / 2, f.height / 2), cornerHeight: min(radius, f.width / 2, f.height / 2), transform: nil)); c.clip() } else { c.clip(to: f) }
            c.setAlpha(alpha)
            c.translateBy(x: f.midX + fit.offset.width, y: f.midY + fit.offset.height)
            c.rotate(by: crop.angle * .pi / 180); c.scaleBy(x: 1, y: -1)
            c.draw(im, in: CGRect(x: -fit.size.width / 2, y: -fit.size.height / 2, width: fit.size.width, height: fit.size.height))
            c.restoreGState()
        }
        func px(_ r: CGRect) -> CGRect {
            // Arredonda para pixels inteiros, para não sobrar fio claro nas bordas.
            let x0 = (r.minX * ux).rounded(), y0 = (r.minY * u).rounded()
            return CGRect(x: x0, y: y0, width: (r.maxX * ux).rounded() - x0, height: (r.maxY * u).rounded() - y0)
        }
        if let b = s.backgroundPhoto, let ph = photos[b], ph.phrase == nil { try draw(ph, CGRect(x: 0, y: 0, width: width, height: height), Crop(), s.backgroundOpacity) }
        for (n, it) in s.items.enumerated() {
            guard let ph = photos[it.photoID] else { continue }
            let f = px(it.rect)
            let rad = p.spec.units(pt: it.radiusPt ?? 0) * u
            if let q = ph.phrase {
                c.saveGState(); c.setAlpha(it.opacity); c.beginTransparencyLayer(auxiliaryInfo: nil); q.draw(in: c, f, pt: p.spec.units(pt: 1) * u); c.endTransparencyLayer(); c.restoreGState()
            } else { try draw(ph, f, it.crop, it.opacity, it.tone, rad) }
            if it.borderPt > 0 {
                let w = p.spec.units(pt: it.borderPt) * u
                c.setStrokeColor(color(it.borderHex)); c.setLineWidth(w)
                let q = f.insetBy(dx: w / 2, dy: w / 2), k = min(max(0, rad - w / 2), q.width / 2, q.height / 2)
                c.addPath(k > 0 ? CGPath(roundedRect: q, cornerWidth: k, cornerHeight: k, transform: nil) : CGPath(rect: q, transform: nil)); c.strokePath()
            }
            if o.proof { tag("\(n + 1)", at: CGPoint(x: f.minX + 10, y: f.minY + 10), c) }
        }
        for t in s.texts { text(t, spec: p.spec, scale: u, c) }
        if o.proof {
            tag(tr("Lâmina \(index + 1)"), at: CGPoint(x: CGFloat(width) / 2 - 60, y: u - 44), c)
            if !o.watermark.isEmpty {
                let a = NSAttributedString(string: o.watermark, attributes: [.font: NSFont.systemFont(ofSize: u * 0.07, weight: .semibold), .foregroundColor: NSColor(white: 1, alpha: 0.32), .strokeColor: NSColor(white: 0, alpha: 0.18), .strokeWidth: -1])
                let z = a.size(); put(a, CGRect(x: (CGFloat(width) - z.width) / 2, y: (u - z.height) / 2, width: z.width + 4, height: z.height + 4), c)
            }
        }
        guard let r = c.makeImage() else { throw ExportError(tr("Falha ao desenhar a lâmina \(index + 1).")) }
        return r
    }

    private static func put(_ a: NSAttributedString, _ r: CGRect, _ c: CGContext) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
        a.draw(with: r, options: [.usesLineFragmentOrigin, .usesFontLeading])
        NSGraphicsContext.restoreGraphicsState()
    }

    private static func tag(_ s: String, at o: CGPoint, _ c: CGContext) {
        let a = NSAttributedString(string: s, attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 22, weight: .medium), .foregroundColor: NSColor.white])
        let z = a.size(), r = CGRect(x: o.x, y: o.y, width: z.width + 16, height: z.height + 6)
        c.setFillColor(CGColor(gray: 0, alpha: 0.62)); c.addPath(CGPath(roundedRect: r, cornerWidth: 4, cornerHeight: 4, transform: nil)); c.fillPath()
        put(a, CGRect(x: r.minX + 8, y: r.minY + 3, width: z.width + 2, height: z.height), c)
    }

    public static func attributed(_ t: TextItem, size: CGFloat) -> NSAttributedString {
        let ps = NSMutableParagraphStyle(); ps.alignment = t.align == .left ? .left : t.align == .right ? .right : .center
        return NSAttributedString(string: t.text, attributes: [.font: NSFont(name: t.font, size: size) ?? NSFont.systemFont(ofSize: size), .foregroundColor: NSColor(cgColor: color(t.hex)) ?? .black, .paragraphStyle: ps])
    }

    private static func text(_ t: TextItem, spec: AlbumSpec, scale u: CGFloat, _ c: CGContext) {
        put(attributed(t, size: spec.units(pt: t.sizePt) * u), CGRect(x: t.rect.minX * u, y: t.rect.minY * u, width: t.rect.width * u, height: t.rect.height * u), c)
    }
}

/// Marca o PDF como PDF/X-3:2002, acrescentando a informação no fim do arquivo, como o formato permite.
/// Lê só o índice, e não o arquivo inteiro: um álbum em PDF passa fácil de 500 MB.
enum PDFX {
    static func mark(_ u: URL) throws {
        let h = try FileHandle(forUpdating: u); defer { try? h.close() }
        let end = try h.seekToEnd()
        func text(_ at: UInt64, _ n: Int) throws -> String { try h.seek(toOffset: at); return String(data: try h.read(upToCount: n) ?? Data(), encoding: .isoLatin1) ?? "" }
        func last(_ p: String, _ t: String) -> [String]? {
            guard let r = try? NSRegularExpression(pattern: p, options: [.dotMatchesLineSeparators]), let m = r.matches(in: t, range: NSRange(t.startIndex..., in: t)).last else { return nil }
            return (0..<m.numberOfRanges).compactMap { Range(m.range(at: $0), in: t).map { String(t[$0]) } }
        }
        let tail = try text(end > 65536 ? end - 65536 : 0, 65536)
        guard let size = last("/Size\\s+(\\d+)", tail)?[1], let root = last("/Root\\s+(\\d+ \\d+ R)", tail)?[1], let info = last("/Info\\s+(\\d+) \\d+ R", tail)?[1], let n = UInt64(info),
              let at = last("startxref\\s+(\\d+)", tail)?[1], let x0 = UInt64(at) else { throw ExportError(tr("Falha ao marcar o PDF como X-3.")) }
        // O índice tem uma linha de 20 letras por objeto, começando no zero.
        let head = try text(x0, 64)
        guard let m = last("^xref\\s+0 \\d+\\s*?\\n", head)?[0], let pos = UInt64(try text(x0 + UInt64(m.utf8.count) + n * 20, 10)),
              let old = last("^\\s*\(info) 0 obj\\s*<<(.*?)>>\\s*endobj", try text(pos, 16384))?[1] else { throw ExportError(tr("Falha ao marcar o PDF como X-3.")) }
        let id = last("/ID\\s*(\\[.*?\\])", tail)?[1] ?? ""
        var d = Data("\n".utf8); let p = end + 1
        d.append(Data("\(info) 0 obj\n<<".utf8)); d.append(old.data(using: .isoLatin1)!); d.append(Data(" /GTS_PDFXVersion (PDF/X-3:2002) /Trapped /False >>\nendobj\n".utf8))
        let x = end + UInt64(d.count)
        d.append(Data("xref\n0 1\n0000000000 65535 f \n\(info) 1\n\(String(format: "%010llu", p)) 00000 n \ntrailer\n<< /Size \(size) /Root \(root) /Info \(info) 0 R \(id.isEmpty ? "" : "/ID " + id) /Prev \(at) >>\nstartxref\n\(x)\n%%EOF\n".utf8))
        try h.seekToEnd(); try h.write(contentsOf: d); try h.synchronize()
    }
}
