#!/bin/bash
# Faz o AuriCompose.dmg e o AuriCompose.zip a partir do app já montado e assinado. Uso: ./dmg.sh pasta-de-saida
set -e
cd "$(dirname "$0")"; APP="Auri Compose.app"; OUT="${1:?diga a pasta de saída}"; V="Auri Compose"; M="/Volumes/$V"
codesign --verify --deep --strict "$APP"
[ -e "$M" ] && { echo "Já existe um disco \"$V\" aberto. Ejete e tente de novo."; exit 1; }
# O Finder guarda no DMG o caminho desta pasta: por isso um nome neutro, fora das pastas da pessoa.
T=$(mktemp -d /tmp/auricompose.XXXX); trap 'hdiutil detach -quiet "$M" 2>/dev/null || true; rm -rf "$T"' EXIT
swiftc -O extras/dmg/fundo.swift -o "$T/fundo"; clang -w -framework Foundation -framework CoreServices extras/dmg/apelido.m -o "$T/apelido"
hdiutil create -quiet -size 60m -fs HFS+ -volname "$V" "$T/rw.dmg"
hdiutil attach -quiet -nobrowse -noautoopen "$T/rw.dmg"
ditto "$APP" "$M/$APP"; ln -s /Applications "$M/Applications"; cp "extras/dmg/Leia-me · Read me.txt" "$M/"
mkdir "$M/.fundo"; "$T/fundo" Recursos/Fontes "$M/.fundo/fundo.tiff"
cp Recursos/AuriCompose.icns "$M/.VolumeIcon.icns"; xcrun SetFile -a C "$M"
"$T/apelido" "$M/.fundo/fundo.tiff" "$T/a" "$T/b"
python3 extras/dmg/janela.py "$M/.DS_Store" "$T/a" "$T/b" 680 560 96 "$APP=140,92" "Applications=330,92" "Leia-me · Read me.txt=540,92"
chflags hidden "$M/.fundo"; sync; hdiutil detach -quiet "$M"
rm -f "$OUT/AuriCompose.dmg" "$OUT/AuriCompose.zip"
hdiutil convert -quiet "$T/rw.dmg" -format UDZO -imagekey zlib-level=9 -o "$OUT/AuriCompose.dmg"; hdiutil verify -quiet "$OUT/AuriCompose.dmg"
ditto -c -k --keepParent --norsrc "$APP" "$OUT/AuriCompose.zip"
ls -lh "$OUT/AuriCompose.dmg" "$OUT/AuriCompose.zip" | awk '{print $5, $NF}'
