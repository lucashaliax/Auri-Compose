#!/bin/bash
# Testa só o motor (sem as telas), já otimizado.
cd "$(dirname "$0")"; T="${TMPDIR:-/tmp}/lamina-nucleo"; mkdir -p "$T"; ln -sfn "$PWD/Sources" "$T/Sources"; ln -sfn "$PWD/Tests" "$T/Tests"; ln -sfn "$PWD/extras" "$T/extras"; grep -v executableTarget Package.swift > "$T/Package.swift"; cd "$T"
export LAMINA_FOTOS="${LAMINA_FOTOS:-$T/fotos}"; [ -d "$LAMINA_FOTOS" ] || swift "$T/../lamina-nucleo/extras/fotos-teste.swift" "$LAMINA_FOTOS"
timeout 170 swift test -c release -Xswiftc -enable-testing 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -E "error:|✘|✔ Test run|^tempo|^arranjo.*NÃO|^filtro|versão|recorded|^prova"
