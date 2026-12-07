#!/usr/bin/env bash
# ===========================================================================
#  Сборка shinki-os.apk напрямую через Android SDK (без Gradle).
#
#  Требуется: JDK 8+, Android build-tools + platform.
#  SDK ищется в $ANDROID_HOME, затем ~/android-sdk, /opt/android-sdk.
#  Результат: %REPO%/shinki-os.apk
# ===========================================================================
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$HERE")"

SDK="${ANDROID_HOME:-}"
for c in "$HOME/android-sdk" "/opt/android-sdk" "/usr/lib/android-sdk"; do
    [[ -n "$SDK" ]] && break
    [[ -d "$c/build-tools" ]] && SDK="$c"
done
[[ -d "$SDK" ]] || { echo "[x] Нет Android SDK в \$ANDROID_HOME / ~/android-sdk"; exit 1; }

BT="$(ls -d "$SDK"/build-tools/* 2>/dev/null | sort -V | tail -1)"
PLATLIB="$(ls -d "$SDK"/platforms/* 2>/dev/null | sort -V | tail -1)"
[[ -n "$BT" && -f "$PLATLIB/android.jar" ]] || {
    echo "[x] Нужны android-платформа и build-tools в SDK: $SDK"; exit 1; }

AAPT2="$BT/aapt2"; D8="$BT/d8"
ZIPALIGN="$BT/zipalign"; APKSIGNER="$BT/apksigner"
KEY="$HERE/debug.keystore"
WORK="$HERE/build"
OUT="$ROOT/shinki-os.apk"

rm -rf "$WORK"
mkdir -p "$WORK/gen" "$WORK/classes" "$WORK/dex" "$WORK/assets/shinki"

echo "[1/6] aapt2 compile (res)"
"$AAPT2" compile --dir "$HERE/res" -o "$WORK/res.zip"

echo "[2/6] aapt2 link (manifest + res + assets)"
cp "$ROOT/termux.sh" "$WORK/assets/shinki/termux.sh"
"$AAPT2" link -o "$WORK/base.apk" -I "$PLATLIB/android.jar" \
    --manifest "$HERE/AndroidManifest.xml" \
    -A "$WORK/assets" \
    --java "$WORK/gen" \
    "$WORK/res.zip"

echo "[3/6] javac"
javac -source 8 -target 8 -bootclasspath "$PLATLIB/android.jar" \
    -d "$WORK/classes" \
    "$WORK/gen/os/shinki/R.java" \
    "$HERE/src/os/shinki/LauncherActivity.java" \
    "$HERE/src/os/shinki/MenuAdapter.java"

echo "[4/6] d8 -> classes.dex"
mapfile -t classfiles < <(find "$WORK/classes" -name '*.class')
"$D8" --lib "$PLATLIB/android.jar" --min-api 21 --output "$WORK/dex" "${classfiles[@]}"
cp "$WORK/dex/classes.dex" "$WORK/classes.dex"

echo "[5/6] собираю финальный zip и zipalign"
python3 - "$WORK" <<'PY'
import sys, zipfile
work = sys.argv[1]
src, dst = f"{work}/base.apk", f"{work}/with-dex.apk"
with zipfile.ZipFile(src) as zin, zipfile.ZipFile(dst, "w", zipfile.ZIP_DEFLATED) as zout:
    for item in zin.infolist():
        zout.writestr(item, zin.read(item.filename))
    zout.write(f"{work}/classes.dex", "classes.dex")
PY
"$ZIPALIGN" -f 4 "$WORK/with-dex.apk" "$WORK/aligned.apk"

echo "[6/6] подпись"
if [[ ! -f "$KEY" ]]; then
    keytool -genkeypair -keystore "$KEY" -alias shinki -storepass shinki123 \
        -keypass shinki123 -dname "CN=SHINKI OS" -keyalg RSA -keysize 2048 -validity 10000
fi
"$APKSIGNER" sign --ks "$KEY" --ks-pass pass:shinki123 --key-pass pass:shinki123 \
    --out "$OUT" "$WORK/aligned.apk"
"$APKSIGNER" verify "$OUT"

echo "Готово: $OUT"
ls -lh "$OUT"