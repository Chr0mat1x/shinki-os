#!/usr/bin/env bash
# ===========================================================================
#  SHINKI OS — осификация
#  Превращает установленный Debian/Kali в самостоятельную SHINKI OS:
#   • проект копируется в /opt/shinki-os
#   • команда `shinki` доступна отовсюду
#   • hostname меняется на `shinki`
#   • заставка SHINKI в /etc/motd
#   • SHINKI автоматически запускается при входе пользователя
#
#  Usage:
#     sudo ./osify.sh               применить
#     sudo ./osify.sh --dry-run     показать план, ничего не менять
#     sudo ./osify.sh --undo        откатить
#     sudo ./osify.sh --user NAME   автозапуск для пользователя NAME (по умолч. SUDO_USER)
# ===========================================================================
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OPT="/opt/shinki-os"
BIN="/usr/local/bin/shinki"
STATE="/var/lib/shinki-os"
MARK_START="# >>> SHINKI OS (osify) >>>"
MARK_END="# <<< SHINKI OS (osify) <<<"
C_RED=$'\033[0;31m'; C_GREEN=$'\033[0;32m'; C_YELLOW=$'\033[0;33m'; C_CYAN=$'\033[0;36m'; C_RESET=$'\033[0m'

ok()  { printf '%b[+]%b %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn(){ printf '%b[!]%b %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
err() { printf '%b[x]%b %s\n' "$C_RED" "$C_RESET" "$*" >&2; }

ACTION="apply"
TARGET_USER="${SHINKI_USER:-${SUDO_USER:-}}"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --undo) ACTION="undo" ;;
        --dry-run) ACTION="dry" ;;
        --user) TARGET_USER="$2"; shift ;;
        *) err "Неизвестный флаг: $1"; exit 1 ;;
    esac
    shift
done

require_root() {
    [[ "$(id -u)" -eq 0 ]] || { err "Нужны права root:  sudo $0 $*"; exit 1; }
}

target_home() {
    getent passwd "$1" | cut -d: -f6
}

# ---------------------------------------------------------------------------
print_plan() {
    echo "  copy  $ROOT/ -> $OPT/"
    echo "  link  $BIN -> $OPT/shinki.sh"
    echo "  host  hostname=shinki (/etc/hostname)"
    echo "  motd  splash SHINKI -> /etc/motd (бэкап в $STATE/)"
    echo "  rc    autostart SHINKI для $TARGET_USER (~/.bashrc / .zshrc)"
}

do_apply() {
    require_root
    [[ -n "$TARGET_USER" ]] || TARGET_USER="root"
    local home; home="$(target_home "$TARGET_USER")"
    [[ -n "$home" ]] || { err "Пользователь $TARGET_USER не найден"; exit 1; }

    mkdir -p "$STATE"
    : > "$STATE/applied"

    # 1) проект в /opt
    mkdir -p "$OPT"
    cp -r "$ROOT"/. "$OPT"/
    chmod +x "$OPT"/shinki.sh "$OPT"/install.sh "$OPT"/osify.sh "$OPT"/lib/hash_id.py
    ok "Проект установлен: $OPT"

    # 2) команда shinki
    ln -sf "$OPT/shinki.sh" "$BIN"
    ok "Команда: shinki"

    # 3) hostname
    if [[ "$(cat /etc/hostname 2>/dev/null || echo host)" != "shinki" ]]; then
        cp /etc/hostname "$STATE/hostname.bak" 2>/dev/null || true
        printf 'shinki\n' > /etc/hostname
        hostnamectl set-hostname shinki 2>/dev/null && ok "hostname -> shinki" || warn "hostname установлен, но hostnamectl недоступен"
    else
        ok "hostname уже shinki"
    fi

    # 4) заставка в motd
    if ! grep -q "SHINKI OS" /etc/motd 2>/dev/null; then
        cp /etc/motd "$STATE/motd.bak" 2>/dev/null || true
        { cat <<'EOF'

     ███████╗██╗  ██╗██╗███╗   ██╗██╗  ██╗██╗  ╔═══╗
     ██╔════╝██║  ██║██║████╗  ██║██║ ██╔╝██║  ╚╗═╗
     ███████╗███████║██║██╔██╗ ██║█████╔╝ ██║  ╚═╝║
     ╚════██║██╔══██║██║██║╚██╗██║██╔═██╗ ██║  ╗═╝║
     ███████║██║  ██║██║██║ ╚████║██║  ██╗██║  ╝═╝║
     ╚══════╝╚═╝  ╚═╝╚═╝╚═╝  ╚═══╝╚═╝  ╚═╝╚═╝  ╚═══╝

        SHINKI OS — terminal arsenal (Debian/Kali)
EOF
        } > /etc/motd
        ok "Заставка добавлена в /etc/motd"
    else
        ok "Заставка уже есть"
    fi

    # 5) автозапуск при входе пользователя
    local rcfile
    case "${SHELL##*/}" in
        zsh) rcfile="$home/.zshrc" ;;
        *)   rcfile="$home/.bashrc" ;;
    esac
    touch "$rcfile"
    if grep -q "$MARK_START" "$rcfile"; then
        ok "Автозапуск уже настроен в $rcfile"
    else
        { printf '\n%s\n' "$MARK_START"
          printf 'alias shinki="bash /usr/local/bin/shinki"\n'
          printf 'if [[ $- == *i* && -z "$SHINKI_NO" && -x /usr/local/bin/shinki ]]; then\n'
          printf '    bash /usr/local/bin/shinki\n'
          printf 'fi\n'
          printf '%s\n' "$MARK_END"
        } >> "$rcfile"
        ok "Автозапуск SHINKI добавлен в $rcfile (выход из меню вернёт в shell)"
    fi

    printf '%s' "$TARGET_USER" > "$STATE/user"
    ok "Готово. Перезалогиньтесь, чтобы SHINKI OS встретила вас при входе."
    warn "Обойти автозапуск:  SHINKI_NO=1 bash"
}

do_undo() {
    require_root
    [[ -f "$STATE/applied" ]] || { warn "SHINKI OS не была применена (нет $STATE/applied)."; }

    local user
    user="$(cat "$STATE/user" 2>/dev/null || echo root)"
    local home; home="$(target_home "$user")"

    for rcfile in "$home/.bashrc" "$home/.zshrc"; do
        [[ -f "$rcfile" ]] || continue
        sed -i "/^$MARK_START\$/,/^$MARK_END\$/d" "$rcfile" 2>/dev/null && ok "Автозапуск убран из $rcfile"
    done

    if [[ -f "$STATE/hostname.bak" ]]; then
        cp "$STATE/hostname.bak" /etc/hostname
        hostnamectl set-hostname "$(cat /etc/hostname)" 2>/dev/null || true
        ok "hostname восстановлен"
    fi
    if [[ -f "$STATE/motd.bak" ]]; then
        cp "$STATE/motd.bak" /etc/motd
        ok "/etc/motd восстановлен"
    fi

    rm -f "$BIN" && ok "Команда shinki убрана"
    rm -rf "$STATE" && ok "Состояние очищено (проект в $OPT оставлен)"
    ok "Откат завершён."
}

# ---------------------------------------------------------------------------
case "$ACTION" in
    dry)  echo "План осификации:"; print_plan ;;
    undo) do_undo ;;
    apply) do_apply ;;
esac