#!/usr/bin/env bash
# ===========================================================================
#  SHINKI OS — terminal arsenal
#  v0.4  •  основа: Debian/Kali-тулы  •  язык: RU
# ===========================================================================

SHINKI_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SHINKI_ROOT/lib/common.sh"
source "$SHINKI_ROOT/lib/menus.sh"
source "$SHINKI_ROOT/lib/ai.sh"

# ---------------------------------------------------------------------------
# Запуск "одной командой": bash shinki.sh "расшифровать хеш abc…"
# Используется лаунчером Android/Windows: пропускает меню, сразу парсит фразу
# ---------------------------------------------------------------------------
if (( $# > 0 )); then
    init_state
    clear
    show_banner
    parse_cmd "$*"
    clear
    exit 0
fi

# ---------------------------------------------------------------------------
# Авторизация
# ---------------------------------------------------------------------------
hash_pass() { printf '%s' "$1" | sha256sum | awk '{print $1}'; }

do_auth() {
    init_state

    # Первый запуск: устанавливаем пароль
    if [[ ! -f "$AUTH_FILE" ]]; then
        clear
        show_banner
        info "Первый запуск — задайте пароль для входа в SHINKI OS."
        while true; do
            read -r -s -p "Новый пароль: " p1; printf '\n'
            read -r -s -p "Повторите пароль: " p2; printf '\n'
            if [[ -z "$p1" ]]; then
                err "Пароль не может быть пустым."
            elif [[ "$p1" == "$p2" ]]; then
                hash_pass "$p1" > "$AUTH_FILE"
                chmod 600 "$AUTH_FILE"
                ok "Пароль установлен."
                return 0
            else
                err "Пароли не совпадают. Попробуйте ещё раз."
            fi
        done
    fi

    # Проверка пароля
    local attempts=3
    while (( attempts > 0 )); do
        read -r -s -p "Пароль: " p; printf '\n'
        if [[ "$(hash_pass "$p")" == "$(cat "$AUTH_FILE")" ]]; then
            ok "Доступ разрешён."
            return 0
        fi
        (( attempts-- ))
        (( attempts > 0 )) && err "Неверный пароль. Осталось попыток: $attempts"
    done
    err "Доступ запрещён."
    exit 1
}

# ---------------------------------------------------------------------------
# Главное меню
# ---------------------------------------------------------------------------
main_menu() {
    while true; do
        clear_top
        printf ' %bГЛАВНОЕ МЕНЮ%b\n' "$C_BOLD" "$C_RESET"
        hr
        printf ' 1)  Разведка\n'
        printf ' 2)  Веб-тесты\n'
        printf ' 3)  Пароли и хеши\n'
        printf ' 4)  Wi-Fi\n'
        printf ' 5)  Эксплуатация\n'
        printf ' 6)  Заметки/отчёт\n'
        printf ' 7)  Проверить инструменты\n'
        printf ' 8)  Каталог инструментов (все Kali)\n'
        printf ' 9)  Сбросить авторизацию\n'
        printf '10)  Русский ввод (EN/RU) — если не печатается кириллица\n'
        printf '11)  AI-ХАКЕР (советник) — задача словами → готовая команда\n'
        hr
        printf ' 0)  Выход\n'
        printf ' Команда словами (EN/RU): "crack hash <hash>", "scan site <url>", "help"\n'
        hr
        read -r -p "Выбор: " c || break
        case "$c" in
            1) menu_recon ;;
            2) menu_web ;;
            3) menu_pass ;;
            4) menu_wifi ;;
            5) menu_exploit ;;
            6) menu_notes ;;
            7) menu_checks ;;
            8) menu_catalog ;;
            9) reset_auth ;;
            10) fix_russian ;;
            11) ai_hacker ;;
            0) clear; info "Выход из SHINKI OS. Приятного дня!"; exit 0 ;;
            *)
                if [[ "$c" =~ ^[0-9]+$ ]]; then
                    warn "Неизвестный пункт: $c"
                else
                    parse_cmd "$c"
                fi
                ;;
        esac
    done
}

# ---------------------------------------------------------------------------
# Точка входа
# ---------------------------------------------------------------------------
[[ $- != *i* ]] && trap 'echo; exit 130' INT HUP     # аккуратный выход
do_auth
main_menu