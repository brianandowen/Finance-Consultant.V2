// src/index.ts
import "./config/validate"; // 必須是第一個 import：先檢查環境變數
import {
  Client,
  Collection,
  GatewayIntentBits,
  Partials,
  Interaction,
} from "discord.js";
import * as Interactive from "./features/interactive";

// 沒接到的 rejection：記錄下來，不中斷服務
process.on("unhandledRejection", (reason) => {
  console.error("[unhandledRejection]", reason);
});
// 沒接到的例外：狀態已不可信，記錄後結束，交給 systemd 重啟
process.on("uncaughtException", (err) => {
  console.error("[uncaughtException]", err);
  process.exit(1);
});

const client = new Client({
  intents: [
    GatewayIntentBits.Guilds,
    GatewayIntentBits.GuildMessages,
    GatewayIntentBits.MessageContent,
  ],
  partials: [Partials.Channel],
}) as Client & { commands?: Collection<string, any> };

client.commands = new Collection<string, any>();

function safeLoadCommand(path: string) {
  try {
    // eslint-disable-next-line @typescript-eslint/no-var-requires
    const mod = require(path);
    const cmd = mod.default || mod;
    if (cmd?.data?.name && typeof cmd.execute === "function") {
      client.commands!.set(cmd.data.name, cmd);
      console.log(`[cmd] loaded: ${cmd.data.name}`);
    } else {
      console.error(`[cmd] 格式不正確（缺 data.name 或 execute）：${path}`);
    }
  } catch (err) {
    console.error(`[cmd] 載入失敗：${path}`, err);
  }
}

safeLoadCommand("./commands/ai");
safeLoadCommand("./commands/goal");
safeLoadCommand("./commands/txn");
safeLoadCommand("./commands/notify");
safeLoadCommand("./commands/ping");

client.once("ready", async () => {
  console.log(`[ready] Logged in as ${client.user?.tag}`);
  // 兼容不同匯出型態（named / default）
  const reg =
    (Interactive as any).registerInteractiveQnA ||
    (Interactive as any).default?.registerInteractiveQnA;
  if (typeof reg === "function") {
    reg(client);
  } else {
    console.error("❌ registerInteractiveQnA 沒有正確匯出，請檢查 src/features/interactive.ts");
  }
});

client.on("error", (err) => console.error("[client] error:", err));

client.on("interactionCreate", async (interaction: Interaction) => {
  try {
    if (!interaction.isChatInputCommand()) return;
    const cmd = client.commands?.get(interaction.commandName);
    if (!cmd) {
      await interaction.reply({ content: "指令未找到或已移除。", ephemeral: true });
      return;
    }
    await cmd.execute(interaction);
  } catch (err) {
    console.error("[interaction] error:", err);
    if (interaction.isRepliable()) {
      try {
        if (interaction.deferred || interaction.replied) {
          await interaction.editReply("❗ 發生錯誤，請稍後再試");
        } else {
          await interaction.reply({ content: "❗ 發生錯誤，請稍後再試", ephemeral: true });
        }
      } catch {}
    }
  }
});

// token 無效或 Intent 沒開時 login 會 reject：記錄後結束，不要留下沒連線的行程
client.login(process.env.DISCORD_TOKEN).catch((err) => {
  console.error("[login] failed:", err);
  process.exit(1);
});
