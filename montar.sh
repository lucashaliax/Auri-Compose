#!/bin/bash
# Compila só para Apple Silicon e monta o Auri Compose.app nesta pasta.
set -e
cd "$(dirname "$0")"
swift build -c release --arch arm64
BIN="$(swift build -c release --arch arm64 --show-bin-path)/Compose"
APP="Auri Compose.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Fontes"
cp "$BIN" "$APP/Contents/MacOS/Auri Compose"
cp Info.plist "$APP/Contents/Info.plist"
cp -R Recursos/. "$APP/Contents/Resources/" 2>/dev/null || true
codesign --force --sign - "$APP"
lipo -archs "$APP/Contents/MacOS/Auri Compose"
