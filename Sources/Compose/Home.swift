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
            HStack(spacing: 8) {
                Brand().padding(.leading, 74); Spacer()
                Pick(name: "Tema", items: Theme.allCases.map { ($0, $0.title) }, value: Binding(get: { ThemeStore.shared.theme }, set: { ThemeStore.shared.theme = $0 }), width: 96)
            }.padding(.leading, 0).padding(.trailing, 14).frame(height: 45).background { Mira.panel.titleBar() }
            Knurl().background(Mira.panel)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Text("Álbuns").font(.ui(30, .medium)).foregroundStyle(Mira.t1).fixedSize()
                    if !r.list.isEmpty { Text(r.list.count == 1 ? "1 projeto" : "\(num(r.list.count)) projetos").font(.mono(11.5)).foregroundStyle(Mira.dim).padding(.leading, 8).padding(.top, 10) }
                    Spacer()
                    if !r.list.isEmpty {
                        Field(hint: "Buscar", text: $search, icon: "magnifyingglass").frame(width: 200)
                        Seg(items: [(false, "Recentes"), (true, "Nome")], value: $byName)
                    }
                    Button("Abrir") { AppModel.shared.pickProject() }.buttonStyle(PlainButton(width: Size.second))
                    Button { AppModel.shared.show(.novo) } label: { HStack(spacing: 7) { Image(systemName: "plus").font(.system(size: 11, weight: .semibold)); Text("Novo álbum") } }.buttonStyle(MainButton(width: Size.main))
                }.padding(.top, 34).padding(.bottom, 22)
                if r.list.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Nenhum álbum ainda. Crie o primeiro e arraste as fotos para dentro.").font(.ui(13)).foregroundStyle(Mira.mute)
                        Button("Criar álbum") { AppModel.shared.show(.novo) }.buttonStyle(PlainButton(width: Size.second))
                    }.padding(.top, 30)
                    Spacer()
                } else {
                    HStack(spacing: 0) { SectionLabel("Projeto"); Spacer(); SectionLabel("Fotos").frame(width: 110, alignment: .trailing); SectionLabel("Lâminas").frame(width: 100, alignment: .trailing); SectionLabel("Situação").frame(width: 170, alignment: .leading).padding(.leading, 40) }.padding(.horizontal, 16).padding(.bottom, 10)
                    Rectangle().fill(Mira.line).frame(height: 1)
                    ScrollView { LazyVStack(spacing: 0) { ForEach(list) { RecentRow(p: $0) } } }.scrollIndicators(.automatic)
                }
            }.padding(.horizontal, 48)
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
                    Text(p.modified.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "pt_BR")))).font(.mono(11)).foregroundStyle(Mira.dim)
                }.padding(.leading, 22)
                Spacer()
                Text("\(num(p.used)) de \(num(p.photos))").font(.mono(12)).foregroundStyle(Mira.t2).frame(width: 110, alignment: .trailing)
                Text(num(p.spreads)).font(.mono(12)).foregroundStyle(Mira.t2).frame(width: 100, alignment: .trailing)
                Text(!here ? "Disco desconectado" : p.exported != nil ? "Exportado" : p.spreads == 0 ? "Vazio" : "Em montagem").font(.ui(12)).foregroundStyle(here ? Mira.t2 : Mira.dim).frame(width: 150, alignment: .leading).padding(.leading, 40)
                Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(Mira.dim).frame(width: 20)
            }.padding(.horizontal, 16).frame(height: 104).background(over ? Mira.panel : .clear).contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { over = $0 }.animation(Motion.hover, value: over)
            .overlay(alignment: .bottom) { Rectangle().fill(Mira.line).frame(height: 1) }
            .rightMenu {
                [PopItem("Mostrar no Finder", icon: "folder", disabled: !here) { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: p.path)]) }, PopItem("Tirar da lista", icon: "xmark") { Recents.shared.remove(p.path) }]
            }
    }
}

