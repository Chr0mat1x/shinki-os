#!/usr/bin/env bash
# SHINKI OS — AI-хакер (советник на OpenAI-совместимом API)
#
# Работает с OpenAI, OpenRouter, локальным Ollama (/v1) и т.п.
# Ключ хранится в $STATE_HOME/ai.conf (chmod 600), никуда не отправляется,
# кроме указанного Base URL.
#
# Безопасность: AI НИЧЕГО не запускает сам. Команда показывается, проходит
# проверку белого списка и выполняется только после явного подтверждения.

AI_DEFAULT_BASE="https://api.openai.com/v1"
AI_DEFAULT_MODEL="gpt-4o-mini"
AI_CONF="$STATE_HOME/ai.conf"

AI_SYSTEM_PROMPT='You are SHINKI AI, a concise penetration-testing copilot inside
a Kali Linux terminal. The user may write in English or Russian; always answer
in the same language as the user. For actionable requests, reply with ONE short
explanation and then exactly one runnable Kali command in a fenced code block
labelled bash, e.g.:

```
```bash
nmap -sV -Pn 192.168.1.10
```
```

Rules:
- Use only legitimate Kali tools (nmap, whois, dig, host, dnsrecon, traceroute,
  ping, whatweb, nikto, sqlmap, gobuster, dirb, wpscan, nuclei, hydra, john,
  hashcat, crunch, cewl, zip2john, iwconfig, airmon-ng, airodump-ng,
  aireplay-ng, aircrack-ng, wifite, searchsploit, msfvenom).
- Never output destructive or system-modifying commands (rm, dd, mkfs, chmod,
  chown, apt, sudo su, shutdown, curl uploads, pipes to sh/bash).
- One command only, no shell chaining (;, &&, ||), no redirection, no pipes.
- If the request is ambiguous or unsafe, explain and ask for the missing target.
- Always assume the user has written authorization for the target; still mention
  it briefly. Keep answers short.'

ai_load() {
    AI_BASE_URL="$AI_DEFAULT_BASE"
    AI_MODEL="$AI_DEFAULT_MODEL"
    AI_API_KEY=""
    [[ -f "$AI_CONF" ]] && source "$AI_CONF"
}

ai_setup() {
    printf '%b───── НАСТРОЙКА AI ─────%b\n' "$C_CYAN" "$C_RESET"
    printf ' Подходит OpenAI, OpenRouter, локальный Ollama.\n'
    printf '   OpenAI:    base https://api.openai.com/v1        модель gpt-4o-mini\n'
    printf '   OpenRouter: base https://openrouter.ai/api/v1    модель openai/gpt-4o-mini\n'
    printf '   Ollama:    base http://localhost:11434/v1        модель llama3.1 (ключ не нужен)\n'
    hr
    local u m k
    read -r -p "Base URL [${AI_BASE_URL:-$AI_DEFAULT_BASE}]: " u
    u="${u:-${AI_BASE_URL:-$AI_DEFAULT_BASE}}"
    read -r -p "Модель [${AI_MODEL:-$AI_DEFAULT_MODEL}]: " m
    m="${m:-${AI_MODEL:-$AI_DEFAULT_MODEL}}"
    read -r -s -p "API key (Enter = без ключа, для Ollama): " k; printf '\n'
    AI_BASE_URL="$u"; AI_MODEL="$m"; AI_API_KEY="$k"
    { printf 'AI_BASE_URL=%q\nAI_MODEL=%q\nAI_API_KEY=%q\n' "$u" "$m" "$k"; } > "$AI_CONF"
    chmod 600 "$AI_CONF"
    ok "Сохранено: $AI_CONF (права 600)."
    pause
}

# Запрос к модели; печатает ответ, возвращает 0/1
ai_ask() {
    local req="$1" payload resp content
    payload="$(python3 - "$AI_MODEL" "$AI_SYSTEM_PROMPT" "$req" <<'PY'
import json, sys
model, system, user = sys.argv[1], sys.argv[2], sys.argv[3]
print(json.dumps({
    "model": model,
    "temperature": 0.2,
    "messages": [
        {"role": "system", "content": system},
        {"role": "user", "content": user},
    ],
}, ensure_ascii=False))
PY
)" || { err "python3 недоступен."; return 1; }

    local -a hdr=(-H "Content-Type: application/json")
    [[ -n "$AI_API_KEY" ]] && hdr+=(-H "Authorization: Bearer $AI_API_KEY")

    resp="$(curl -sS --max-time 60 "${hdr[@]}" \
        -d "$payload" "${AI_BASE_URL%/}/chat/completions" 2>&1)" || {
        err "Не удалось связаться с AI ($AI_BASE_URL)."
        printf '%s\n' "$resp" >&2
        return 1
    }

    content="$(printf '%s' "$resp" | python3 -c '
import sys, json
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(2)
if "choices" in d and d["choices"]:
    print(d["choices"][0]["message"]["content"])
elif "error" in d:
    print("AI error: " + str(d["error"].get("message") or d["error"]))
    sys.exit(3)
else:
    print(json.dumps(d, ensure_ascii=False))
    sys.exit(2)
')"
    local rc=$?
    if (( rc != 0 )); then
        err "Ответ AI не разобран."
        printf '%s\n' "$resp" | head -20 >&2
        return 1
    fi
    printf '%s\n' "$content"
}

# Безопасно ли автозапускать команду (белый список + запрет цепочек)
ai_safe_check() {
    local cmd="$1" first
    [[ -z "$cmd" ]] && return 1
    # цепочки, перенаправления, подстановки — сразу мимо
    if [[ "$cmd" =~ [\;\&\|\<\>\`] ]] || [[ "$cmd" == *'$('* ]]; then
        return 1
    fi
    # выгрузка/загрузка через curl
    if [[ "$cmd" =~ (--upload-file|--data-binary|-F[[:space:]]|--data[[:space:]]@|-T[[:space:]]) ]]; then
        return 1
    fi
    first="${cmd%% *}"
    first="${first##*/}"
    case "$first" in
        nmap|whois|dig|host|dnsrecon|traceroute|ping|whatweb|nikto|sqlmap|\
gobuster|dirb|wpscan|nuclei|hydra|john|hashcat|crunch|cewl|zip2john|\
iwconfig|airmon-ng|airodump-ng|aireplay-ng|aircrack-ng|wifite|\
searchsploit|msfvenom|msfconsole|ssh|nc|ncat|curl)
            return 0 ;;
        *) return 1 ;;
    esac
}

# Извлечь первую bash-команду из ответа модели
ai_extract_cmd() {
    printf '%s\n' "$1" | awk '
        /^```bash/ { f=1; next }
        /^```/     { f=0 }
        f          { print }
    ' | sed '/^[[:space:]]*$/d' | head -1
}

ai_chat() {
    ai_load
    if [[ -z "$AI_API_KEY" ]] \
        && [[ "$AI_BASE_URL" != *localhost* && "$AI_BASE_URL" != *127.0.0.1* ]]; then
        warn "AI не настроен (нет ключа)."
        read -r -p "Настроить сейчас? [y/N]: " go
        if [[ "$go" =~ ^[YyДд]$ ]]; then
            ai_setup
            ai_load
        else
            return
        fi
    fi

    printf ' AI готов: %b%s%b @ %s\n' "$C_BOLD" "$AI_MODEL" "$C_RESET" "$AI_BASE_URL"
    printf ' Пиши задачу словами (EN/RU). "config" — сменить настройки, "exit" — выход.\n'
    printf ' AI покажет команду и выполнит её только после твоего "y".\n'
    hr
    while true; do
        read -r -p "AI> " req || break
        [[ -z "$req" ]] && continue
        case "${req,,}" in
            exit|quit|q|выход) break ;;
            config|setup|настройки) ai_setup; ai_load; continue ;;
            clear|cls) clear; continue ;;
        esac
        local answer cmd
        printf '%b[*]%b думаю...\n' "$C_DIM" "$C_RESET"
        if ! answer="$(ai_ask "$req")"; then
            pause
            continue
        fi
        printf '\n%s\n\n' "$answer"
        cmd="$(ai_extract_cmd "$answer")"
        [[ -z "$cmd" ]] && continue
        printf ' Команда: %b%s%b\n' "$C_BOLD" "$cmd" "$C_RESET"
        if ! ai_safe_check "$cmd"; then
            warn "Команда вне белого списка / содержит цепочки — автозапуск запрещён."
            printf ' Ничего не запускаю. Если уверен — скопируй и запусти вручную.\n'
            continue
        fi
        read -r -p " Выполнить? [y/N]: " go
        if [[ "$go" =~ ^[YyДд]$ ]]; then
            printf '%b[run]%b %s\n' "$C_GREEN" "$C_RESET" "$cmd"
            hr
            eval "$cmd"
            hr
            log_report "[ai] $cmd"
            pause
        fi
    done
}

ai_hacker() {
    clear
    printf '%b───── AI-ХАКЕР (советник) ─────%b\n' "$C_CYAN" "$C_RESET"
    printf ' Задаёшь вопрос словами — получаешь объяснение + готовую команду Kali.\n'
    printf ' Запуск — только с твоего подтверждения и только безопасные команды.\n'
    printf ' Только авторизованные цели!\n'
    hr
    ai_chat
}
