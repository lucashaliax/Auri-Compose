import SwiftUI
import ComposeCore

/// Um aviso do app. Com uma saída só, "Entendi" aceita Return. Com uma ação, confirmar pede um clique.
struct Notice {
    var id: String, title: String, text: String
    var action: String?, cancel = tr("Entendi")
    var close: () -> Void, run: () -> Void = {}
}

extension AppModel {
    /// O aviso que vale agora. Some sozinho quando o motivo acaba.
    var notice: Notice? {
        if quitting, editor?.exporting == true {
            return Notice(id: "sair", title: tr("Sair durante a exportação?"), text: tr("As lâminas que já saíram ficam na pasta, mas o álbum estará incompleto."), action: tr("Sair"), cancel: tr("Continuar"), close: { self.quitting = false }) { self.leaving = true; NSApp.terminate(nil) }
        }
        if rescue != nil { return Notice(id: "recuperar", title: tr("Recuperar este projeto?"), text: rescueText, action: tr("Recuperar"), cancel: tr("Cancelar"), close: { self.rescue = nil }) { self.acceptRescue() } }
        if let p = problem ?? editor?.problem { return Notice(id: p, title: tr("Algo não deu certo"), text: p, close: { self.problem = nil; self.editor?.problem = nil }) }
        if case .found(let v) = Updates.shared.state, Updates.shared.announce {
            return Notice(id: "versao" + v, title: tr("Auri Compose \(v) disponível"), text: tr("O app salva tudo, baixa a versão nova, fecha e abre de novo sozinho. Leva menos de um minuto."), action: tr("Atualizar"), cancel: tr("Depois"), close: { Updates.shared.announce = false }) { Updates.shared.announce = false; Updates.shared.install(v) }
        }
        return nil
    }
}

/// Fica no cabeçalho enquanto há versão nova: avisa sem interromper.
struct UpdateBadge: View {
    @State private var u = Updates.shared
    var body: some View {
        switch u.state {
        case .found(let v): Button(tr("Atualizar para a \(v)")) { u.install(v) }.buttonStyle(PlainButton(width: 150)).tip(tr("O app salva tudo, baixa a versão nova, fecha e abre de novo sozinho. Leva menos de um minuto.")).transition(.opacity)
        case .installing: Button(tr("Baixando…")) {}.buttonStyle(PlainButton(width: 150)).disabled(true).transition(.opacity)
        default: EmptyView()
        }
    }
}

struct NoticeView: View {
    let n: Notice
    var body: some View {
        DialogFrame(title: n.title, width: 460, close: n.close) {
            Text(n.text).font(.ui(12)).lineSpacing(3).foregroundStyle(Mira.t2).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).padding(20).frame(maxWidth: .infinity, alignment: .leading)
        } footer: {
            Spacer()
            if let a = n.action {
                Button(n.cancel, action: n.close).buttonStyle(PlainButton(width: Size.second))
                Button(a, action: n.run).buttonStyle(MainButton())
            } else { Button(n.cancel, action: n.close).buttonStyle(MainButton()) }
        }
        // Tira o cursor do campo que estava sendo digitado.
        .onAppear { Delegate.window?.makeFirstResponder(nil) }
        .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
    }
}
