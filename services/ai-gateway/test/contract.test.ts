import { test } from "node:test";
import assert from "node:assert/strict";
import { configSchema, routes } from "../src/config.ts";
import { request, proposal, risky } from "../src/contract.ts";
import { Store, token } from "../src/store.ts";
import { create } from "../src/server.ts";
const c = configSchema.parse({
  DB: ":memory:",
  DAILY: 1,
  DAILY_USD: 0.1,
  RESERVE_USD: 0.05,
});
const q = {
  id: token(),
  provider: "openai",
  model: "standard",
  locale: "en",
  question: "Why?",
  context: [],
  history: [],
  policy: 1,
  consent: true,
  proposals: false,
};
for (const provider of ["openai", "gemini"])
  test(provider + " request contract and consent", () => {
    assert.equal(request.parse({ ...q, provider }).provider, provider);
    for (const bad of [
      { consent: false },
      { uid: "test" },
      { model: "unknown" },
      { context: [{ type: "photo", value: "x" }] },
    ])
      assert.equal(
        request.safeParse({ ...q, provider, ...bad }).success,
        false,
      );
    assert.equal(routes(c)[provider as "openai" | "gemini"], null);
  });
test("Gemini stays disabled in open registration", () => {
  const config = configSchema.parse({
    ...c,
    PAUSED: "false",
    ENABLE_OPENAI: "false",
    ENABLE_GEMINI: "true",
    REGISTRATION: "open",
    GEMINI_ELIGIBLE_PAID_DEPLOYMENT: "true",
    GEMINI_API_KEY: "invalid",
  });
  assert.equal(routes(config).gemini, null);
});
test("invitations are single use and bound to an identity", () => {
  const db = new Store(c),
    code = db.invite(),
    d = db.redeem("u", code);
  assert.throws(() => db.redeem("x", code));
  assert.ok(db.valid("u", d.secret));
  assert.ok(!db.valid("x", d.secret));
});
test("shared cap, replay, isolation and cancellation reserve", () => {
  const db = new Store(c);
  db.reserve("a", "1", "m");
  db.finish("1", "cancelled", 0, 0);
  assert.throws(() => db.reserve("a", "2", "m"));
  assert.throws(() => db.reserve("b", "1", "m"));
  assert.equal(db.get("b").remaining, 1);
  db.reserve("b", "2", "m");
  assert.throws(() => db.reserve("c", "3", "m"));
});
test("safety and invalid action", () => {
  assert.ok(risky.test("swollen tongue"));
  assert.ok(!proposal.safeParse({ minutes: -1, reason: "x" }).success);
});
test("no anonymous relay even with valid body", async () => {
  const app = create(c);
  assert.equal((await app.inject("/healthz")).statusCode, 200);
  assert.deepEqual((await app.inject("/readyz")).json().providers, []);
  assert.equal(
    (await app.inject({ method: "POST", url: "/v1/chat/stream", payload: q }))
      .statusCode,
    401,
  );
  await app.close();
});
