#!/usr/bin/env bash
# ===========================================================================
#  Сборка shinki-os.exe (Windows) — Go cross-compile.
#  Результат: %ROOT%/shinki-os.exe
#  Требуется: Go (golang) и git
# ===========================================================================
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$HERE")"
OUT="$ROOT/shinki-os.exe"

command -v go >/dev/null || { echo "[x] Нужен Go:  sudo apt install golang-go"; exit 1; }

echo "[1/3] подготавливаю embed ($(du -sh "$ROOT" 2>/dev/null | cut -f1) скриптов)"
rm -rf "$HERE/embed"
mkdir -p "$HERE/embed"
cp -r "$ROOT/shinki.sh" "$ROOT/install.sh" "$ROOT/run.sh" "$ROOT/README.md" "$HERE/embed/"
cp -r "$ROOT/lib" "$HERE/embed/lib"
cp -r "$ROOT/data" "$HERE/embed/data"
chmod +x "$HERE/embed/shinki.sh" "$HERE/embed/install.sh" \
       "$HERE/embed/run.sh" "$HERE/embed/lib/hash_id.py"

echo "[2/3] go mod"
cd "$HERE"
printf 'module shinkios/win\n\ngo 1.24\n' > go.mod

echo "[3/3] кросс-сборка windows/amd64"
CGO_ENABLED=0 GOOS=windows GOARCH=amd64 go build -trimpath -ldflags "-s -w" -o "$OUT" .

echo "Готово: $OUT"
ls -lh "$OUT"
file "$OUT"