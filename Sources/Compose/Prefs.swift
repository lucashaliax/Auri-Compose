import SwiftUI
import ComposeCore

/// Preferências do app, guardadas neste Mac.
@Observable final class Prefs {
    static let shared = Prefs()
    @ObservationIgnored private let d = UserDefaults.standard
    var folder: String { didSet { d.set(folder, forKey: "pasta") } }
    var goToNew: Bool { didSet { d.set(goToNew, forKey: "irParaNova") } }
    var dropAdds: Bool { didSet { d.set(dropAdds, forKey: "soltarJunta") } }
    /// 0: só ao enquadrar; 1: sempre; 2: nunca.
    var thirds: Int { didSet { d.set(thirds, forKey: "tercos") } }
    var wheel: Double { didSet { d.set(wheel, forKey: "rolagem") } }
    var showReorder: Bool { didSet { d.set(showReorder, forKey: "mudaOrdem") } }
    var reuse: Bool { didSet { d.set(reuse, forKey: "repetir") } }
    var reveal: Bool { didSet { d.set(reveal, forKey: "abrirPasta") } }
    var exif: Set<String> { didSet { d.set(Array(exif), forKey: "exif") } }
    var quality: Double { didSet { d.set(quality, forKey: "qualidade") } }
    var sharpness: Int { didSet { d.set(sharpness, forKey: "nitidez") } }
    /// Procurar versões novas no GitHub por conta própria.
    var autoUpdate: Bool { didSet { d.set(autoUpdate, forKey: "atualizar") } }
    var limit: Double { didSet { d.set(limit, forKey: "ampliacao") } }

    init() {
        func b(_ k: String, _ v: Bool) -> Bool { UserDefaults.standard.object(forKey: k) as? Bool ?? v }
        folder = d.string(forKey: "pasta") ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].path
        goToNew = b("irParaNova", true); dropAdds = b("soltarJunta", false); showReorder = b("mudaOrdem", true); reuse = b("repetir", true); reveal = b("abrirPasta", true); autoUpdate = b("atualizar", true)
        thirds = d.integer(forKey: "tercos"); wheel = d.object(forKey: "rolagem") as? Double ?? 1
        exif = Set(d.stringArray(forKey: "exif") ?? ["perfil", "dim", "vel", "abe", "iso", "focal", "hora"])
        quality = d.object(forKey: "qualidade") as? Double ?? 100; sharpness = d.object(forKey: "nitidez") as? Int ?? 2; limit = d.object(forKey: "ampliacao") as? Double ?? 120
    }
    var folderOK: Bool { var dir: ObjCBool = false; return FileManager.default.fileExists(atPath: folder, isDirectory: &dir) && dir.boolValue }
    static var sharpNames: [String] { [tr("Nenhuma"), tr("Baixa"), tr("Média (recomendada)"), tr("Alta")] }
}

/// Tamanhos personalizados que a pessoa salvou.
@Observable final class Presets {
    static let shared = Presets()
    private(set) var list: [AlbumSpec] = []
    private let url = Files.support.appendingPathComponent("tamanhos.json")
    init() { list = (Safe.load([AlbumSpec].self, url) ?? []).filter { $0.widthCM.isFinite && $0.heightCM.isFinite && $0.widthCM > 1 && $0.heightCM > 1 } }
    private func save() { Safe.store(list, url) }
    func put(_ s: AlbumSpec) { list.removeAll { $0.name == s.name }; list.append(s); save() }
    func remove(_ n: String) { list.removeAll { $0.name == n }; save() }
}

func pickFolder(_ prompt: String = tr("Usar esta pasta")) -> URL? {
    let p = NSOpenPanel(); p.canChooseFiles = false; p.canChooseDirectories = true; p.canCreateDirectories = true; p.prompt = prompt
    return p.runModal() == .OK ? p.url : nil
}
func shortPath(_ p: String) -> String { p.replacingOccurrences(of: NSHomeDirectory(), with: "~") }

enum PrefTab: Hashable { case geral, interacao, inspetor, qualidade, atalhos, sobre
    static var all: [(PrefTab, String, Glyph)] { [(.geral, tr("Geral"), .gear), (.interacao, tr("Interação"), .cursor), (.inspetor, tr("Inspetor"), .panel), (.qualidade, tr("Imagem"), .photo), (.atalhos, tr("Atalhos"), .keys), (.sobre, tr("Sobre"), .info)] }
}

struct PrefsDialog: View {
    @State var tab = PrefTab.geral
    @Bindable private var p = Prefs.shared
    @State private var cache: Int64?
    @State private var updates = Updates.shared
    @State private var keys = Shortcuts.shared
    var body: some View {
        DialogFrame(title: tr("Preferências"), width: 800, close: AppModel.shared.hide) {
            HStack(spacing: 0) {
                VStack(spacing: 3) {
                    ForEach(PrefTab.all, id: \.0) { t, s, g in
                        let on = tab == t
                        Button { withAnimation(Motion.open) { tab = t } } label: {
                            HStack(spacing: 10) { Ico(g); Text(s).font(.ui(12, on ? .semibold : .regular)); Spacer(minLength: 0) }.foregroundStyle(on ? Mira.t1 : Mira.mute).padding(.horizontal, 11).frame(height: 34)
                        }.buttonStyle(LineButton(on: on)).accessibilityAddTraits(on ? .isSelected : [])
                    }
                    Spacer(minLength: 0)
                }.padding(12).frame(width: 170).background(Mira.rail)
                Rectangle().fill(Mira.line).frame(width: 1)
                ZStack(alignment: .topLeading) {
                    switch tab { case .geral: geral.transition(.opacity); case .interacao: interacao.transition(.opacity); case .inspetor: inspetor.transition(.opacity); case .qualidade: qualidade.transition(.opacity); case .atalhos: ShortcutPrefs().transition(.opacity); case .sobre: sobre.transition(.opacity) }
                }.frame(width: 581, height: 380, alignment: .topLeading).padding(24)
            }.frame(height: 428)
        } footer: {
            if tab == .atalhos { Button(tr("Voltar ao padrão")) { keys.capture = nil; keys.restore() }.buttonStyle(PlainButton(width: Size.second)).disabled(keys.isStandard) } else { Text(tr("Tudo é salvo na hora")).font(.ui(11)).foregroundStyle(Mira.dim) }
            Spacer(); Button(tr("Concluir")) { AppModel.shared.hide() }.buttonStyle(MainButton())
        }
    }

    private var geral: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(tr("Pasta padrão dos projetos"))
                FolderRow(path: p.folder) { if let u = pickFolder() { p.folder = u.path } }
                Text(p.folderOK ? tr("Cada projeto novo ganha uma pasta com o nome dele aqui dentro.") : tr("Esta pasta não foi encontrada. Confira se o HD está conectado.")).font(.ui(11)).foregroundStyle(p.folderOK ? Mira.dim : Mira.t1).lineLimit(1)
            }
            HStack {
                Text(cache.map { tr("As miniaturas guardadas ocupam \($0.formatted(.byteCount(style: .file).locale(Language.locale))).") } ?? tr("Medindo as miniaturas…")).font(.ui(12)).foregroundStyle(Mira.t2)
                Spacer(); Button(tr("Limpar")) { Files.clearCaches(); measure() }.buttonStyle(PlainButton(width: Size.second)).disabled((cache ?? 0) == 0)
            }.task { measure() }
            VStack(alignment: .leading, spacing: 11) {
                Check(name: tr("Permitir usar a mesma foto mais de uma vez"), on: $p.reuse)
                Check(name: tr("Abrir a pasta depois de exportar"), on: $p.reveal)
                Check(name: tr("Procurar atualizações sozinho"), on: $p.autoUpdate)
            }
            HStack { Text(tr("Guia do app")).font(.ui(12)).foregroundStyle(Mira.t1); Spacer(); Button(tr("Ver agora")) { AppModel.shared.startTour() }.buttonStyle(PlainButton(width: Size.second)) }
            HStack { Text(tr("Língua")).font(.ui(12)).foregroundStyle(Mira.t1); Spacer(); Seg(items: AppLanguage.allCases.map { ($0, $0.rawValue) }, value: Tongue.binding) }
            HStack { Text(tr("Tema")).font(.ui(12)).foregroundStyle(Mira.t1); Spacer(); Seg(items: Theme.allCases.map { ($0, $0.title) }, value: Binding(get: { ThemeStore.shared.theme }, set: { ThemeStore.shared.theme = $0 })) }
        }
    }
    private func measure() { Task { cache = await Task.detached { Files.cacheSize() }.value } }

    private var interacao: some View {
        VStack(alignment: .leading, spacing: 15) {
            row(tr("Ao soltar uma foto em cima de outra"), tr("A tecla Option faz o contrário.")) { Seg(items: [(false, tr("Troca")), (true, tr("Junta à lâmina"))], value: $p.dropAdds) }
            row(tr("Ao criar uma lâmina nova")) { Seg(items: [(true, tr("Ir para ela")), (false, tr("Ficar onde estou"))], value: $p.goToNew) }
            row(tr("Regra dos terços sobre a foto")) { Seg(items: [(0, tr("Ao enquadrar")), (1, tr("Sempre")), (2, tr("Nunca"))], value: $p.thirds) }
            row(tr("Velocidade da rolagem")) { HStack(spacing: 8) { Slide(value: $p.wheel, range: 0.4...2.5, name: tr("Velocidade da rolagem"), reset: 1).frame(width: 190); Text("\(Int((p.wheel * 100).rounded()))%").font(.mono(11)).foregroundStyle(Mira.t2).frame(width: 40, alignment: .trailing) } }
            Check(name: tr("Mostrar também os layouts que mudam a ordem das fotos"), on: $p.showReorder)
        }
    }
    private func row<C: View>(_ t: String, _ s: String? = nil, @ViewBuilder _ c: () -> C) -> some View {
        HStack { VStack(alignment: .leading, spacing: 3) { Text(t).font(.ui(12)).foregroundStyle(Mira.t1); if let s { Text(s).font(.ui(11)).foregroundStyle(Mira.dim) } }; Spacer(); c() }.frame(height: 36)
    }

    private var inspetor: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text(tr("O que mostrar em Informação da imagem")).font(.ui(12)).foregroundStyle(Mira.mute)
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 13) {
                ForEach(Reader.exifFields, id: \.0) { k, n in Check(name: n, on: Binding(get: { p.exif.contains(k) }, set: { if $0 { p.exif.insert(k) } else { p.exif.remove(k) } })) }
            }
        }
    }
    private var sobre: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 28) {
                Image(nsImage: NSApp.applicationIconImage).resizable().interpolation(.high).frame(width: 104, height: 104).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text("AURI COMPOSE").font(.ui(24, .bold)).kerning(3).foregroundStyle(Mira.t1)
                    Text(tr("Versão \(Updates.version) (\(Updates.build))")).font(.mono(12)).foregroundStyle(Mira.mute).padding(.top, 4).textSelection(.enabled)
                    Text(tr("Desenvolvido para Auri Memórias por Lucas Haliax")).font(.ui(13, .medium)).foregroundStyle(Mira.t1).padding(.top, 10)
                }
            }.padding(.top, 8).padding(.bottom, 22)
            Rectangle().fill(Mira.line).frame(height: 1)
            HStack(spacing: 8) {
                if case .found(let v) = updates.state { Button(tr("Instalar a \(v)")) { updates.install(v) }.buttonStyle(MainButton(width: 150)) }
                else { Button(tr("Procurar atualização")) { updates.check() }.buttonStyle(PlainButton(width: 150)).disabled(updates.working) }
                Button(tr("Abrir no GitHub")) { NSWorkspace.shared.open(Updates.page) }.buttonStyle(PlainButton(width: 150))
            }.padding(.top, 22)
            // O lugar da resposta já existe antes dela.
            Text(updates.text).font(.ui(12)).foregroundStyle(Mira.mute).lineLimit(2, reservesSpace: true).padding(.top, 18).animation(Motion.open, value: updates.state)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private var qualidade: some View {
        VStack(alignment: .leading, spacing: 18) {
            SectionLabel(tr("Exportação"))
            row(tr("Qualidade do JPG")) { HStack(spacing: 8) { Slide(value: $p.quality, range: 60...100, name: tr("Qualidade do JPG"), reset: 100).frame(width: 190); Text("\(Int(p.quality.rounded()))").font(.mono(11)).foregroundStyle(Mira.t2).frame(width: 40, alignment: .trailing) } }
            row(tr("Nitidez de saída"), tr("Compensa a leve perda ao reduzir a foto para o tamanho do papel.")) { Pick(name: tr("Nitidez"), items: Prefs.sharpNames.enumerated().map { ($0.offset, $0.element) }, value: $p.sharpness, width: 180) }
            SectionLabel(tr("Aviso de resolução"))
            row(tr("Avisar quando a foto passar de"), tr("Acima disso a foto pode perder nitidez no papel.")) { HStack(spacing: 8) { Slide(value: $p.limit, range: 100...200, name: tr("Limite de ampliação"), reset: 120).frame(width: 190); Text("\(Int(p.limit.rounded()))%").font(.mono(11)).foregroundStyle(Mira.t2).frame(width: 40, alignment: .trailing) } }
        }
    }
}

struct FolderRow: View {
    var path: String, change: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Ico(.folder).foregroundStyle(Mira.mute)
            Text(shortPath(path)).font(.mono(11)).foregroundStyle(Mira.t2).lineLimit(1).truncationMode(.middle); Spacer()
            Button(tr("Escolher"), action: change).buttonStyle(PlainButton(width: Size.second))
        }.padding(.leading, 12).padding(.trailing, 7).frame(height: 42).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Mira.line2))
    }
}
