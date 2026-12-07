#!/data/data/com.termux/files/usr/bin/bash
# ===========================================================================
#  SHINKI OS — установка в Termux (Android)
#  Выполнить в Termux:
#     termux-setup-storage
#     bash /sdcard/SHINKI/termux.sh
#  После установки запуск одной командой:  shinki
# ===========================================================================
set -e

echo "SHINKI OS для Termux — установка..."

echo "[*] Обновляю пакеты Termux..."
pkg update -y

echo "[*] Ставлю инструменты..."
pkg install -y git python nmap hydra sqlmap curl whois wordlists openssh tsu

echo "[*] Скачиваю SHINKI OS..."
mkdir -p "$HOME"
cd "$HOME"
if [[ ! -d shinki-os ]]; then
    git clone --depth 1 https://github.com/Chr0mat1x/shinki-os.git
else
    cd shinki-os && git pull --ff-only || true
fi
cd "$HOME/shinki-os"
chmod +x shinki.sh lib/hash_id.py

echo "[*] Создаю команду 'shinki'..."
cat > "$PREFIX/bin/shinki" <<EOF
#!/data/data/com.termux/files/usr/bin/bash
cd "$HOME/shinki-os"
export SHINKI_STATE_HOME="\$HOME/.shinki"
exec bash shinki.sh
EOF
chmod +x "$PREFIX/bin/shinki"

echo ""
echo "████  Готово!  ████"
echo " Запуск:   shinki"
echo " Советы:" 
echo "  • Wi-Fi/root-инструменты требуют tsu (root) и root-телефона"
echo "  • Недостающие тулы SHINKI поставит сама через pkg"