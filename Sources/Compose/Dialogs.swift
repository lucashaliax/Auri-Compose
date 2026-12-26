import SwiftUI
import ComposeCore

// MARK: Novo projeto

/// Desenho de um álbum fechado, de frente.
struct AlbumIcon: View {
    var ratio: CGFloat, on: Bool
    var body: some View {
        let h: CGFloat = 58, w = h * ratio, c = on ? Mira.t1 : Mira.mute
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 3).strokeBorder(c, lineWidth: 1.4)
            Rectangle().fill(c).frame(width: 1.2).padding(.leading, 7)
            Rectangle().strokeBorder(c, lineWidth: 1.2).frame(width: 19, height: 13).frame(maxWidth: .infinity).padding(.leading, 8)
        }.frame(width: w, height: h)
    }
}

/// Lâmina de exemplo, para mostrar o que cada filtro deixa passar.
struct SampleLayout: View {
    var rects: [CGRect], ok: Bool
    var body: some View {
        Canvas { c, s in
            c.fill(Path(CGRect(origin: .zero, size: s)), with: .color(Color(hex: 0xF3F1EC)))
            for r in rects { c.fill(Path(CGRect(x: r.minX * s.height, y: r.minY * s.height, width: r.width * s.height, height: r.height * s.height).insetBy(dx: 0.5, dy: 0.5)), with: .color(Color(hex: 0x8D8980))) }
        }.frame(width: 72, height: 36).opacity(ok ? 1 : 0.2)
    }
    static let all: [[CGRect]] = {
        func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(x: x, y: y, width: w, height: h) }
        return [[r(0.1, 0.2, 0.4, 0.6), r(0.52, 0.2, 0.96, 0.6), r(1.5, 0.2, 0.4, 0.6)], [r(0.2, 0.25, 0.5, 0.5), r(0.74, 0.25, 0.5, 0.5), r(1.28, 0.25, 0.5, 0.5)],
                [r(0.56, 0.07, 0.42, 0.42), r(1.02, 0.07, 0.42, 0.42), r(0.56, 0.51, 0.42, 0.42), r(1.02, 0.51, 0.42, 0.42)], [r(0.12, 0.24, 0.78, 0.52), r(1.2, 0.07, 0.573, 0.86)],
                [r(0.05, 0.1, 1.2, 0.8), r(1.28, 0.1, 0.25, 0.25), r(1.28, 0.375, 0.25, 0.25), r(1.28, 0.65, 0.25, 0.25)], [r(0, 0.17, 1, 0.667), r(1, 0.17, 1, 0.667)],
                [r(0.56, 0.07, 0.42, 0.28), r(0.56, 0.36, 0.42, 0.28), r(0.56, 0.65, 0.42, 0.28), r(1, 0.07, 0.573, 0.86)], [r(0, 0, 1, 1), r(1.2, 0.3, 0.6, 0.4)],
                [r(0.07, 0.29, 0.42, 0.42), r(0.51, 0.29, 0.42, 0.42), r(1.07, 0.07, 0.86, 0.86)], [r(0.25, 0, 1.5, 1)]]
    }()
}

struct NewDialog: View {
    private enum Tab: Hashable { case tamanho, personalizado }
    @State private var step = 1
    @State private var tab = Tab.tamanho
    @State private var name = ""
    @State private var wide = false
    @State private var square = UserDefaults.standard.string(forKey: "ultimoQuadrado") ?? "30 × 30"
    @State private var broad = UserDefaults.standard.string(forKey: "ultimoHorizontal") ?? "30 × 20"
    @State private var saved = ""
    @State private var presetName = ""
    @State private var c = AlbumSpec.standard
    @State private var filter = LayoutFilter.todos
    @State private var bg = 0xFFFFFF
    @State private var border = 0.0
    @State private var borderHex = 0
    @State private var gap = 4.0
    @State private var presets = Presets.shared
    private var clean: String { name.trimmingCharacters(in: .whitespaces) }
    private var list: [AlbumSpec] { wide ? AlbumSpec.wides : AlbumSpec.squares }
    private var spec: AlbumSpec { tab == .personalizado ? c : list.first { $0.name == (wide ? broad : square) } ?? list[0] }
    private var okSize: Bool { spec.widthCM > 5 && spec.heightCM > 5 && spec.W <= 5 && spec.W >= 0.8 }

    var body: some View {
        DialogShell(title: "Novo projeto", size: Size.slim, close: AppModel.shared.hide) {
            ZStack(alignment: .top) { if step == 1 { first.transition(.opacity) } else { second.transition(.opacity) } }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } footer: {
            // Dois botões iguais, na largura toda.
            if step == 1 {
                Button("Cancelar") { AppModel.shared.hide() }.buttonStyle(PlainButton(width: 204))
                Button("Próximo", action: next).buttonStyle(MainButton(width: 204)).disabled(clean.isEmpty || !okSize)
            } else {
                Button("Voltar") { withAnimation(Motion.open) { step = 1 } }.buttonStyle(PlainButton(width: 204))
                Button("Iniciar", action: create).buttonStyle(MainButton(width: 204))
            }
        }
    }
    private func next() { guard !clean.isEmpty, okSize else { return }; withAnimation(Motion.open) { step = 2 } }

    private var first: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) { SectionLabel("Nome do projeto"); Field(hint: "Ana & Leo", text: $name, auto: true).onSubmit(next) }
            Seg(items: [(.tamanho, "Tamanho do álbum"), (.personalizado, "Personalizado")], value: $tab, fill: true)
            ZStack(alignment: .topLeading) { if tab == .tamanho {
                VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top, spacing: 8) { shape(false, "Quadrado", 1, AlbumSpec.squares, $square); shape(true, "Horizontal", 1.42, AlbumSpec.wides, $broad) }
Text("Lâmina aberta: \(dec(spec.widthCM, 2)) × \(dec(spec.heightCM, 2)) cm  ·  \(num(spec.pixelWidth)) × \(num(spec.pixelHeight)) px").font(.mono(11)).foregroundStyle(Mira.dim).lineLimit(1).frame(maxWidth: .infinity)
                }.transition(.opacity)
            } else { custom.transition(.opacity) } }
        }
    }
    private func shape(_ w: Bool, _ title: String, _ r: CGFloat, _ l: [AlbumSpec], _ v: Binding<String>) -> some View {
        let on = wide == w
        return VStack(spacing: 10) {
            Button { withAnimation(Motion.open) { wide = w } } label: {
                VStack(spacing: 11) { AlbumIcon(ratio: r, on: on); Text(title).font(.ui(12, .medium)).foregroundStyle(on ? Mira.t1 : Mira.mute) }
                    .frame(width: 204, height: 164).background(RoundedRectangle(cornerRadius: 6).fill(on ? Mira.raised2 : .clear)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(on ? Mira.t1 : Mira.line2)).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(title).accessibilityAddTraits(on ? .isSelected : [])
            Pick(name: "Tamanho", items: l.map { ($0.name, $0.name + " cm") }, value: Binding(get: { v.wrappedValue }, set: { v.wrappedValue = $0; wide = w }), width: 204).opacity(on ? 1 : 0.45)
        }
    }

    private var custom: some View {
        let u = c.units
        func f(_ n: String, _ v: CGFloat, _ set: @escaping (CGFloat) -> Void) -> some View {
            HStack { Text(n).font(.ui(12)).foregroundStyle(Mira.mute); Spacer(minLength: 6); NumField(name: n, value: u.show(v), unit: u == .pol ? "pol" : u.rawValue, width: 108) { set(min(200, max(0, u.toCM($0)))) } }
        }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Pick(name: "Tamanhos salvos", items: [("", presets.list.isEmpty ? "Nenhum salvo ainda" : "Novo tamanho")] + presets.list.map { ($0.name, $0.name) }, value: Binding(get: { saved }, set: { n in saved = n; if let s = presets.list.first(where: { $0.name == n }) { c = s; presetName = n } }), width: 298)
                Button("Apagar") { presets.remove(saved); saved = ""; presetName = "" }.buttonStyle(PlainButton(width: 110)).disabled(saved.isEmpty)
            }
            HStack(spacing: 8) {
                Field(hint: "Nome para salvar", text: $presetName)
                Button("Salvar") { var s = c; s.name = presetName.trimmingCharacters(in: .whitespaces); presets.put(s); saved = s.name }.buttonStyle(PlainButton(width: 110)).disabled(presetName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Rectangle().fill(Mira.line).frame(height: 1).padding(.vertical, 3)
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel("Lâmina aberta"); f("Largura", c.widthCM) { c.widthCM = $0 }; f("Altura", c.heightCM) { c.heightCM = $0 }
                    HStack { Text("Resolução").font(.ui(12)).foregroundStyle(Mira.mute); Spacer(); NumField(name: "Resolução", value: Double(c.dpi), unit: "ppp", digits: 0, width: 108) { c.dpi = CGFloat(min(600, max(72, $0))) } }
                }
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel("Margens"); f("Corte", c.trimCM) { c.trimCM = $0 }; f("Segurança", c.safeCM) { c.safeCM = $0 }
                    HStack { Text("Unidade").font(.ui(12)).foregroundStyle(Mira.mute); Spacer(); Pick(name: "Unidade", items: Unit.allCases.map { ($0, $0.title) }, value: Binding(get: { c.units }, set: { c.units = $0 }), width: 108) }
                }
            }
            Check(name: "Uma foto pode atravessar a dobra", on: $c.allowCross).padding(.top, 2)
        }
    }

    private static let borders: [(Double, String)] = [(0, "Nenhuma"), (1, "Fina"), (3, "Média"), (6, "Grossa")]
    private static let gaps: [(Double, String)] = [(0, "Nenhum"), (4, "Extrafino"), (8, "Fino"), (16, "Médio"), (28, "Grosso")]
    private func choice(_ title: String, _ l: [(Double, String)], _ v: Binding<Double>) -> some View {
        HStack(spacing: 8) {
            Text(title).font(.ui(12)).foregroundStyle(Mira.mute).frame(width: 138, alignment: .leading)
            Pick(name: title, items: l + (l.contains { $0.0 == v.wrappedValue } ? [] : [(v.wrappedValue, "Personalizado")]), value: v, width: 128)
            NumField(name: title + " em pontos", value: v.wrappedValue, unit: "pt", digits: 1, width: 70) { v.wrappedValue = min(60, max(0, $0)) }
        }
    }
    private var second: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack { SectionLabel("Biblioteca de modelos"); Spacer(); Pick(name: "Filtro de modelos", items: LayoutFilter.allCases.map { ($0, $0.title) }, value: $filter, width: 210) }
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(72), spacing: 14), count: 5), alignment: .leading, spacing: 14) {
                ForEach(Array(SampleLayout.all.enumerated()), id: \.offset) { _, r in SampleLayout(rects: r, ok: r.allSatisfy { filter.allows($0.width / $0.height) }) }
            }.animation(Motion.open, value: filter)
            Rectangle().fill(Mira.line).frame(height: 1)
            SectionLabel("Aparência")
            HStack(spacing: 8) { Text("Cor de fundo").font(.ui(12)).foregroundStyle(Mira.mute).frame(width: 138, alignment: .leading); ColorDot(name: "Cor de fundo", hex: bg) { bg = $0 } }
            HStack(spacing: 8) { choice("Borda em volta das fotos", Self.borders, $border); ColorDot(name: "Cor da borda", hex: borderHex) { borderHex = $0 }.disabled(border == 0).opacity(border == 0 ? 0.25 : 1) }
            choice("Espaço entre as fotos", Self.gaps, $gap)
        }
    }

    private func create() {
        var s = spec
        if tab == .personalizado { s.name = saved.isEmpty ? "\(dec(s.widthCM / 2, 1)) × \(dec(s.heightCM, 1))" : saved } else { UserDefaults.standard.set(square, forKey: "ultimoQuadrado"); UserDefaults.standard.set(broad, forKey: "ultimoHorizontal") }
        s.filter = filter; s.backgroundHex = bg; s.imageBorderPt = border; s.imageBorderHex = borderHex; s.gapPt = gap
        // O projeto ganha uma pasta só dele, dentro da pasta padrão.
        guard Prefs.shared.folderOK else { AppModel.shared.problem = "A pasta padrão \(shortPath(Prefs.shared.folder)) não foi encontrada. Conecte o HD ou escolha outra em Preferências, com ⌘,"; return }
        let base = Files.safeName(clean), root = URL(fileURLWithPath: Prefs.shared.folder, isDirectory: true)
        var dir = root.appendingPathComponent(base, isDirectory: true), n = 2
        while FileManager.default.fileExists(atPath: dir.path) { dir = root.appendingPathComponent("\(base) \(n)", isDirectory: true); n += 1 }
        let u = dir.appendingPathComponent(dir.lastPathComponent + ".acp")
        do { try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true); try Project(name: clean, spec: s).save(u); AppModel.shared.open(u) }
        catch { AppModel.shared.problem = "Não foi possível criar o projeto em \(shortPath(root.path))." }
    }
}

// MARK: Montagem automática

struct AssemblyDialog: View {
    var e: Editor
    @State private var all = false
    @State private var byMoment = true
    @State private var parts: [Chapter] = []
    @State private var looks: [UUID: Look] = [:]
    @State private var counts: [Int] = []
    @State private var total = 0.0
    @State private var progress: Double? = 0
    private var ids: [UUID] {
        if all { return e.shots.map(\.id) }
        let p = e.filtered.filter { e.picked.contains($0.id) }.map(\.id)
        return p.count > 1 ? p : e.shots.filter { e.useCount[$0.id] == nil }.map(\.id)
    }
    private var photos: Int { parts.reduce(0) { $0 + $1.photos.count } }
    private var sum: Int { counts.reduce(0, +) }
    var body: some View {
        DialogShell(title: "Montagem automática", close: AppModel.shared.hide) {
            HStack(spacing: 18) {
                Seg(items: [(false, "Fotos sem usar"), (true, "Refazer o álbum inteiro")], value: $all).disabled(e.spreads.isEmpty).opacity(e.spreads.isEmpty ? 0.4 : 1)
                Check(name: "Separar por momentos", on: $byMoment); Spacer()
            }
            ZStack { if let v = progress {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Olhando as fotos para separar os momentos").font(.ui(12)).foregroundStyle(Mira.t2)
                    GeometryReader { g in ZStack(alignment: .leading) { Rectangle().fill(Mira.line2); Rectangle().fill(Mira.t1).frame(width: g.size.width * v).animation(Motion.move, value: v) } }.frame(height: 3)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if parts.isEmpty {
                Text("Todas as fotos já estão no álbum. Escolha “Refazer o álbum inteiro” para montar de novo.").font(.ui(13)).foregroundStyle(Mira.t2).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 0) {
                    HStack { SectionLabel(parts.contains { $0.moment != nil } ? "Momento" : "Parte"); Spacer(); SectionLabel("Fotos").frame(width: 56, alignment: .trailing); SectionLabel("Lâminas").frame(width: 108, alignment: .trailing) }.padding(.bottom, 8)
                    Rectangle().fill(Mira.line).frame(height: 1)
                    ScrollView { VStack(spacing: 0) { ForEach(Array(parts.enumerated()), id: \.element.id) { i, c in row(i, c) } } }.frame(maxHeight: .infinity)
                    Rectangle().fill(Mira.line).frame(height: 1)
                    HStack(spacing: 12) {
                        Text("Mais fotos por lâmina").font(.ui(11)).foregroundStyle(Mira.dim)
                        Slide(value: Binding(get: { total }, set: { total = $0; counts = Moments.share(parts, total: Int($0.rounded())) }), range: Double(max(parts.count, photos / 12 + 1))...Double(max(parts.count + 1, photos / 2 + 1)), name: "Total de lâminas")
                        Text("Mais lâminas").font(.ui(11)).foregroundStyle(Mira.dim)
                    }.padding(.top, 14)
                }.frame(maxHeight: .infinity, alignment: .top).transition(.opacity)
            } }
        } footer: {
            Text(e.sort == .nome ? "Segue a ordem dos nomes dos arquivos" : "Segue a hora das fotos").font(.ui(11)).foregroundStyle(Mira.dim); Spacer()
            Button("Cancelar") { AppModel.shared.hide() }.buttonStyle(PlainButton(width: Size.second))
            Button("Montar \(sum) \(sum == 1 ? "lâmina" : "lâminas")") { AppModel.shared.hide(); e.assemble(parts, looks: looks, counts: counts, replace: all) }.buttonStyle(MainButton()).disabled(progress != nil || parts.isEmpty)
        }
        .task(id: "\(all)|\(byMoment)") {
            progress = 0
            let (c, l) = await e.chapters(ids, byMoment: byMoment) { v in if !Task.isCancelled { progress = v } }
            guard !Task.isCancelled else { return }
            looks = l; parts = c; total = max(Double(c.count), (Double(photos) / 4).rounded()); counts = Moments.share(c, total: Int(total))
            withAnimation(Motion.open) { progress = nil }
        }
    }
    private func title(_ i: Int) -> String {
        guard let m = parts[i].moment else { return parts.count == 1 ? "Todas as fotos" : "Parte \(i + 1)" }
        let same = parts.indices.filter { parts[$0].moment == m }; return same.count > 1 ? "\(m.title) \(same.firstIndex(of: i)! + 1)" : m.title
    }
    private func row(_ i: Int, _ c: Chapter) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 3) { ForEach(pick(c.photos)) { p in PhotoImage(path: p.path).aspectRatio(contentMode: .fill).frame(width: 46, height: 34).clipped() } }.frame(width: 145, alignment: .leading)
            PopButton(name: "Momento") { r in
                Pops.shared.pick(Moment.allCases.map { m in PopItem(m.title, on: c.moment == m) { if parts.indices.contains(i) { parts[i].moment = m } } } + (i > 0 ? [PopItem("Juntar com o trecho de cima", line: true) { join(i) }] : []), under: r, owner: "momento\(i)")
            } label: { HStack(spacing: 6) { Text(i < parts.count ? title(i) : "").font(.ui(12.5, .medium)).foregroundStyle(Mira.t1).lineLimit(1); Image(systemName: "chevron.down").font(.system(size: 8)).foregroundStyle(Mira.dim); Spacer(minLength: 0) }.frame(width: 150, height: Size.control) }
            Spacer()
            Text("\(c.photos.count)").font(.mono(12)).foregroundStyle(Mira.t2).frame(width: 40, alignment: .trailing)
            HStack(spacing: 4) {
                IconButton(icon: "minus", name: "Menos lâminas", framed: false) { change(i, -1) }.disabled(i >= counts.count || counts[i] <= 1)
                Text(i < counts.count ? "\(counts[i])" : "").font(.mono(12.5, .medium)).foregroundStyle(Mira.t1).lineLimit(1).frame(width: 28)
                IconButton(icon: "plus", name: "Mais lâminas", framed: false) { change(i, 1) }.disabled(i >= counts.count || counts[i] >= c.photos.count)
            }.frame(width: 104, alignment: .trailing)
        }.frame(height: 48).overlay(alignment: .bottom) { Rectangle().fill(Mira.line).frame(height: 1) }
    }
    private func pick(_ p: [Photo]) -> [Photo] { p.count <= 3 ? p : [p[0], p[p.count / 2], p[p.count - 1]] }
    private func change(_ i: Int, _ d: Int) { guard counts.indices.contains(i) else { return }; counts[i] = min(max(1, counts[i] + d), parts[i].photos.count); total = Double(sum) }
    private func join(_ i: Int) { guard i > 0, i < parts.count else { return }; parts[i - 1].photos += parts[i].photos; counts[i - 1] += counts[i]; parts.remove(at: i); counts.remove(at: i) }
}

// MARK: Exportar

struct ExportDialog: View {
    var e: Editor
    @State private var proof = false
    @State private var format = ExportOptions.Format(rawValue: UserDefaults.standard.string(forKey: "formato") ?? "") ?? .jpg
    @State private var pages = false
    @State private var some = false
    @State private var range = ""
    @State private var mark = ""
    @State private var folder: URL?
    private var only: [Int]? { some ? Exporter.range(range, count: e.spreads.count) : Array(e.spreads.indices) }
    private var dest: URL { folder ?? e.url.deletingLastPathComponent() }
    var body: some View {
        let n = only?.count ?? 0, pg = e.spreads.count * 2, big = e.spreads.enumerated().filter { $0.element.items.contains { e.enlargement($0) > Prefs.shared.limit } }.map { "\($0.offset + 1)" }
        let pagesOff = !proof && (pg < e.spec.minPages || pg > e.spec.maxPages)
        DialogShell(title: n == 1 ? "Exportar 1 lâmina" : "Exportar \(n) lâminas", close: AppModel.shared.hide) {
            Seg(items: [(false, "Para impressão"), (true, "Prova para o casal")], value: $proof)
            FolderRow(path: dest.path) { if let u = pickFolder() { folder = u } }
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel("Formato")
                    if proof { Pick(name: "Formato", items: [(.jpg, "JPG"), (.pdf, "PDF")], value: Binding(get: { format == .pdf || format == .pdfx ? .pdf : .jpg }, set: { format = $0 }), width: 190) }
                    else { Pick(name: "Formato", items: ExportOptions.Format.allCases.map { ($0, $0.title) }, value: $format, width: 190) }
                }
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(proof ? "Marca d'água" : "Qualidade")
                    if proof { Field(hint: "Opcional", text: $mark).frame(width: 190) }
                    else { Button("\(Int(Prefs.shared.quality)) · Alterar") { AppModel.shared.show(.preferencias(.qualidade)) }.buttonStyle(PlainButton(width: 190)).disabled(format == .psd) }
                }
                Spacer(minLength: 0)
            }.frame(height: 50, alignment: .top)
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel("O que sai")
                HStack(spacing: 14) {
                    Seg(items: [(false, "Todas as lâminas"), (true, "Só algumas")], value: $some)
                    Field(hint: "1, 3, 5-8", text: $range, mono: true).frame(width: 130).disabled(!some).opacity(some ? 1 : 0.35)
                    Text("Confira os números.").font(.ui(11)).foregroundStyle(Mira.mute).opacity(some && !range.isEmpty && only == nil ? 1 : 0)
                }
                Check(name: "Exportar como páginas simples", on: $pages).disabled(proof).opacity(proof ? 0.35 : 1)
            }.frame(height: 82, alignment: .top)
            Text(detail).font(.ui(12)).foregroundStyle(Mira.mute).lineLimit(2, reservesSpace: true)
            VStack(alignment: .leading, spacing: 6) {
                note(pagesOff ? "O álbum tem \(pg) páginas. O comum é de \(e.spec.minPages) a \(e.spec.maxPages); confirme com a gráfica." : nil)
                note(!proof && !big.isEmpty ? "Fotos ampliadas além de \(Int(Prefs.shared.limit))% nas lâminas \(big.prefix(14).joined(separator: ", "))\(big.count > 14 ? "…" : "")." : nil)
            }
        } footer: {
            Text("Vai para uma pasta nova").font(.ui(11)).foregroundStyle(Mira.dim); Spacer()
            Button("Cancelar") { AppModel.shared.hide() }.buttonStyle(PlainButton(width: Size.second))
            Button(proof ? "Gerar prova" : "Exportar") {
                var o = ExportOptions(); o.format = proof && format != .pdf && format != .pdfx ? .jpg : proof ? .pdf : format; o.profile = e.spec.adobe ? .adobeRGB : .sRGB; o.quality = Prefs.shared.quality / 100; o.sharpness = Prefs.shared.sharpness
                o.singlePages = pages && !proof; o.only = some ? only : nil; o.proof = proof; o.watermark = mark
                if !proof { UserDefaults.standard.set(format.rawValue, forKey: "formato") }
                AppModel.shared.hide(); e.export(to: dest, options: o) { if Prefs.shared.reveal { NSWorkspace.shared.activateFileViewerSelecting([$0]) } }
            }.buttonStyle(MainButton()).disabled(n == 0)
        }
    }
    private var detail: String {
        if proof { return "Imagens leves, com número em cada foto e em cada lâmina, para o casal responder “troca a foto 3 da lâmina 5”." }
        let px = "\(num(e.spec.pixelWidth / (pages ? 2 : 1))) × \(num(e.spec.pixelHeight)) px, \(Int(e.spec.dpi)) ppp, \(e.spec.adobe ? "Adobe RGB" : "sRGB")."
        switch format { case .pdfx: return px + " O PDF/X-3 leva junto o perfil de impressão. Se a gráfica tiver um perfil próprio, avise que o arquivo está em RGB."; case .psd: return px + " Um arquivo por lâmina, com tudo numa camada só."; default: return px }
    }
    /// O lugar do aviso fica reservado, com ou sem aviso.
    private func note(_ s: String?) -> some View { HStack(spacing: 8) { Image(systemName: "exclamationmark.triangle").font(.system(size: 11)); Text(s ?? " ").lineLimit(1).truncationMode(.tail) }.font(.ui(12)).foregroundStyle(Mira.t2).frame(height: 16).opacity(s == nil ? 0 : 1).help(s ?? "") }
}

// MARK: Versões e limpar

struct VersionsDialog: View {
    var e: Editor
    @State private var list: [Backups.Version]?
    @State private var pick: String?
    var body: some View {
        DialogShell(title: "Versões anteriores", close: AppModel.shared.hide) {
            Text("O app guarda a montagem de tempos em tempos, as 20 mais novas. As fotos não são copiadas.").font(.ui(12)).foregroundStyle(Mira.mute)
            ZStack {
                if let l = list {
                    if l.isEmpty { Text("Ainda não há versões guardadas deste projeto.").font(.ui(13)).foregroundStyle(Mira.t2) }
                    else { ScrollView { VStack(spacing: 0) { ForEach(l) { row($0) } } }.scrollIndicators(.never) }
                } else { Text("Abrindo as versões…").font(.ui(12)).foregroundStyle(Mira.dim) }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        } footer: {
            Text("O estado de agora também fica guardado").font(.ui(11)).foregroundStyle(Mira.dim); Spacer()
            Button("Cancelar") { AppModel.shared.hide() }.buttonStyle(PlainButton(width: Size.second))
            Button("Voltar para esta") { if let v = list?.first(where: { $0.id == pick }) { AppModel.shared.hide(); e.goBack(to: v.project) } }.buttonStyle(MainButton()).disabled(pick == nil)
        }.task { let u = e.url, l = await Task.detached { Backups.versions(u) }.value; withAnimation(Motion.open) { list = l } }
    }
    private func row(_ v: Backups.Version) -> some View {
        let on = pick == v.id, n = v.project.spreads.count, used = Set(v.project.spreads.flatMap { $0.items.map(\.photoID) }).count
        return Button { withAnimation(Motion.dim) { pick = v.id } } label: {
            HStack {
                Text(v.date.formatted(.dateTime.day().month(.wide).hour().minute().locale(Locale(identifier: "pt_BR")))).font(.ui(13, .medium)).foregroundStyle(Mira.t1); Spacer()
                Text(n == 0 ? "vazio" : "\(n) \(n == 1 ? "lâmina" : "lâminas")").font(.mono(11.5)).foregroundStyle(Mira.t2).frame(width: 110, alignment: .trailing)
                Text("\(num(used)) \(used == 1 ? "foto" : "fotos")").font(.mono(11.5)).foregroundStyle(Mira.mute).frame(width: 100, alignment: .trailing)
            }.padding(.horizontal, 12).frame(height: 42).background(RoundedRectangle(cornerRadius: 6).fill(on ? Mira.raised2 : .clear)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(on ? Mira.t1 : .clear)).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Confirmação de limpar tudo. O botão cheio é o que não faz nada.
struct ClearDialog: View {
    var e: Editor
    var body: some View {
        let n = e.spreads.count
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Limpar o álbum inteiro?").font(.ui(15, .semibold)).foregroundStyle(Mira.t1)
                Text("\(n == 1 ? "A lâmina sai" : "As \(n) lâminas saem") do álbum, com a montagem, as frases e os textos. As \(num(e.shots.count)) fotos continuam na galeria.\n\nPara voltar atrás, use ⌘Z ou Versões anteriores, no menu Arquivo.").font(.ui(12.5)).foregroundStyle(Mira.t2).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            }.padding(22).frame(maxWidth: .infinity, alignment: .leading)
            Rectangle().fill(Mira.line).frame(height: 1)
            HStack(spacing: 8) {
                Button("Limpar \(n) \(n == 1 ? "lâmina" : "lâminas")") { AppModel.shared.hide(); e.clearAlbum() }.buttonStyle(PlainButton(width: 194))
                Button("Cancelar") { AppModel.shared.hide() }.buttonStyle(MainButton(width: 194)).keyboardShortcut(.defaultAction)
            }.padding(.horizontal, 22).frame(height: 54).background(Mira.panel)
        }.frame(width: 440).background(Mira.bg).clipShape(RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Mira.line2)).shadow(color: .black.opacity(Mira.isLight ? 0.28 : 0.7), radius: 50, y: 30)
    }
}
