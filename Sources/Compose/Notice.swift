import SwiftUI

/// Um aviso do app. Com uma saída só, "Entendi" aceita Return. Com uma ação, confirmar pede um clique.
struct Notice {
    var id: String, title: String, text: String
    var action: String?, cancel = "Entendi"
    var close: () -> Void, run: () -> Void = {}
}

extension AppModel {
    /// O aviso que vale agora. Some sozinho quando o motivo acaba.
    var notice: Notice? {
        if quitting, editor?.exporting == true {
            return Notice(id: "sair", title: "Sair durante a exportação?", text: "As lâminas que já saíram ficam na pasta, mas o álbum estará incompleto.", action: "Sair", cancel: "Continuar", close: { self.quitting = false }) { self.leaving = true; NSApp.terminate(nil) }
        }
        if rescue != nil { return Notice(id: "recuperar", title: "Recuperar este projeto?", text: rescueText, action: "Recuperar", cancel: "Cancelar", close: { self.rescue = nil }) { self.acceptRescue() } }
        if let p = problem ?? editor?.problem { return Notice(id: p, title: "Algo não deu certo", text: p, close: { self.problem = nil; self.editor?.problem = nil }) }
        return nil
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
