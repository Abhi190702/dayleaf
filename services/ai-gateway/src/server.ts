import Fastify from "fastify";
import { getAuth } from "firebase-admin/auth";
import { initializeApp, getApps } from "firebase-admin/app";
import { z } from "zod";
import { routes, type Config } from "./config.ts";
import { request, key, risky, contextual } from "./contract.ts";
import { provider } from "./provider.ts";
import { Store, hash, token } from "./store.ts";
export function create(c: Config) {
  const app = Fastify({ bodyLimit: c.MAX_BYTES, logger: false });
  const store = new Store(c);
  const active = new Map<string, { id: string; abort: AbortController }>();
  if (c.FIREBASE_PROJECT_ID && !getApps().length)
    initializeApp({ projectId: c.FIREBASE_PROJECT_ID });
  app.setErrorHandler((error: any, _req, reply) => {
    reply
      .code(error.statusCode === 413 ? 413 : 400)
      .send({ error: "invalid_request" });
  });
  app.addHook("onClose", async () => {
    store.db.close();
  });
  app.get("/healthz", async () => ({ ok: true }));
  app.get("/readyz", async () => ({
    storage: !!store.db.prepare("SELECT 1").get(),
    identity: !!c.FIREBASE_PROJECT_ID,
    providers: Object.keys(routes(c)).filter(
      (k) => routes(c)[k as "gemini" | "openai"],
    ),
  }));
  app.register(
    async (api) => {
      const identities = new WeakMap<object, string>();
      const user = (r: object) => identities.get(r)!;
      const credential = (req: any) => String(req.headers["x-device"] ?? "");
      api.addHook("onRequest", async (req, reply) => {
        try {
          if (
            !c.FIREBASE_PROJECT_ID ||
            !req.headers.authorization?.startsWith("Bearer ")
          )
            throw Error();
          const identity = await getAuth().verifyIdToken(
            req.headers.authorization.slice(7),
            true,
          );
          if (identity.firebase.sign_in_provider !== "google.com")
            throw Error();
          const uid = hash(identity.uid);
          identities.set(req, uid);
          if (
            c.REGISTRATION === "invite" &&
            req.url !== "/v1/access/redeem" &&
            !store.valid(uid, credential(req))
          )
            return reply.code(403).send({ error: "invite_required" });
        } catch {
          return reply.code(401).send({ error: "sign_in" });
        }
      });
      api.post("/access/redeem", async (req, rep) => {
        const { code } = z.strictObject({ code: key }).parse(req.body);
        try {
          return store.redeem(user(req), code);
        } catch {
          return rep.code(403).send({ error: "invalid_invite" });
        }
      });
      api.post("/access/revoke", async (req) => {
        store.db
          .prepare("DELETE FROM devices WHERE uid=? AND secret=?")
          .run(user(req), hash(credential(req)));
        active.get(user(req))?.abort.abort();
        return { ok: true };
      });
      api.post("/access/refresh", async (req, rep) => {
        const secret = token();
        if (
          !store.db
            .prepare(
              "UPDATE devices SET secret=?,expires=? WHERE uid=? AND secret=? AND expires>?",
            )
            .run(
              hash(secret),
              Date.now() + 2592000000,
              user(req),
              hash(credential(req)),
              Date.now(),
            ).changes
        )
          return rep.code(403).send({ error: "invite_required" });
        return { secret };
      });
      api.get("/capabilities", async (req) => ({
        providers: routes(c),
        paused: c.PAUSED,
        maxBytes: c.MAX_BYTES,
        personal: "reviewed nonmedical facts only",
        ...store.get(user(req)),
      }));
      api.get("/usage", async (req) => store.get(user(req)));
      api.post("/chat/cancel", async (req) => {
        const { id } = z.strictObject({ id: key }).parse(req.body);
        const running = active.get(user(req));
        if (running?.id === id) running.abort.abort();
        return { cancelled: running?.id === id };
      });
      api.post("/chat/stream", async (req, rep) => {
        const q = request.parse(req.body),
          uid = user(req),
          model = routes(c)[q.provider];
        if (!model) return rep.code(503).send({ error: "disabled" });
        const raw = JSON.stringify([q.question, q.context, q.history]);
        if (risky.test(raw)) return rep.code(422).send({ error: "restricted" });
        if (active.has(uid)) return rep.code(409).send({ error: "busy" });
        try {
          store.reserve(uid, q.id, model);
        } catch (e) {
          return rep
            .code(429)
            .send({
              error:
                e instanceof Error && e.message === "duplicate"
                  ? "duplicate"
                  : "quota",
            });
        }
        const abort = new AbortController();
        active.set(uid, { id: q.id, abort });
        const timer = setTimeout(() => abort.abort("timeout"), c.TIMEOUT_MS);
        rep.hijack();
        rep.raw.writeHead(200, {
          "Content-Type": "text/event-stream; charset=utf-8",
          "Cache-Control": "no-store",
          "X-Accel-Buffering": "no",
        });
        rep.raw.on("close", () => abort.abort());
        let seq = 0,
          status = "failure",
          i = 0,
          o = 0,
          buffer = "",
          action: unknown,
          hasText = false;
        function send(type: string, data: unknown) {
          if (!rep.raw.destroyed)
            rep.raw.write(
              "data: " +
                JSON.stringify({ id: q.id, seq: ++seq, type, data }) +
                "\n\n",
            );
        }
        send("start", { model });
        try {
          const hold = q.proposals || q.context.length || contextual.test(raw);
          for await (const part of provider(c, q, abort.signal)) {
            abort.signal.throwIfAborted();
            if ("text" in part) {
              hasText = true;
              if (hold) buffer += part.text;
              else send("text", part.text);
            } else if ("change" in part) {
              if (action) throw Error("invalid_action");
              action = part.change;
            } else {
              i = part.usage.input;
              o = part.usage.output;
            }
          }
          if (!hasText && !action) throw Error("interrupted");
          if (buffer && risky.test(buffer)) throw Error("safety");
          if (buffer) send("text", buffer);
          if (action) send("proposal", action);
          send("usage", { input: i, output: o });
          status = "completed";
          send(status, {});
        } catch (e: any) {
          status =
            abort.signal.aborted && abort.signal.reason !== "timeout"
              ? "cancelled"
              : "failure";
          const code =
            abort.signal.reason === "timeout"
              ? "timeout"
              : e instanceof z.ZodError
                ? "invalid_action"
                : ["safety", "invalid_action", "interrupted"].includes(
                      e.message,
                    )
                  ? e.message
                  : ((
                      {
                        401: "provider_auth",
                        403: "provider_denied",
                        429: "provider_limit",
                        404: "model_unavailable",
                      } as Record<string, string>
                    )[e.status] ?? "unavailable");
          send(status, { code });
        } finally {
          clearTimeout(timer);
          active.delete(uid);
          rep.raw.end();
          store.finish(q.id, status, i, o);
        }
      });
    },
    { prefix: "/v1" },
  );
  return app;
}
