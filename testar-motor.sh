#!/bin/bash
# Testa só o motor (sem as telas), já otimizado.
cd "$(dirname "$0")"; T="${TMPDIR:-/tmp}/compose-nucleo"; mkdir -p "$T"; ln -sfn "$PWD/Sources" "$T/Sources"; ln -sfn "$PWD/Tests" "$T/Tests"; ln -sfn "$PWD/extras" "$T/extras"; grep -v executableTarget Package.swift > "$T/Package.swift"; cd "$T"
# Os arquivos estragados de propósito saem no fim, mesmo se um teste falhar. As fotos geradas também; a compilação fica, para a próxima ser rápida.
trap 'find "${TMPDIR:-/tmp}" -maxdepth 1 \( -name "compose-ruim-*" -o -name compose-testes \) -exec rm -rf {} + 2>/dev/null; rm -rf "$T/fotos"' EXIT
export COMPOSE_FOTOS="${COMPOSE_FOTOS:-$T/fotos}"; [ -d "$COMPOSE_FOTOS" ] || swift "$T/../compose-nucleo/extras/fotos-teste.swift" "$COMPOSE_FOTOS"
timeout 170 swift test -c release -Xswiftc -enable-testing 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -E "error:|✘|✔ Test run|^tempo|^arranjo.*NÃO|^filtro|versão|recorded|^prova"
