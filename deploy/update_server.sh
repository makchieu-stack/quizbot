#!/usr/bin/env bash
# Обновить бота на сервере с GitHub и перезапустить:  sudo bash deploy/update_server.sh
set -euo pipefail
BOT_DIR="${BOT_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"
RUN_USER="$(stat -c %U "$BOT_DIR/quiz_bot.py")"
cd "$BOT_DIR"
sudo -u "$RUN_USER" git pull --ff-only
sudo -u "$RUN_USER" .venv/bin/python -m pip install -q --disable-pip-version-check -r requirements.txt
if command -v systemctl >/dev/null 2>&1 && systemctl list-unit-files | grep -q '^wingsquizbot.service'; then
  systemctl restart wingsquizbot
  echo "Бот обновлён и перезапущен. Журнал: journalctl -u wingsquizbot -f"
else
  echo "Код обновлён. Перезапустите бота вручную."
fi
