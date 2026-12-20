import { readConfig, routes } from "./config.ts";
import { request } from "./contract.ts";
import { provider } from "./provider.ts";
import { Store, token } from "./store.ts";
const c = readConfig();
const p = process.argv[2];
if (
  (p !== "openai" && p !== "gemini") ||
  !routes(c)[p] ||
  process.env.AUTHORIZED_SMOKE !== "yes"
)
  throw Error("Live test not authorised or route unavailable");
const q = request.parse({
  id: token(),
  provider: p,
  model: "standard",
  question: "Describe a queue and a stack in one sentence.",
  history: [],
  context: [],
  policy: 1,
  locale: "en",
  consent: true,
  proposals: false,
});
const store = new Store(c),
  model = routes(c)[p]!;
store.reserve("smoke", q.id, model);
let first = 0,
  start = Date.now(),
  i = 0,
  o = 0,
  status = "failed";
try {
  for await (const delta of provider(c, q, AbortSignal.timeout(c.TIMEOUT_MS))) {
    if ("text" in delta && !first) first = Date.now() - start;
    if ("usage" in delta) {
      i = delta.usage.input;
      o = delta.usage.output;
    }
  }
  if (first) status = "completed";
} catch {
  process.exitCode = 1;
} finally {
  store.finish(q.id, status, i, o);
  store.db.close();
  console.log({ model, status, first, elapsed: Date.now() - start, i, o });
  if (status !== "completed") process.exitCode = 1;
}
