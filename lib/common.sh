#!/usr/bin/env bash
# SHINKI OS — общие функции и UI-помощники

# ---------------------------------------------------------------------------
# Настройки
# ---------------------------------------------------------------------------
SHINKI_VERSION="0.4"
SHINKI_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DATA_DIR="$SHINKI_DIR/data"
LIB_DIR="$SHINKI_DIR/lib"

# Хранилище данных SHINKI (живёт в домашней директории пользователя)
STATE_HOME="${SHINKI_STATE_HOME:-$HOME/.shinki}"
NOTES_DIR="$STATE_HOME/notes"
REPORT_FILE="$STATE_HOME/report.txt"
AUTH_FILE="$STATE_HOME/.auth"
TARGETS_FILE="$NOTES_DIR/targets.txt"

# ---------------------------------------------------------------------------
# Цвета
# ---------------------------------------------------------------------------
C_RED=$'\033[0;31m'
C_GREEN=$'\033[0;32m'
C_YELLOW=$'\033[0;33m'
C_BLUE=$'\033[0;34m'
C_MAGENTA=$'\033[0;35m'
C_CYAN=$'\033[0;36m'
C_BOLD=$'\033[1m'
C_DIM=$'\033[2m'
C_RESET=$'\033[0m'

ok()   { printf '%b[+]%b %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn() { printf '%b[!]%b %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
err()  { printf '%b[x]%b %s\n' "$C_RED" "$C_RESET" "$*" >&2; }
info() { printf '%b[*]%b %s\n' "$C_CYAN" "$C_RESET" "$*"; }
hr()   { printf '%b────────────────────────────────────────────%b\n' "$C_DIM" "$C_RESET"; }

# ---------------------------------------------------------------------------
# Инициализация состояния
# ---------------------------------------------------------------------------
init_state() {
    mkdir -p "$NOTES_DIR"
    : > "$TARGETS_FILE"
    : > "$REPORT_FILE"
    chmod 700 "$STATE_HOME" 2>/dev/null || true
}

# ---------------------------------------------------------------------------
# Баннер
# ---------------------------------------------------------------------------
show_banner() {
    printf '%b\n' "$C_MAGENTA"
    cat <<'EOF'
 ███████╗██╗  ██╗██╗███╗   ██╗██╗  ██╗██╗
 ██╔════╝██║  ██║██║████╗  ██║██║ ██╔╝██║
 ███████╗███████║██║██╔██╗ ██║█████╔╝ ██║
 ╚════██║██╔══██║██║██║╚██╗██║██╔═██╗ ██║
 ███████║██║  ██║██║██║ ╚████║██║  ██╗██║
 ╚══════╝╚═╝  ╚═╝╚═╝╚═╝  ╚═══╝╚═╝  ╚═╝╚═╝
                  terminal arsenal
EOF
    printf '%b\n' "$C_RESET"
    printf '%bSHINKI OS v%s%b • основа: Debian/Kali • язык: RU\n' "$C_BOLD" "$SHINKI_VERSION" "$C_RESET"
    hr
}

# ---------------------------------------------------------------------------
# Утилиты UI
# ---------------------------------------------------------------------------
pause() {
    read -r -p "$(printf '%b[Enter]%b — продолжить... ' "$C_DIM" "$C_RESET")" _
}

clear_top() {
    clear
    show_banner
}

# Чтение цели: аргумент или интерактивный ввод (пустое не принимаем)
read_target() {
    local _t="${1:-}"
    while [[ -z "$_t" ]]; do
        read -r -p "Цель (IP/домен/URL): " _t
        [[ -n "$_t" ]] || err "Цель не может быть пустой."
    done
    printf '%s' "$_t"
}

# ---------------------------------------------------------------------------
# Проверка прав root (нужно для Wi-Fi / эксплуатации)
# ---------------------------------------------------------------------------
need_root() {
    if [[ "$(id -u)" -ne 0 ]]; then
        warn "Эта операция требует прав root."
        printf '%b\n' "$C_DIM    Запустите:  sudo shinki  (или sudo -E bash shinki.sh)$C_RESET"
        pause
        return 1
    fi
    return 0
}

# ---------------------------------------------------------------------------
# Инструкция по пользованию тулом
# ---------------------------------------------------------------------------
show_tool_help() {
    local tool="$1" t d e tip
    while IFS='|' read -r t d e tip; do
        [[ "$t" == "$tool" ]] || continue
        printf '%b───── ИНСТРУКЦИЯ ПО ПОЛЬЗОВАНИЮ ─────%b\n' "$C_CYAN" "$C_RESET"
        printf ' %b%s%b — %s\n' "$C_BOLD" "$tool" "$C_RESET" "$d"
        printf ' Пример:  %b%s%b\n' "$C_BOLD" "$e" "$C_RESET"
        [[ -n "$tip" ]] && printf ' Совет:   %s\n' "$tip"
        printf '%b────────────────────────────────────%b\n' "$C_CYAN" "$C_RESET"
        return 0
    done < "$DATA_DIR/tools_help.txt" 2>/dev/null
    return 1
}

# Имя пакета apt для тула (когда бинарник и пакет называются по-разному)
pkg_for() {
    case "$1" in
        theHarvester) echo "theharvester" ;;
        msfconsole|msfvenom) echo "metasploit-framework" ;;
        searchsploit) echo "exploitdb" ;;
        setoolkit) echo "setoolkit" ;;
        wifite) echo "wifite" ;;
        httpx) echo "httpx" ;;
        wpscan) echo "wpscan" ;;
        *) echo "$1" ;;
    esac
}

# ---------------------------------------------------------------------------
# Установка пакета: Termux (pkg), иначе sudo apt / apt
# ---------------------------------------------------------------------------
can_install() {
    command -v pkg >/dev/null 2>&1 || command -v apt-get >/dev/null 2>&1
}

try_install() {
    local pkg="$1"
    if command -v pkg >/dev/null 2>&1; then
        pkg install -y "$pkg" >/dev/null 2>&1
        return $?
    fi
    if command -v apt-get >/dev/null 2>&1; then
        if command -v sudo >/dev/null 2>&1; then
            sudo apt-get install -y "$pkg" >/dev/null 2>&1
            return $?
        fi
        if [[ "$(id -u)" -eq 0 ]]; then
            apt-get install -y "$pkg" >/dev/null 2>&1
            return $?
        fi
    fi
    return 1
}

install_hint() {
    if command -v pkg >/dev/null 2>&1; then
        printf "pkg install %s" "$1"
    elif command -v sudo >/dev/null 2>&1; then
        printf "sudo apt install %s" "$1"
    else
        printf "apt install %s" "$1"
    fi
}

# ---------------------------------------------------------------------------
# Запуск тула: инструкция + автопроверка/установка
# ---------------------------------------------------------------------------
run_tool() {
    local tool="$1"; shift
    if ! command -v "$tool" >/dev/null 2>&1; then
        err "Тул не найден: $tool"
        show_tool_help "$tool"
        local pkg; pkg="$(pkg_for "$tool")"
        if can_install; then
            read -r -p "Установить (${pkg})? [y/N]: " ans
            if [[ "$ans" =~ ^[YyДд]$ ]]; then
                if try_install "$pkg"; then
                    ok "Установлено: $pkg"
                else
                    err "Автоустановка не удалась. Вручную: $(install_hint "$pkg")"
                    pause
                    return 1
                fi
            else
                printf '%b    Вручную:  %s%b\n' "$C_DIM" "$(install_hint "$pkg")" "$C_RESET"
                pause
                return 1
            fi
        else
            printf '%b    Установить вручную:  %b%s%b\n' "$C_DIM" "$C_CYAN" "$(install_hint "$pkg")" "$C_RESET"
            pause
            return 1
        fi
    fi
    show_tool_help "$tool"
    ok "Запуск: $tool $*"
    hr
    "$tool" "$@"
    local rc=$?
    hr
    if (( rc != 0 )); then
        warn "Тул завершился с кодом $rc"
    fi
    pause
    return $rc
}

# Читаемый размер в байтах -> "1.2 GB"
human_size() {
    local b=$1
    if (( b >= 1073741824 )); then awk 'BEGIN{printf "%.1f GB", '"$b"'/1073741824}'
    elif (( b >= 1048576 )); then awk 'BEGIN{printf "%.0f MB", '"$b"'/1048576}'
    elif (( b >= 1024 )); then awk 'BEGIN{printf "%.0f KB", '"$b"'/1024}'
    else printf '%s B' "$b"; fi
}

# ---------------------------------------------------------------------------
# Запись в отчёт
# ---------------------------------------------------------------------------
log_report() {
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M')" "$*" >> "$REPORT_FILE"
}