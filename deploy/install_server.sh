#!/usr/bin/env bash
# Установка бота на сервер Linux (Ubuntu/Debian) как службы systemd.
# Запуск из папки с ботом:  sudo bash deploy/install_server.sh
# Повторный запуск безопасен: ничего не ломает, просто проверяет и перезапускает.
set -euo pipefail

BOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SERVICE=wingsquizbot
RUN_USER="${SUDO_USER:-$(id -un)}"
cd "$BOT_DIR"

if [ "$(id -u)" -ne 0 ]; then
  echo "Запустите через sudo:  sudo bash deploy/install_server.sh"; exit 1
fi

echo "== 1. Python и библиотеки"
if ! python3 -c 'import venv, ensurepip' >/dev/null 2>&1; then
  apt-get update -qq && apt-get install -y -qq python3 python3-venv
fi
[ -x .venv/bin/python ] || sudo -u "$RUN_USER" python3 -m venv .venv
sudo -u "$RUN_USER" .venv/bin/python -m pip install -q --disable-pip-version-check --upgrade pip
sudo -u "$RUN_USER" .venv/bin/python -m pip install -q --disable-pip-version-check -r requirements.txt

echo "== 2. Токен и Telegram ID владельца (файл .env, на GitHub не попадает)"
touch .env && chown "$RUN_USER" .env && chmod 600 .env
if ! grep -q '^BOT_TOKEN=[0-9]' .env; then
  read -r -s -p "Токен бота от @BotFather (ввод не отображается): " TOKEN; echo
  [ -n "$TOKEN" ] || { echo "Токен не введён"; exit 1; }
  echo "BOT_TOKEN=$TOKEN" >> .env
fi
if ! grep -q '^OWNER_ID=[0-9]' .env; then
  read -r -p "Telegram ID владельца (для общей памяти бота; Enter — пропустить): " OID
  [ -n "$OID" ] && echo "OWNER_ID=$OID" >> .env
fi

if ! command -v systemctl >/dev/null 2>&1 || [ ! -d /run/systemd/system ]; then
  echo "== systemd на этом сервере нет. Запускайте бота вручную:"
  echo "   cd $BOT_DIR && .venv/bin/python quiz_bot.py"
  exit 0
fi

echo "== 3. Служба systemd «$SERVICE»"
cat > /etc/systemd/system/$SERVICE.service <<UNIT
[Unit]
Description=Telegram quiz bot @wingsquizbot
After=network-online.target
Wants=network-online.target

[Service]
User=$RUN_USER
WorkingDirectory=$BOT_DIR
ExecStart=$BOT_DIR/.venv/bin/python quiz_bot.py
Restart=always
RestartSec=10
KillSignal=SIGINT
TimeoutStopSec=30

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now $SERVICE
systemctl restart $SERVICE
sleep 3
systemctl --no-pager --lines=5 status $SERVICE || true
echo
echo "Готово. Журнал бота:  journalctl -u $SERVICE -f   (или файл $BOT_DIR/bot.log)"
echo "Обновить с GitHub:    sudo bash deploy/update_server.sh"
