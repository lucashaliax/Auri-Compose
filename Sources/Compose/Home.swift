import SwiftUI
import ComposeCore

struct Brand: View {
    var body: some View { HStack(spacing: 5) { Text("AURI COMPOSE").font(.ui(13, .semibold)).tracking(4.4).foregroundStyle(Mira.t1); Dot() }.accessibilityElement(children: .combine) }
}

struct HomeView: View {
    @State private var r = Recents.shared
    @State private var search = ""
    @State private var byName = false
    private var list: [Recent] {
        let l = search.isEmpty ? r.list : r.list.filter { $0.name.localizedCaseInsensitiveContains(search) }
        return byName ? l.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } : l.sorted { $0.modified > $1.modified }
    }
    var body: some View {
        VStack(spacing: 0) {
            WindowHeader {
                Brand().allowsHitTesting(false); Spacer(); UpdateBadge()
                Pick(name: tr("Tema"), items: Theme.allCases.map { ($0, $0.title) }, value: Binding(get: { ThemeStore.shared.theme }, set: { ThemeStore.shared.theme = $0 }), width: 96)
                IconButton(icon: .gear, name: tr("Preferências"), key: "⌘,") { AppModel.shared.show(.preferencias(.geral)) }
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Text(tr("Álbuns")).font(.ui(30, .medium)).foregroundStyle(Mira.t1).fixedSize()
                    if !r.list.isEmpty { Text(count(r.list.count, tr("projeto"), tr("projetos")) + " · " + count(r.list.reduce(0) { $0 + $1.photos }, tr("foto"), tr("fotos"))).font(.mono(11)).foregroundStyle(Mira.mute).lineLimit(1).padding(.leading, 8).padding(.top, 10) }
                    Spacer()
                    if !r.list.isEmpty {
                        Field(hint: tr("Buscar"), text: $search, icon: .search).frame(width: 200)
                        Seg(items: [(false, tr("Recentes")), (true, tr("Nome"))], value: $byName)
                    }
                    Button(tr("Abrir")) { AppModel.shared.pickProject() }.buttonStyle(PlainButton(width: Size.second)).tip(tr("Abrir um projeto do disco"), "⌘O").spot("abrir")
                    Button { AppModel.shared.show(.novo) } label: { HStack(spacing: 7) { Ico(.plus, 14); Text(tr("Novo álbum")) } }.buttonStyle(MainButton(width: Size.main)).tip(tr("Criar um álbum"), "⌘N").spot("novo")
                }.padding(.top, 34).padding(.bottom, 22)
                if r.list.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(tr("Nenhum álbum ainda. Crie o primeiro e arraste as fotos para dentro.")).font(.ui(12)).foregroundStyle(Mira.mute)
                        Button(tr("Criar álbum")) { AppModel.shared.show(.novo) }.buttonStyle(PlainButton(width: Size.second))
                    }.padding(.top, 30)
                    Spacer()
                } else {
                    HStack(spacing: 0) { SectionLabel(tr("Projeto")); Spacer(); SectionLabel(tr("Fotos")).frame(width: 110, alignment: .trailing); SectionLabel(tr("Lâminas")).frame(width: 100, alignment: .trailing); SectionLabel(tr("Situação")).frame(width: 170, alignment: .leading).padding(.leading, 40) }.padding(.horizontal, 16).padding(.bottom, 10)
                    Rectangle().fill(Mira.line).frame(height: 1)
                    ScrollView { LazyVStack(spacing: 0) { ForEach(list) { RecentRow(p: $0) } } }.scrollIndicators(.automatic)
                }
            }.padding(.horizontal, 48).frame(maxHeight: .infinity, alignment: .top)
            FootBar(side: 48) {
                DiskList(paths: r.list.map(\.path)); Spacer(minLength: 0)
                Text(count(r.list.reduce(0) { $0 + $1.spreads }, tr("lâmina"), tr("lâminas")) + " · " + count(r.list.count { $0.exported != nil }, tr("exportado"), tr("exportados"))).opacity(r.list.isEmpty ? 0 : 1)
            }
        }.background(Mira.bg)
            // A busca só recebe o cursor quando a pessoa clica nela.
            .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { if AppModel.shared.dialog == nil { Delegate.window?.makeFirstResponder(nil) } } }
    }
}

struct RecentRow: View {
    var p: Recent
    @State private var over = false
    var body: some View {
        let here = FileManager.default.fileExists(atPath: p.path)
        Button { AppModel.shared.open(URL(fileURLWithPath: p.path)) } label: {
            HStack(spacing: 0) {
                Group { if let c = p.cover { PhotoImage(path: c).aspectRatio(contentMode: .fill) } else { Mira.pbg } }.frame(width: 138, height: 78).clipShape(RoundedRectangle(cornerRadius: 4))
                VStack(alignment: .leading, spacing: 5) {
                    Text(p.name).font(.ui(16, .medium)).foregroundStyle(Mira.t1).lineLimit(1)
                    Text(p.modified.formatted(.dateTime.day().month(.wide).year().locale(Language.locale))).font(.mono(11)).foregroundStyle(Mira.dim)
                }.padding(.leading, 22)
                Spacer()
                Text(tr("\(num(p.used)) de \(num(p.photos))")).font(.mono(12)).foregroundStyle(Mira.t2).frame(width: 110, alignment: .trailing)
                Text(num(p.spreads)).font(.mono(12)).foregroundStyle(Mira.t2).frame(width: 100, alignment: .trailing)
                Text(!here ? tr("Disco desconectado") : p.exported != nil ? tr("Exportado") : p.spreads == 0 ? tr("Vazio") : tr("Em montagem")).font(.ui(12)).foregroundStyle(here ? Mira.t2 : Mira.dim).frame(width: 150, alignment: .leading).padding(.leading, 40)
                Ico(.right, 14).foregroundStyle(Mira.dim).frame(width: 20)
            }.padding(.horizontal, 16).frame(height: 104).background(over ? Mira.panel : .clear).contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { over = $0 }.animation(Motion.hover, value: over)
            .overlay(alignment: .bottom) { Rectangle().fill(Mira.line).frame(height: 1) }
            .rightMenu {
                [PopItem(tr("Mostrar no Finder"), icon: .folder, disabled: !here) { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: p.path)]) }, PopItem(tr("Tirar da lista"), icon: .cross) { Recents.shared.remove(p.path) }]
            }
    }
}

