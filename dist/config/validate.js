"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
// src/config/validate.ts
// 副作用模組：必須是進入點的第一個 import。
// lib/llm.ts 在載入時就會建立 OpenAI client，缺環境變數要在那之前就擋下來。
const env_1 = require("./env");
try {
    (0, env_1.validateEnv)();
}
catch (err) {
    console.error("[env]", err.message);
    process.exit(1);
}
