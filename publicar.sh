#!/bin/bash
# Publica uma versão no GitHub: sempre com o DMG para instalar e o zip que o app usa para se atualizar.
# O número vem do Info.plist. Uso: ./publicar.sh notas.txt
set -e
cd "$(dirname "$0")"; N="${1:?diga o arquivo com as notas da versão}"; R=lucashaliax/Auri-Compose
V=$(plutil -extract CFBundleShortVersionString raw Info.plist)
[ -z "$(git status --porcelain)" ] || { echo "Há mudanças sem commit."; exit 1; }
git fetch -q; [ "$(git rev-parse HEAD)" = "$(git rev-parse @{u})" ] || { echo "Falta o push."; exit 1; }
gh release view "v$V" -R $R >/dev/null 2>&1 && { echo "A versão $V já foi publicada. Mude o número no Info.plist."; exit 1; }
O=$(mktemp -d); ./montar.sh; ./dmg.sh "$O"
# Última conferência do que vai para fora: nada deste Mac dentro do app nem do DMG.
mkdir "$O/m" "$O/x"; ditto -x -k "$O/AuriCompose.zip" "$O/x"; hdiutil attach -quiet -nobrowse -readonly -mountpoint "$O/m" "$O/AuriCompose.dmg"
if LC_ALL=C grep -rlaE "/Users/|/var/folders|$(scutil --get LocalHostName)" "$O/x" "$O/m" --exclude-dir=Applications; then hdiutil detach -quiet "$O/m"; echo "Há caminho deste Mac nos arquivos acima. Nada foi publicado."; exit 1; fi
hdiutil detach -quiet "$O/m"; echo "Nenhum caminho deste Mac."
{ cat "$N"; echo; echo "**Na primeira vez que abrir:** o Mac avisa que não conseguiu verificar o app. Feche o aviso, abra Ajustes do Sistema > Privacidade e Segurança e, no fim da página, clique em Abrir Mesmo Assim. O passo a passo também está dentro do DMG."; echo; echo "Para Mac com chip Apple, macOS 15 ou mais novo."; } > "$O/notas.md"
gh release create "v$V" "$O/AuriCompose.dmg" "$O/AuriCompose.zip" -R $R --target "$(git rev-parse HEAD)" --title "Auri Compose $V" --notes-file "$O/notas.md"
echo "Arquivos em $O"
