#!/bin/bash
# Вспомогательный запуск SHINKI одной фразой (используется Android-лаунчером):
#   bash run.sh "расшифровать хеш abc…"   — выполнить фразу
#   bash run.sh                           — открыть полный терминал SHINKI
SHINKI_ROOT="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
if [[ -n "$1" ]]; then
    exec bash "$SHINKI_ROOT/shinki.sh" "$1"
else
    exec bash "$SHINKI_ROOT/shinki.sh"
fi