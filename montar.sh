#!/bin/bash
# Compila só para Apple Silicon e monta o Auri Compose.app nesta pasta.
set -e
cd "$(dirname "$0")"
swift build -c release --arch arm64
BIN="$(swift build -c release --arch arm64 --show-bin-path)/Compose"
APP="Auri Compose.app"
# Começa do zero: resto de uma montagem interrompida estraga a assinatura.
rm -rf "Auri Compose.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Fontes"
cp "$BIN" "$APP/Contents/MacOS/Auri Compose"
# Tira do programa os caminhos deste Mac, que só servem para depurar.
strip -S -x "$APP/Contents/MacOS/Auri Compose" 2>/dev/null
cp Info.plist "$APP/Contents/Info.plist"
cp -R Recursos/. "$APP/Contents/Resources/" 2>/dev/null || true
# A mesma assinatura local do Select. É por ela que o app reconhece as próprias atualizações.
ID=$(security find-identity -p codesigning | awk 'index($0, "\"Select (assinatura local)\"") { print $2; exit }')
[ -n "$ID" ] || { echo "Sem a assinatura local neste Mac: a versão não serviria para atualizar as outras."; exit 1; }
codesign --force --sign "$ID" "$APP"
codesign --verify --deep --strict "$APP"
lipo -archs "$APP/Contents/MacOS/Auri Compose"
