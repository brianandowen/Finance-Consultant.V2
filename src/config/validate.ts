// src/config/validate.ts
// 副作用模組：必須是進入點的第一個 import。
// lib/llm.ts 在載入時就會建立 OpenAI client，缺環境變數要在那之前就擋下來。
import { validateEnv } from "./env";

try {
  validateEnv();
} catch (err) {
  console.error("[env]", (err as Error).message);
  process.exit(1);
}
