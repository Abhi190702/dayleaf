import { DatabaseSync } from "node:sqlite";
import { mkdirSync } from "node:fs";
import { dirname } from "node:path";
import { createHash, randomBytes } from "node:crypto";
import type { Config } from "./config.ts";
export const hash = (v: string) => createHash("sha256").update(v).digest("hex");
export const token = () => randomBytes(32).toString("base64url");
export class Store {
  db: DatabaseSync;
  constructor(public c: Config) {
    mkdirSync(dirname(c.DB), { recursive: true });
    this.db = new DatabaseSync(c.DB);
    this.db.exec(`PRAGMA busy_timeout=3000;
CREATE TABLE IF NOT EXISTS invites(hash TEXT PRIMARY KEY, expires INTEGER);
CREATE TABLE IF NOT EXISTS devices(id TEXT PRIMARY KEY, uid TEXT, secret TEXT UNIQUE, expires INTEGER);
CREATE TABLE IF NOT EXISTS usage(id TEXT PRIMARY KEY, uid TEXT, time INTEGER, model TEXT, status TEXT, reserve REAL, input INTEGER, output INTEGER, ms INTEGER);
CREATE INDEX IF NOT EXISTS meter ON usage(time,uid);
PRAGMA user_version=1;`);
    this.db
      .prepare("DELETE FROM usage WHERE time<?")
      .run(Date.now() - 86400000 * c.RETENTION_DAYS);
  }
  atomic<T>(fn: () => T) {
    this.db.exec("BEGIN IMMEDIATE");
    try {
      const v = fn();
      this.db.exec("COMMIT");
      return v;
    } catch (e) {
      this.db.exec("ROLLBACK");
      throw e;
    }
  }
  invite() {
    const code = token();
    this.db
      .prepare("INSERT INTO invites VALUES(?,?)")
      .run(hash(code), Date.now() + 86400000);
    return code;
  }
  redeem(uid: string, code: string) {
    return this.atomic(() => {
      if (
        !this.db
          .prepare("DELETE FROM invites WHERE hash=? AND expires>?")
          .run(hash(code), Date.now()).changes
      )
        throw Error("invite");
      const secret = token(),
        id = token();
      this.db
        .prepare("INSERT INTO devices VALUES(?,?,?,?)")
        .run(id, uid, hash(secret), Date.now() + 2592000000);
      return { secret, id };
    });
  }
  valid(uid: string, s: string) {
    return this.db
      .prepare("SELECT id FROM devices WHERE uid=? AND secret=? AND expires>?")
      .get(uid, hash(s), Date.now());
  }
  get(uid: string) {
    const reset = 86400000 * (Math.floor(Date.now() / 86400000) + 1);
    const u = this.db
      .prepare(
        "SELECT count(*) as n,sum(input) as i,sum(output) as o FROM usage WHERE uid=? AND time>=?",
      )
      .get(uid, reset - 86400000)!;
    return {
      remaining: Math.max(0, this.c.DAILY - Number(u.n)),
      reset,
      input: u.i ?? 0,
      output: u.o ?? 0,
    };
  }
  reserve(uid: string, id: string, model: string) {
    return this.atomic(() => {
      const { remaining, reset } = this.get(uid);
      const spent = this.db
        .prepare("SELECT sum(reserve) as cost FROM usage WHERE time>=?")
        .get(reset - 86400000)!;
      const calls = this.db
        .prepare("SELECT count(*) as n FROM usage WHERE uid=? AND time>?")
        .get(uid, Date.now() - 60000)!;
      if (
        !remaining ||
        Number(calls.n) >= this.c.PER_MINUTE ||
        Number(spent.cost) + this.c.RESERVE_USD > this.c.DAILY_USD
      )
        throw Error("quota");
      if (
        !this.db
          .prepare(
            "INSERT OR IGNORE INTO usage VALUES(?,?,?,?,'running',?,0,0,0)",
          )
          .run(id, uid, Date.now(), model, this.c.RESERVE_USD).changes
      )
        throw Error("duplicate");
    });
  }
  finish(id: string, status: string, i: number, o: number) {
    this.db
      .prepare(
        "UPDATE usage SET status=?,input=?,output=?,ms=?-time WHERE id=?",
      )
      .run(status, i, o, Date.now(), id);
  }
}
