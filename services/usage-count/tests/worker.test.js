import test from "node:test";
import assert from "node:assert/strict";
import { DatabaseSync } from "node:sqlite";
import worker from "../src/worker.js";

function database() {
  const db = new DatabaseSync(":memory:");
  db.exec("CREATE TABLE installations (installation_id TEXT PRIMARY KEY, last_seen_day TEXT NOT NULL)");
  const binding = {
    prepare(sql) {
      let values = [];
      return {
        bind(...args) { values = args; return this; },
        run() { return db.prepare(sql).run(...values); },
      };
    },
    rows: () => db.prepare("SELECT installation_id, last_seen_day FROM installations ORDER BY installation_id").all().map(row => ({ ...row })),
    close: () => db.close(),
  };
  return binding;
}

const call = (db, path, body, init = {}) => worker.fetch(new Request(`https://usage.test${path}`, init), { DB: db });
const textRequest = (body, method = "POST") => ({ method, headers: { "content-type": "text/plain" }, body });

test("stores only a canonicalized opaque UUID and refreshes one row", async () => {
  const db = database();
  const id = "8E9A2B3C-4D5E-4F60-9A1B-2C3D4E5F6071";
  assert.equal((await call(db, "/check-in", id, textRequest(id))).status, 204);
  assert.equal((await call(db, "/check-in", id, textRequest(id))).status, 204);
  assert.deepEqual(db.rows(), [{ installation_id: id.toLowerCase(), last_seen_day: new Date().toISOString().slice(0, 10) }]);
  db.close();
});

test("rejects methods, paths, malformed identifiers, and non-text requests", async () => {
  const db = database();
  const id = "8e9a2b3c-4d5e-4f60-9a1b-2c3d4e5f6071";
  assert.equal((await call(db, "/", "", textRequest("", "POST"))).status, 404);
  assert.equal((await call(db, "/check-in", undefined, { method: "GET" })).status, 405);
  assert.equal((await call(db, "/check-in", id, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(id) })).status, 400);
  assert.equal((await call(db, "/check-in", `${id}\n`, textRequest(`${id}\n`))).status, 400);
  assert.equal((await call(db, "/check-in", "not-a-uuid", textRequest("not-a-uuid"))).status, 400);
  assert.deepEqual(db.rows(), []);
  db.close();
});

test("scheduled cleanup removes rows older than the 30-day active window", async () => {
  const db = database();
  const today = new Date();
  const day = n => new Date(today.getTime() - n * 86_400_000).toISOString().slice(0, 10);
  const insert = db.prepare("INSERT INTO installations VALUES (?1, ?2)");
  const ids = ["00000000-0000-0000-0000-000000000001", "00000000-0000-0000-0000-000000000002"];
  insert.bind(ids[0], day(29)).run();
  insert.bind(ids[1], day(30)).run();
  await worker.scheduled({}, { DB: db });
  assert.deepEqual(db.rows().map(row => row.installation_id), [ids[0]]);
  db.close();
});
