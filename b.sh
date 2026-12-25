#!/bin/bash
# Compila e mostra só os erros.
cd "$(dirname "$0")"; swift build -c release --arch arm64 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -E "^/.*(error|warning)|Build comp" | sort -u | head -${1:-30}
