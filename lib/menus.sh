#!/usr/bin/env bash
# SHINKI OS — подменю разделов

# ===========================================================================
# 1. РАЗВЕДКА
# ===========================================================================
menu_recon() {
    while true; do
        clear_top
        printf ' МЕНЮ -> %bРАЗВЕДКА%b\n' "$C_GREEN" "$C_RESET"
        hr
        printf ' 1)  ping           — проверка доступности\n'
        printf ' 2)  whois          — регистрационные данные домена\n'
        printf ' 3)  dig            — DNS-записи\n'
        printf ' 4)  host / dnsrecon— разведка DNS\n'
        printf ' 5)  traceroute     — маршрут до цели\n'
        printf ' 6)  nmap -sV       — быстрый скан с версиями\n'
        printf ' 7)  nmap -A        — агрессивный скан (ОС+версии)\n'
        printf ' 8)  nmap -p-       — скан всех портов\n'
        printf ' 9)  whatweb        — определение веб-стека\n'
        printf ' 10) theHarvester   — сбор e-mail/поддоменов\n'
        hr
        printf ' 0)  Назад\n'
        read -r -p "Выбор: " c || break
        case "$c" in
            1) t=$(read_target); run_tool ping -c 4 "$t" ;;
            2) t=$(read_target); run_tool whois "$t" ;;
            3) d=$(read_target); run_tool dig any "$d" ;;
            4)
                d=$(read_target)
                if command -v dnsrecon >/dev/null 2>&1; then run_tool dnsrecon -d "$d"
                else run_tool host "$d"; fi ;;
            5) t=$(read_target); run_tool traceroute -m 20 "$t" ;;
            6) t=$(read_target); run_tool nmap -sV "$t" ;;
            7) t=$(read_target); run_tool nmap -A "$t" ;;
            8) t=$(read_target); run_tool nmap -p- "$t" ;;
            9) t=$(read_target); run_tool whatweb "$t" ;;
            10) d=$(read_target); run_tool theHarvester -d "$d" -b all ;;
            0) return ;;
            *) warn "Неизвестный пункт" ;;
        esac
        [[ "$c" != "0" ]] && log_report "[recon] ${c}"
    done
}

# ===========================================================================
# 2. ВЕБ-ТЕСТЫ
# ===========================================================================
menu_web() {
    while true; do
        clear_top
        printf ' МЕНЮ -> %bВЕБ-ТЕСТЫ%b\n' "$C_GREEN" "$C_RESET"
        hr
        printf ' 1)  curl          — быстрая проверка заголовков\n'
        printf ' 2)  httpx         — информация об HTTP-сервисах\n'
        printf ' 3)  nikto         — скан уязвимостей сервера\n'
        printf ' 4)  gobuster/dirb — перебор директорий\n'
        printf ' 5)  sqlmap        — тест на SQL-инъекции\n'
        printf ' 6)  wpscan        — аудит WordPress\n'
        printf ' 7)  nuclei        — шаблонный скан\n'
        printf ' 8)  nmap http     — NSE-скрипты для HTTP\n'
        hr
        printf ' 0)  Назад\n'
        read -r -p "Выбор: " c || break
        case "$c" in
            1) u=$(read_target); run_tool curl -I "$u" ;;
            2) u=$(read_target); run_tool httpx -u "$u" ;;
            3) u=$(read_target); run_tool nikto -h "$u" ;;
            4)
                u=$(read_target)
                if command -v gobuster >/dev/null 2>&1; then
                    run_tool gobuster dir -u "$u" -w /usr/share/wordlists/dirbuster/directory-list-2.3-medium.txt
                else
                    run_tool dirb "$u"
                fi ;;
            5) u=$(read_target); run_tool sqlmap -u "$u" --batch ;;
            6) u=$(read_target); run_tool wpscan --url "$u" ;;
            7) u=$(read_target); run_tool nuclei -u "$u" ;;
            8) t=$(read_target); run_tool nmap -p 80,443 --script=http-enum,http-headers "$t" ;;
            0) return ;;
            *) warn "Неизвестный пункт" ;;
        esac
        [[ "$c" != "0" ]] && log_report "[web] ${c}"
    done
}

# ===========================================================================
# 3. ПАРОЛИ И ХЕШИ
# ===========================================================================

# Генератор словарей (crunch) с защитой от "съедания диска"
wizard_crunch() {
    printf '%b───── ГЕНЕРАТОР СЛОВАРЕЙ (crunch) ─────%b\n' "$C_CYAN" "$C_RESET"
    printf ' Что это: создаёт файл со ВСЕМИ паролями из выбранных символов.\n'
    printf ' Пример:  4 6 abc      → пароли длиной от 4 до 6 из букв a,b,c\n'
    printf ' Тест:    4 4 abc      → 81 строка, почти мгновенно\n'
    printf ' Для чего: потом словарь отдаёте в hashcat / john / hydra.\n'
    printf '%b ВАЖНО:  каждый плюс к длине/символам = x26 объёма.%b\n' "$C_BOLD" "$C_RESET"
    printf '         Бездумный запуск жрёт ТЕРАБАЙТЫ и часы — ниже стоит лимит.\n'
    hr
    read -r -p "Длина пароля, от [4]: " mn; mn="${mn:-4}"
    read -r -p "Длина пароля, до [6]: " mx; mx="${mx:-6}"
    [[ "$mn" =~ ^[0-9]+$ ]] || mn=4
    [[ "$mx" =~ ^[0-9]+$ ]] || mx=6
    [[ "$mn" -gt "$mx" ]] && mx=$mn
    (( mx > 8 )) && warn "Свыше 8 символов — генерация займёт часы/дни. Готовьтесь к Ctrl+C."
    read -r -p "Набор символов (abc123 / спец+заглавные): " cs
    cs="${cs:-abcdefghijklmnopqrstuvwxyz}"
    read -r -p "Файл вывода [${HOME}/shinki_words.txt]: " out
    out="${out:-$HOME/shinki_words.txt}"
    local lines="?" size="?" big=0
    if command -v python3 >/dev/null 2>&1; then
        read -r lines size < <(python3 - "$mn" "$mx" "$cs" <<'PY'
import sys
mn, mx, cs = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]
n = len(set(cs))
if n == 0:
    print(0, 0)
else:
    lines = sum(n ** k for k in range(mn, mx + 1))
    size = sum((k + 1) * (n ** k) for k in range(mn, mx + 1))  # +1 байт на перевод строки
    print(lines, size)
PY
)
        [[ "$lines" =~ ^[0-9]+$ ]] && [[ "$size" =~ ^[0-9]+$ ]] \
            && printf ' Оценка: %s строк · размер ~ %s → файл %s\n' "$lines" "$(human_size "$size")" "$out"
        [[ "$size" =~ ^[0-9]+$ ]] && (( size > 314572800 )) && big=1
        [[ "$lines" =~ ^[0-9]+$ ]] && (( lines > 20000000 )) && big=1
    fi
    if (( big )); then
        warn "Генерация ОЧЕНЬ БОЛЬШАЯ: заполнит диск и займёт часы."
        read -r -p "Всё равно запустить? [y/N]: " go
        go="${go:-n}"
    else
        read -r -p "Запустить crunch? [y/N]: " go
        go="${go:-n}"
    fi
    if [[ "$go" =~ ^[YyДд]$ ]]; then
        run_tool crunch "$mn" "$mx" "$cs" -o "$out"
    else
        info "Отменено. Совет: длина 4–6, набор по-меньше. Запустить 4 4 abc просто ради теста."
        pause
    fi
}

menu_pass() {
    while true; do
        clear_top
        printf ' МЕНЮ -> %bПАРОЛИ И ХЕШИ%b\n' "$C_GREEN" "$C_RESET"
        hr
        printf ' 1)  hash-analyze   — попытка определить тип хеша\n'
        printf ' 2)  hashcat        — взлом хеша на GPU (маска/словарь)\n'
        printf ' 3)  john           — взлом хеша (автоопределение)\n'
        printf ' 4)  hydra          — перебор на логин-форме/SSH\n'
        printf ' 5)  crunch         — генерация словаря\n'
        printf ' 6)  cewl           — словарь из сайта цели\n'
        printf ' 7)  rockyou        — путь к стандартному словарю\n'
        printf ' 8)  zip2john       — хеш из защищённого архива\n'
        hr
        printf ' 0)  Назад\n'
        read -r -p "Выбор: " c || break
        case "$c" in
            1)
                read -r -p "Хеш/файл: " h
                python3 "$LIB_DIR/hash_id.py" "$h" 2>/dev/null || warn "Нужен python3 + файл lib/hash_id.py"
                pause ;;
            2)
                read -r -p "Файл с хешами: " hf
                read -r -p "Wordlist (Enter = rockyou): " wl
                wl="${wl:-/usr/share/wordlists/rockyou.txt.gz}"
                run_tool hashcat -m 0 -a 0 "$hf" "$wl" ;;
            3)
                read -r -p "Файл с хешем: " hf
                run_tool john "$hf" ;;
            4)
                t=$(read_target)
                read -r -p "Сервис (ssh/ftp/http-post-form): " svc
                read -r -p "Пользователь: " user
                read -r -p "Wordlist: " wl
                wl="${wl:-/usr/share/wordlists/rockyou.txt}"
                run_tool hydra -l "$user" -P "$wl" "$t" "$svc" ;;
            5)
                wizard_crunch ;;
            6)
                u=$(read_target)
                read -r -p "Мин. длина слова: " l; l="${l:-4}"
                run_tool cewl -m "$l" "$u" ;;
            7)
                if [[ -f /usr/share/wordlists/rockyou.txt ]]; then
                    info "rockyou есть: /usr/share/wordlists/rockyou.txt"
                elif [[ -f /usr/share/wordlists/rockyou.txt.gz ]]; then
                    warn "rockyou сжат. Распаковать:  sudo gunzip /usr/share/wordlists/rockyou.txt.gz"
                else
                    warn "rockyou не найден. Установка: sudo apt install wordlists"
                fi
                pause ;;
            8)
                read -r -p "Путь к .zip: " zf
                run_tool zip2john "$zf" ;;
            0) return ;;
            *) warn "Неизвестный пункт" ;;
        esac
        [[ "$c" != "0" ]] && log_report "[pass] ${c}"
    done
}

# ===========================================================================
# 4. WIFI  (требует прав root)
# ===========================================================================
menu_wifi() {
    while true; do
        clear_top
        printf ' МЕНЮ -> %bWIFI%b\n' "$C_GREEN" "$C_RESET"
        hr
        printf '%bТолько для сетей, к которым у вас есть разрешение!%b\n' "$C_YELLOW" "$C_RESET"
        hr
        printf ' 1)  iwconfig / iwlist — список интерфейсов\n'
        printf ' 2)  airmon-ng start   — включить режим монитора\n'
        printf ' 3)  airodump-ng       — захват сетей поблизости\n'
        printf ' 4)  airodump-ng -w    — захват на конкретный канал\n'
        printf ' 5)  aireplay-ng       — деаутентификация клиента\n'
        printf ' 6)  aircrack-ng       — взлом WPA/WEP из .cap\n'
        printf ' 7)  wifite            — авто-взлом в один запуск\n'
        printf ' 8)  airmon-ng stop    — выключить режим монитора\n'
        hr
        printf ' 0)  Назад\n'
        read -r -p "Выбор: " c || break
        case "$c" in
            1) run_tool iwconfig ;;
            2) need_root || continue; read -r -p "Интерфейс (напр. wlan0): " iface; run_tool airmon-ng start "$iface" ;;
            3) need_root || continue; run_tool airodump-ng --band abg wlan0mon ;;
            4)
                need_root || continue
                read -r -p "Интерфейс (напр. wlan0mon): " iface
                read -r -p "Канал: " chan
                read -r -p "Имя файла захвата: " f
                run_tool airodump-ng -c "$chan" -w "$f" "$iface" ;;
            5)
                need_root || continue
                read -r -p "Интерфейс: " iface
                read -r -p "BSSID цели: " bssid
                read -r -p "Клиент (или broadcast): " st
                st="${st:-FF:FF:FF:FF:FF:FF}"
                run_tool aireplay-ng -0 3 -a "$bssid" -c "$st" "$iface" ;;
            6)
                need_root || continue
                read -r -p "Путь к .cap: " cap
                read -r -p "Wordlist: " wl
                wl="${wl:-/usr/share/wordlists/rockyou.txt}"
                run_tool aircrack-ng -w "$wl" "$cap" ;;
            7) need_root || continue; run_tool wifite ;;
            8) need_root || continue; read -r -p "Интерфейс: " iface; run_tool airmon-ng stop "$iface" ;;
            0) return ;;
            *) warn "Неизвестный пункт" ;;
        esac
        [[ "$c" != "0" ]] && log_report "[wifi] ${c}"
    done
}

# ===========================================================================
# 5. ЭКСПЛУАТАЦИЯ
# ===========================================================================
menu_exploit() {
    while true; do
        clear_top
        printf ' МЕНЮ -> %bЭКСПЛУАТАЦИЯ%b\n' "$C_GREEN" "$C_RESET"
        hr
        printf '%bТолько в рамках авторизованных тестов!%b\n' "$C_YELLOW" "$C_RESET"
        hr
        printf ' 1)  searchsploit  — поиск готовых эксплойтов\n'
        printf ' 2)  msfconsole    — запуск Metasploit\n'
        printf ' 3)  msfvenom      — генерация payload\n'
        printf ' 4)  setoolkit     — Social Engineering Toolkit\n'
        printf ' 5)  metasploit aux — вспомогательные модули\n'
        hr
        printf ' 0)  Назад\n'
        read -r -p "Выбор: " c || break
        case "$c" in
            1) read -r -p "Запрос (напр. apache 2.4.49): " q; run_tool searchsploit "$q" ;;
            2) need_root || continue; run_tool msfconsole ;;
            3)
                read -r -p "Платформа (windows/linux): " w; w="${w:-linux}"
                read -r -p "Архитектура (x64/x86): " a; a="${a:-x64}"
                read -r -p "LHOST: " lh; lh="${lh:-127.0.0.1}"
                read -r -p "LPORT: " lp; lp="${lp:-4444}"
                run_tool msfvenom -p "${w}/${a}/meterpreter/reverse_tcp" LHOST="$lh" LPORT="$lp" -f exe -o "/tmp/payload_${w}_${a}.exe" ;;
            4) need_root || continue; run_tool setoolkit ;;
            5) need_root || continue; run_tool msfconsole -q -x "show auxiliary" ;;
            0) return ;;
            *) warn "Неизвестный пункт" ;;
        esac
        [[ "$c" != "0" ]] && log_report "[exploit] ${c}"
    done
}

# ===========================================================================
# 6. ЗАМЕТКИ / ОТЧЁТ
# ===========================================================================
menu_notes() {
    while true; do
        clear_top
        printf ' МЕНЮ -> %bЗАМЕТКИ / ОТЧЁТ%b\n' "$C_GREEN" "$C_RESET"
        hr
        printf ' 1)  Список целей\n'
        printf ' 2)  Добавить цель\n'
        printf ' 3)  Новая заметка\n'
        printf ' 4)  Смотреть заметки\n'
        printf ' 5)  Редактировать отчёт\n'
        printf ' 6)  Смотреть отчёт\n'
        hr
        printf ' 0)  Назад\n'
        read -r -p "Выбор: " c || break
        case "$c" in
            1)
                if [[ -s "$TARGETS_FILE" ]]; then cat -n "$TARGETS_FILE";
                else warn "Целей пока нет"; fi
                pause ;;
            2)
                read -r -p "Цель: " t
                printf '%s\n' "$t" >> "$TARGETS_FILE"
                ok "Цель добавлена: $t" ;;
            3)
                read -r -p "Имя заметки (без пробелов): " n
                n="${n:-note_$(date +%H%M%S)}"
                f="$NOTES_DIR/$n.txt"
                printf '%s\n' "# $n — $(date '+%Y-%m-%d %H:%M')" > "$f"
                ${EDITOR:-nano} "$f"
                ok "Заметка создана: $f" ;;
            4)
                echo "--- Заметки в $NOTES_DIR ---"
                for f in "$NOTES_DIR"/*.txt; do
                    [[ -f "$f" ]] && echo "  $(basename "$f")  [$(wc -l < "$f") строк]"
                done
                read -r -p "Открыть какую (Enter = пропустить)? " n
                [[ -n "$n" ]] && [[ -f "$NOTES_DIR/$n.txt" ]] && ${EDITOR:-nano} "$NOTES_DIR/$n.txt" ;;
            5) ${EDITOR:-nano} "$REPORT_FILE" ;;
            6)
                if [[ -s "$REPORT_FILE" ]]; then cat "$REPORT_FILE"; else warn "Отчёт пуст"; fi
                pause ;;
            0) return ;;
            *) warn "Неизвестный пункт" ;;
        esac
    done
}

# ===========================================================================
# 7. ПРОВЕРКА ИНСТРУМЕНТОВ
# ===========================================================================
KEY_TOOLS=(nmap whois dig host traceroute curl whatweb nikto sqlmap gobuster dirb wpscan nuclei hydra john hashcat crunch cewl aircrack-ng airmon-ng airodump-ng msfconsole searchsploit msfvenom setoolkit wifite iwconfig httpx dnsrecon theHarvester)

menu_checks() {
    clear_top
    printf ' МЕНЮ -> %bПРОВЕРКА ИНСТРУМЕНТОВ%b\n' "$C_GREEN" "$C_RESET"
    hr
    printf '%b  УСТАНОВЛЕНО    ИНСТРУМЕНТ%b\n' "$C_DIM" "$C_RESET"
    local present=0 missing=0 t
    for t in "${KEY_TOOLS[@]}"; do
        if command -v "$t" >/dev/null 2>&1; then
            printf ' [%b✓%b] %-20s\n' "$C_GREEN" "$C_RESET" "$t"
            ((present++))
        else
            printf ' [%bx%b] %-20s\n' "$C_RED" "$C_RESET" "$t"
            ((missing++))
        fi
    done
    hr
    printf ' Установлено: %b%d%b   Отсутствует: %b%d%b\n' "$C_GREEN" "$present" "$C_RESET" "$C_RED" "$missing" "$C_RESET"
    if (( missing > 0 )); then
        printf '%bГрупповая установка отсутствующих:  sudo apt update && sudo apt install -y kali-linux-headless%b\n' "$C_DIM" "$C_RESET"
    fi
    pause
}

# ===========================================================================
# 8. КАТАЛОГ ИНСТРУМЕНТОВ
# ===========================================================================
menu_catalog() {
    local catfile="$DATA_DIR/catalog.txt"
    if [[ ! -f "$catfile" ]]; then
        err "Каталог не найден: $catfile"
        pause
        return
    fi
    while true; do
        clear_top
        printf ' МЕНЮ -> %bКАТАЛОГ ИНСТРУМЕНТОВ%b (все Kali)\n' "$C_GREEN" "$C_RESET"
        hr
        local cats
        cats=$(cut -d'|' -f1 "$catfile" | sort -u)
        local i=1
        declare -A __cat_map
        while IFS= read -r ct; do
            [[ -z "$ct" ]] && continue
            printf ' %d)  %s\n' "$i" "$ct"
            __cat_map[$i]="$ct"
            ((i++))
        done <<< "$cats"
        hr
        printf ' 0)  Назад\n'
        read -r -p "Выбор категории: " c || break
        if [[ "$c" == "0" ]]; then return; fi
        local sel="${__cat_map[$c]:-}"
        if [[ -z "$sel" ]]; then warn "Неизвестный пункт"; continue; fi
        clear_top
        printf ' КАТЕГОРИЯ: %b%s%b\n' "$C_CYAN" "$sel" "$C_RESET"
        hr
        local tool desc marker
        while IFS='|' read -r _cat tool desc; do
            [[ "$_cat" == "$sel" ]] || continue
            if command -v "$tool" >/dev/null 2>&1; then
                marker="[${C_GREEN}✓${C_RESET}]"
            else
                marker="[${C_RED}x${C_RESET}]"
            fi
            printf ' %s  %-18s%b %s\n' "$marker" "$tool" "$C_DIM" "$desc"
        done < "$catfile"
        hr
        pause
    done
}

# ===========================================================================
# КОМАНДЫ СЛОВАМИ — интерпретатор запросов
# ===========================================================================
# Достаёт из фразы цель (IP / домен / URL), если она там есть
extract_target() {
    local x="$1" t
    t="$(printf '%s' "$x" | grep -oE 'https?://[^[:space:]]+' | head -1)"
    [[ -n "$t" ]] && { printf '%s' "$t"; return; }
    t="$(printf '%s' "$x" | grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' | head -1)"
    [[ -n "$t" ]] && { printf '%s' "$t"; return; }
    printf '%s' "$x" | grep -oE '[a-z0-9-]+(\.[a-z0-9-]+){1,}' | head -1
}

wizard_recon() {
    local t="$1"
    if [[ -z "$t" ]]; then
        printf ' Сканируем что? IP или домен: '; read -r t
    fi
    [[ -z "$t" ]] && { err "Нет цели."; pause; return; }
    ok "Скан $t (nmap -sV -Pn)..."
    run_tool nmap -sV -Pn "$t"
}

wizard_web() {
    local u="$1"
    if [[ -z "$u" ]]; then
        printf ' URL сайта: '; read -r u
    fi
    [[ -z "$u" ]] && { err "Нет URL."; pause; return; }
    [[ "$u" == http* ]] || u="http://$u"
    run_tool whatweb "$u"
    printf ' Дальше? Проверить SQL-инъекции (sqlmap) [y/N]: '; read -r a
    [[ "$a" =~ ^[YyДд]$ ]] && run_tool sqlmap -u "$u" --batch
    printf ' Скан уязвимостей сервера (nikto) [y/N]: '; read -r a
    [[ "$a" =~ ^[YyДд]$ ]] && run_tool nikto -h "$u"
}

wizard_hash() {
    local h="$1"
    if [[ -z "$h" ]]; then
        printf ' Вставь хеш (строку): '; read -r h
    fi
    [[ -z "$h" ]] && { err "Не введён хеш."; pause; return; }
    info "Определяю тип хеша..."
    python3 "$LIB_DIR/hash_id.py" "$h"
    printf ' Взломать через john? [y/N]: '; read -r a
    if [[ "$a" =~ ^[YyДд]$ ]]; then
        local f="$STATE_HOME/tmp_hash.txt"
        printf '%s\n' "$h" > "$f"
        run_tool john "$f"
        info "Расшифрованные: $(john --show "$f" 2>/dev/null | grep -c ':')"
    fi
}

wizard_brute() {
    local t="$1"
    if [[ -z "$t" ]]; then
        printf ' Хост: '; read -r t
    fi
    [[ -z "$t" ]] && { err "Нет хоста."; pause; return; }
    printf ' Сервис (ssh/ftp/http-post-form): '; read -r svc
    svc="${svc:-ssh}"
    printf ' Логин: '; read -r user
    printf ' Словарь (Enter = rockyou): '; read -r wl
    wl="${wl:-/usr/share/wordlists/rockyou.txt}"
    run_tool hydra -l "$user" -P "$wl" "$t" "$svc"
}

wizard_wifi() {
    need_root || return
    warn "Wi-Fi-атаки. Только на свои сети!"
    printf ' Интерфейс (Enter = wlan0mon): '; read -r iface
    iface="${iface:-wlan0mon}"
    run_tool airodump-ng "$iface"
}

# Русский ввод в терминале: раскладка + локаль
fix_russian() {
    clear
    info "Настройка русского ввода в терминале..."
    hr

    # 1) Русская локаль, если её нет
    if ! locale -a 2>/dev/null | grep -qi '^ru_RU'; then
        info "Ставлю русскую локаль ru_RU.UTF-8 (нужен sudo)..."
        if command -v sudo >/dev/null 2>&1; then
            sudo apt-get update -y >/dev/null 2>&1
            sudo apt-get install -y locales >/dev/null 2>&1
            sudo locale-gen ru_RU.UTF-8 2>/dev/null
        fi
    fi

    # 2) Раскладка
    if [[ -n "$DISPLAY" ]] && command -v setxkbmap >/dev/null 2>&1; then
        setxkbmap -layout us,ru -option grp:alt_shift_toggle 2>/dev/null
        ok "Раскладка EN/RU включена. Переключение — Alt+Shift."
        info "Текущая раскладка:"
        setxkbmap -query 2>/dev/null | grep -E "layout|option" | sed 's/^/  /'
    else
        warn "Графической сессии не видно (DISPLAY пуст) — это консоль (tty)."
        if [[ "$(id -u)" == 0 ]]; then
            loadkeys ru 2>/dev/null && ok "Консольная раскладка ru активирована (на эту сессию)."
        else
            warn "В консоли раскладка меняется только от root:"
            printf '    sudo loadkeys ru\n'
        fi
    fi

    # 3) Локаль для будущих сессий
    if ! grep -q 'LANG=ru_RU' "$HOME/.bashrc" 2>/dev/null; then
        printf '\n# SHINKI: русская локаль\nexport LANG=ru_RU.UTF-8\nexport LC_ALL=ru_RU.UTF-8\n' >> "$HOME/.bashrc"
        ok "Локаль записана в ~/.bashrc — заработает в новых терминалах."
    fi
    export LANG=ru_RU.UTF-8 LC_ALL=ru_RU.UTF-8

    hr
    printf ' Как проверить:  раскладка EN/RU — Alt+Shift. Наберите "привет".\n'
    printf ' Если так и не печатается русский:\n'
    printf '   - GUI (GNOME/XFCE): Настройки → Клавиатура → Источники ввода → добавить "Russian".\n'
    printf '   - Виртуалка: проверь раскладку гостя в VirtualBox/VMware (не блокируется хоста).\n'
    printf '   - Квадратики вместо букв: смени шрифт терминала (например, DejaVu Sans Mono).\n'
    pause
}

cmd_help() {
    cat <<'HELP'
 Пиши SHINKI обычными словами, например:
   расшифровать хеш 5f4dcc3b5aa765d61d8327deb882cf99
   взломать пароль <хеш>
   просканировать сайт https://site.ru
   проверить порты 192.168.1.1
   перебрать пароли по ssh на 192.168.1.1
   взломать wifi
   включить русский ввод   (если не печатается кириллица)
   показать меню
HELP
    pause
}

# Главный разбор фразы
parse_cmd() {
    local cmd="$1" low target
    [[ -z "$cmd" ]] && return 0
    low="$(printf '%s' "$cmd" | tr '[:upper:]' '[:lower:]')"
    target="$(extract_target "$low")"

    if [[ "$low" =~ (^|[^a-z])wifi|[[:space:]]wi[[:space:]_-]?fi|aircrack|монитор|беспроводн ]]; then
        wizard_wifi
    elif [[ "$low" =~ брут|перебор|подбор|перебрать|brute ]]; then
        wizard_brute "$target"
    elif [[ "$low" =~ хеш|расшифр|взлом|ломай|crack|hash|парол|password ]]; then
        local h="$target"
        # если цели нет — ищем хеш (hex-строка 16+ символов) прямо во фразе
        if [[ -z "$h" || ! "$h" =~ ^[a-f0-9]{16,}$ ]]; then
            h="$(printf '%s' "$cmd" | grep -oiE '[a-f0-9]{16,}' | tail -1)"
        fi
        wizard_hash "$h"
    elif [[ "$low" =~ сайт|веб|web|sql|инъекц|пентест|nikto|wpscan|wordpress|url|запентестить ]]; then
        wizard_web "$target"
    elif [[ "$low" =~ порт|скан|разведк|nmap|проверь|traceroute|пинг|dns|инфо ]]; then
        wizard_recon "$target"
    elif [[ "$low" =~ помощ|help|меню|справка|что[[:space:]]+делать|как[[:space:]]+пользов ]]; then
        cmd_help
    elif [[ "$low" =~ русск|раскладк|клавиатур|кириллиц|по-русски|по русски ]]; then
        fix_russian
    else
        err "Не понял: «$cmd»"
        printf ' Пример: "расшифровать хеш <хеш>", "просканировать сайт <url>", "взломать wifi"\n'
        pause
    fi
    return 0
}

# ===========================================================================
# 9. СБРОС АВТОРИЗАЦИИ
# ===========================================================================
reset_auth() {
    rm -f "$AUTH_FILE"
    # Пересоздаём состояние, хеши остаются без изменений
    init_state
    clear
    warn "Авторизация сброшена. При следующем запуске будет запрошен новый пароль."
    pause
    exit 0
}