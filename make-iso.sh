#!/usr/bin/env bash
# ===========================================================================
#  SHINKI OS — сборка самостоятельного загрузочного ISO
#
#  Результат:  shinki-os.iso — грузится в VirtualBox/VMware/USB и сразу
#  показывает SHINKI OS (автозапуск при входе пользователя kali).
#
#  Требования:
#    • Kali Linux (или Debian) x86_64
#    • права root, интернет, место на диске (~10 ГБ)
#    • время: 30–60 минут (качается и собирается базовый образ)
#
#  Запуск:
#    sudo ./make-iso.sh
# ===========================================================================
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD="$ROOT/iso-build"
REPO_URL="https://github.com/Chr0mat1x/shinki-os.git"
C_RED=$'\033[0;31m'; C_GREEN=$'\033[0;32m'; C_YELLOW=$'\033[0;33m'; C_RESET=$'\033[0m'
ok()  { printf '%b[+]%b %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn(){ printf '%b[!]%b %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
err() { printf '%b[x]%b %s\n' "$C_RED" "$C_RESET" "$*" >&2; }

[[ "$(id -u)" -eq 0 ]] || { err "Нужны права root:  sudo $0"; exit 1; }

echo "SHINKI OS — сборка ISO"
check_space() {
    local free; free="$(df -BG "$ROOT" | awk 'NR==2{print $4}' | tr -d 'G')"
    if (( free < 10 )); then
        warn "Свободно всего ~${free}ГБ, рекомендуют ≥10ГБ."
        read -r -p "Продолжить всё равно? [y/N]: " ans
        [[ "$ans" =~ ^[YyДд]$ ]] || exit 1
    fi
}
check_space

apt-get update
apt-get install -y live-build debootstrap

rm -rf "$BUILD"
mkdir -p "$BUILD"
cd "$BUILD"

# ---------------------------------------------------------------- конфигурация
lb config \
    --distribution kali-rolling \
    --architectures amd64 \
    --archive-areas "main contrib non-free non-free-firmware" \
    --binary-images iso-hybrid \
    --linux-flavours amd64 \
    --bootappend-live "boot=live components quiet splash username=kali hostname=shinki locales=ru_RU.UTF-8 keyboard-layouts=us,ru persistence" \
    --debootstrap-options "--variant=minbase"

# Пакеты, которые будут в ОС
cat > config/package-lists/shinki.list.chroot <<PKG
kali-linux-headless
git
firmware-linux
PKG

# Хук: ставим SHINKI OS и включаем автозапуск для пользователя kali
mkdir -p config/hooks/normal
cat > config/hooks/normal/shinki.hook.chroot <<'HOOK'
#!/bin/bash
set -e
git clone --depth 1 "$(cat /tmp/shinki_repo_url 2>/dev/null || echo https://github.com/Chr0mat1x/shinki-os.git)" /opt/shinki-os
chmod +x /opt/shinki-os/*.sh /opt/shinki-os/lib/*.py
ln -sf /opt/shinki-os/shinki.sh /usr/local/bin/shinki

for rc in /home/kali/.bashrc /home/kali/.zshrc; do
    [ -f "$rc" ] || continue
    grep -q "SHINKI OS (osify)" "$rc" || cat >> "$rc" <<'RCSH'
# >>> SHINKI OS >>>
if [[ $- == *i* && -z "$SHINKI_NO" && -x /usr/local/bin/shinki ]]; then
    bash /usr/local/bin/shinki
fi
# <<< SHINKI OS <<<
RCSH
done
HOOK
chmod +x config/hooks/normal/shinki.hook.chroot

# ---------------------------------------------------------------- сборка
ok "Сборка ISO... это займёт 30–60 минут."
lb build 2>&1 | tee "$ROOT/iso-build.log"

# ---------------------------------------------------------------- результат
local_iso="$(ls live-image-*.hybrid.iso 2>/dev/null | head -1 || true)"
if [[ -n "$local_iso" ]]; then
    mv "$local_iso" "$ROOT/shinki-os.iso"
    ls -lh "$ROOT/shinki-os.iso"
    ok "Готово! Образ: $ROOT/shinki-os.iso"
    echo "  1) VirtualBox  → Новая машина → Linux/Debian (64-bit)"
    echo "  2) Подключите shinki-os.iso как оптический диск"
    echo "  3) Загрузитесь, логин: kali / kali, дальше SHINKI OS сама"
else
    err "ISO не собран. Смотрите лог: $ROOT/iso-build.log"
    exit 1
fi