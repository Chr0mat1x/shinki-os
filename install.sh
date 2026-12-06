#!/usr/bin/env bash
# ===========================================================================
#  SHINKI OS — установщик
#  Ставит права, создаёт алиас `shinki`, по желанию ставит инструменты.
# ===========================================================================
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RED=$'\033[0;31m'; GREEN=$'\033[0;32m'; YELLOW=$'\033[0;33m'; CYAN=$'\033[0;36m'; RESET=$'\033[0m'

echo -e "${CYAN}▀▀ SHINKI OS — установка▀▀${RESET}"

# 1) Проверка bash
if (( ${BASH_VERSINFO[0]:-0} < 4 )); then
    echo -e "${RED}[x] Нужен bash 4+ (у вас $(bash --version | head -1))${RESET}" >&2
    exit 1
fi

# 2) Права на выполнение
chmod +x "$ROOT/shinki.sh" "$ROOT/install.sh" "$ROOT/lib/hash_id.py"
echo -e "${GREEN}[+] Права установлены.${RESET}"

# 3) Алиас
BIN=/usr/local/bin
if [[ -w $BIN ]]; then
    ln -sf "$ROOT/shinki.sh" "$BIN/shinki"
    echo -e "${GREEN}[+] Команда создана:  shinki${RESET}"
else
    echo -e "${YELLOW}[!] Нет прав на запись в $BIN.${RESET}"
    echo -e "    Запустите от root:  sudo ln -sf $ROOT/shinki.sh $BIN/shinki"
fi

# 4) Опциональная установка инструментов
read -r -p "Установить базовый набор инструментов (nmap, sqlmap, hydra...)? [y/N]: " yn
if [[ "$yn" =~ ^[YyДд]$ ]]; then
    if command -v sudo >/dev/null 2>&1 || [[ -w /etc/apt ]]; then
        sudo apt-get update -y
        sudo apt-get install -y nmap whois dnsutils traceroute curl hashcat john hydra crunch cewl sqlmap nikto gobuster dirb wpscan nuclei whatweb hashid
        echo -e "${GREEN}[+] Базовый набор установлен.${RESET}"
    else
        echo -e "${YELLOW}[!] sudo недоступен — установите пакеты вручную списком выше.${RESET}"
    fi
fi

echo -e "${GREEN}→ Готово! Запуск:  shinki${RESET}"