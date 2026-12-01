#!/usr/bin/env bash
# 更新主機上的 bot：git pull → npm ci → build → restart
# 在主機上執行：sudo /opt/finance-bot/deploy.sh
set -euo pipefail

APP_DIR=/opt/finance-bot
APP_USER=finbot
SERVICE=finance-bot

[ "$(id -u)" -eq 0 ] || { echo "請用 sudo 執行"; exit 1; }
as_app() { runuser -u "$APP_USER" -- env HOME="/var/lib/$APP_USER" "$@"; }

main() {
  cd "$APP_DIR"
  as_app git checkout -q -- dist package-lock.json
  as_app git pull --ff-only
  as_app npm ci --no-audit --no-fund
  as_app npm run build          # 失敗就停在這裡，不會重啟
  sync                          # 寫入磁碟，避免剛部署完就斷電時檔案損毀
  systemctl restart "$SERVICE"
  sleep 5
  systemctl --no-pager --lines=15 status "$SERVICE"
}
main "$@"; exit
