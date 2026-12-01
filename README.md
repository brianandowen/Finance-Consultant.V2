# Finance-Consultant

Discord 記帳與理財機器人：用斜線指令記收支、設定存錢目標、追蹤進度，並由 AI 根據統計摘要給理財建議。

AI 只會收到彙總數字（收支總額、前三大支出類別、目標進度等），不會收到逐筆交易明細。在問答頻道提問時，會另外送出你輸入的問題。

## 指令

| 指令 | 說明 |
|---|---|
| `/goal set` | 設定目標（`target` 金額、`name` 名稱、`deadline` 截止日 yyyy-mm-dd） |
| `/goal status`、`/goal view` | 查看目標進度 |
| `/goal off` | 關閉目前的目標 |
| `/txn add` | 新增收入或支出（要先有進行中的目標） |
| `/txn list` | 列出最近交易，可依類型、類別、日期、關鍵字篩選 |
| `/txn undo` | 從最近 10 筆選一筆撤銷 |
| `/notify` | 設定通知方式；選「在此頻道」會在該頻道維護存款追蹤面板 |
| `/ai` | AI 理財摘要 |
| `/ping` | 健康檢查 |

設定 `INTERACTIVE_CHANNEL_ID` 後，在該頻道直接輸入問題，bot 會用 AI 回答。

## 技術

TypeScript、Node.js 22、discord.js 14、PostgreSQL（Neon）、OpenAI API、Luxon。

## 環境變數

完整說明見 [.env.example](.env.example)。

- 必填：`DISCORD_TOKEN`、`DISCORD_CLIENT_ID`、`DATABASE_URL`、`OPENAI_API_KEY`
- 選填：`GUILD_ID`、`LLM_MODEL`、`GOAL_PROGRESS_MODE`、`INTERACTIVE_CHANNEL_ID`、`INTERACTIVE_COOLDOWN_SEC`、`LOG_CHANNEL_ID`、`COOLDOWN_MS`、`TZ`

Discord Developer Portal → Bot → Privileged Gateway Intents 要開啟 **Message Content Intent**。

## 怎麼跑

```bash
git clone https://github.com/brianandowen/Finance-Consultant.V2.git
cd Finance-Consultant.V2
npm ci
cp .env.example .env                  # 填入自己的值
psql "$DATABASE_URL" -f db/schema.sql # 建立資料表（可重複執行）
npm run cmd:register                  # 註冊斜線指令；指令有變動時再跑
npm run build
npm start
```

開發時用 `npm run dev`。同一個 token 不要同時開兩個 bot，否則兩邊都會回應同一個指令。

## 怎麼部署

正式環境是一台 Debian 12 主機（GCP e2-micro），用 systemd 常駐：

- 程式在 `/opt/finance-bot`，由專用使用者 `finbot` 執行
- 環境變數在 `/etc/finance-bot.env`（權限 600）
- 服務 `finance-bot`：`Restart=always`，開機自動啟動
- 防火牆不開放對外 ingress，SSH 只能走 Google IAP

更新版本：先把改動 push 到 `main`，再連進主機執行 `deploy.sh`（git pull → npm ci → build → restart；build 失敗不會重啟）：

```bash
gcloud compute ssh finance-bot --zone us-central1-a --tunnel-through-iap
sudo /opt/finance-bot/deploy.sh
```

看紀錄：`sudo journalctl -u finance-bot -f`
