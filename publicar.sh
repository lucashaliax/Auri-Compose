#!/bin/bash
# Publica uma versão no GitHub: sempre com o DMG para instalar e o zip que o app usa para se atualizar.
# O número vem do Info.plist. Uso: ./publicar.sh notas.txt
set -e
cd "$(dirname "$0")"; N="${1:?diga o arquivo com as notas da versão}"; R=lucashaliax/auri-compose
V=$(plutil -extract CFBundleShortVersionString raw Info.plist)
[ -z "$(git status --porcelain)" ] || { echo "Há mudanças sem commit."; exit 1; }
git fetch -q; [ "$(git rev-parse HEAD)" = "$(git rev-parse @{u})" ] || { echo "Falta o push."; exit 1; }
gh release view "v$V" -R $R >/dev/null 2>&1 && { echo "A versão $V já foi publicada. Mude o número no Info.plist."; exit 1; }
O=$(mktemp -d); ./montar.sh; ./dmg.sh "$O"
{ cat "$N"; echo; echo "**Na primeira vez que abrir:** o Mac avisa que não conseguiu verificar o app. Feche o aviso, abra Ajustes do Sistema > Privacidade e Segurança e, no fim da página, clique em Abrir Mesmo Assim. O passo a passo também está dentro do DMG."; echo; echo "Para Mac com chip Apple, macOS 15 ou mais novo."; } > "$O/notas.md"
gh release create "v$V" "$O/AuriCompose.dmg" "$O/AuriCompose.zip" -R $R --target "$(git rev-parse HEAD)" --title "Auri Compose $V" --notes-file "$O/notas.md"
echo "Arquivos em $O"
