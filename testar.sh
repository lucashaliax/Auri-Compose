#!/bin/bash
# Compila uma versão de teste, roda o roteiro e grava as telas em $TMPDIR/lamina-roteiro.
cd "$(dirname "$0")"; R="${LAMINA_SAIDA:-${TMPDIR:-/tmp}/lamina-roteiro}"
[ -n "$LAMINA_SEM_COMPILAR" ] || swift build -c release --arch arm64 --scratch-path .build-teste -Xswiftc -DROTEIRO > "${TMPDIR:-/tmp}/lamina-teste.log" 2>&1 || { sed 's/\x1b\[[0-9;]*m//g' "${TMPDIR:-/tmp}/lamina-teste.log" | grep "error" | sort -u | head; echo "NÃO COMPILOU"; exit 1; }
A=".build-teste/Lamina Teste.app"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
cp .build-teste/release/Lamina "$A/Contents/MacOS/Lamina"; sed 's/com.lucashenrique.lamina/com.lucashenrique.lamina.teste/' Info.plist > "$A/Contents/Info.plist"; cp -R Recursos/. "$A/Contents/Resources/"; codesign --force --sign - "$A" 2>/dev/null
rm -rf "$R"; mkdir -p "$R"
LAMINA_TESTE="$R" LAMINA_FOTOS="${1:-${TMPDIR:-/tmp}/lamina-nucleo/fotos}" timeout 90 "$A/Contents/MacOS/Lamina" -ApplePersistenceIgnoreState YES 2>&1 | grep -E "^(ok|FALHA|TUDO|quadros|[0-9]+ FALHAS)|Fatal"
