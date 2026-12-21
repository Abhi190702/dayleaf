import { z } from "zod";
const int = (n: number, max: number) =>
  z.coerce.number().int().positive().max(max).default(n);
const flag = z
  .enum(["true", "false"])
  .default("false")
  .transform((v) => v === "true");
export const configSchema = z.object({
  DB: z.string().min(1).default("./data/quota.sqlite"),
  HOST: z.string().default("127.0.0.1"),
  PORT: int(8787, 65535),
  REGISTRATION: z.enum(["open", "invite"]).default("invite"),
  PAUSED: z
    .enum(["true", "false"])
    .default("true")
    .transform((v) => v === "true"),
  FIREBASE_PROJECT_ID: z.string().optional(),
  ENABLE_GEMINI: flag,
  ENABLE_OPENAI: flag,
  GEMINI_ELIGIBLE_PAID_DEPLOYMENT: flag,
  OPENAI_API_KEY: z.string().optional(),
  GEMINI_API_KEY: z.string().optional(),
  OPENAI_MODEL: z
    .enum(["gpt-5-mini-2025-08-07", "gpt-4.1-mini-2025-04-14"])
    .default("gpt-5-mini-2025-08-07"),
  GEMINI_MODEL: z
    .enum(["gemini-3.5-flash-lite"])
    .default("gemini-3.5-flash-lite"),
  DAILY: int(5, 100),
  PER_MINUTE: int(3, 20),
  MAX_BYTES: int(12000, 24000),
  MAX_OUTPUT: int(800, 2048),
  TIMEOUT_MS: int(45000, 120000),
  RETENTION_DAYS: int(30, 365),
  DAILY_USD: z.coerce.number().nonnegative().finite().default(0),
  RESERVE_USD: z.coerce.number().nonnegative().finite().default(0),
});
export type Config = z.infer<typeof configSchema>;
export function readConfig() {
  const result = configSchema.safeParse(process.env);
  if (!result.success)
    throw Error(
      "Invalid settings: " +
        result.error.issues.map((v) => v.path.join(".")).join(", "),
    );
  const c = result.data;
  if (
    !c.PAUSED &&
    (!c.DAILY_USD || c.RESERVE_USD < 0.05 || !c.FIREBASE_PROJECT_ID)
  )
    throw Error(
      "Set FIREBASE_PROJECT_ID, DAILY_USD and audited RESERVE_USD >= 0.05 before enabling traffic",
    );
  return c;
}
export function routes(c: Config) {
  const live =
    !c.PAUSED && c.RESERVE_USD >= 0.05 && c.DAILY_USD >= c.RESERVE_USD;
  return {
    openai: live && c.ENABLE_OPENAI && c.OPENAI_API_KEY ? c.OPENAI_MODEL : null,
    gemini:
      live &&
      c.REGISTRATION === "invite" &&
      c.ENABLE_GEMINI &&
      c.GEMINI_ELIGIBLE_PAID_DEPLOYMENT &&
      c.GEMINI_API_KEY
        ? c.GEMINI_MODEL
        : null,
  };
}
