#!/bin/bash
# Compila uma versão de teste, roda o roteiro e grava as telas em $TMPDIR/compose-roteiro.
cd "$(dirname "$0")"; R="${COMPOSE_SAIDA:-${TMPDIR:-/tmp}/compose-roteiro}"
[ -n "$COMPOSE_SEM_COMPILAR" ] || swift build -c release --arch arm64 --scratch-path .build-teste -Xswiftc -DROTEIRO > "${TMPDIR:-/tmp}/compose-teste.log" 2>&1 || { sed 's/\x1b\[[0-9;]*m//g' "${TMPDIR:-/tmp}/compose-teste.log" | grep "error" | sort -u | head; echo "NÃO COMPILOU"; exit 1; }
A=".build-teste/Compose Teste.app"
# Sem compilar, o app de teste fica como está: várias provas podem rodar ao mesmo tempo.
if [ -z "$COMPOSE_SEM_COMPILAR" ]; then
mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
cp .build-teste/release/Compose "$A/Contents/MacOS/Auri Compose"; strip -S -x "$A/Contents/MacOS/Auri Compose" 2>/dev/null; sed 's/com.lucashenrique.lamina/com.lucashenrique.lamina.teste/; s/auricompose.projeto/auricompose.teste/; s/<string>acp</<string>acpteste</; s/<string>lamina</<string>laminateste</' Info.plist > "$A/Contents/Info.plist"; cp -R Recursos/. "$A/Contents/Resources/"; codesign --force --sign - "$A" 2>/dev/null
fi
[ -n "$COMPOSE_SO_COMPILAR" ] && exit 0
rm -rf "$R"; mkdir -p "$R"
COMPOSE_TESTE="$R" COMPOSE_FOTOS="${1:-${TMPDIR:-/tmp}/compose-nucleo/fotos}" timeout 90 "$A/Contents/MacOS/Auri Compose" -ApplePersistenceIgnoreState YES 2>&1 | grep -E "^(ok|FALHA|TUDO|quadros|[0-9]+ FALHAS)|Fatal"
