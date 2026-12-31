import assert from "node:assert/strict";
import { after, test } from "node:test";
import { MemoryMeter, UpstashMeter, type Limits, type Meter } from "../src/meter.ts";
import { upstash } from "./help.ts";

const redis = await upstash("pretend-token");
after(() => redis?.close());
const now = new Date("2026-12-31T23:00:00Z");
const key = "k".repeat(32);
const kinds: Record<string, (limits: Limits) => Promise<Meter>> = {
  memory: async (limits) => new MemoryMeter(limits),
  ...(redis ? { redis: async (limits: Limits) => { await redis.command("FLUSHALL"); return new UpstashMeter({ url: redis.url, token: "pretend-token", key, limits }); } } : {}),
};

for (const [name, make] of Object.entries(kinds)) {
  test(`${name}: forty requests at once pass exactly the monthly allowance`, async () => {
    const meter = await make({ perMonth: 7, perDay: 100, callsPerDay: 50 });
    const all = await Promise.all(Array.from({ length: 40 }, () => meter.take("a", now)));
    assert.deepEqual(all.flatMap((t) => (t.ok ? [t.left] : [])).sort(), [0, 1, 2, 3, 4, 5, 6]);
    assert.ok(all.every((t) => t.ok || (t.limit === "month" && t.retryAfter === 3600)));
    assert.ok((await meter.take("b", now)).ok, "another purchase has its own allowance");
  });

  test(`${name}: many purchases at once pass exactly the daily limit`, async () => {
    const meter = await make({ perMonth: 5, perDay: 9, callsPerDay: 5 });
    const all = await Promise.all(Array.from({ length: 30 }, (_, i) => meter.take(`p${i}`, now)));
    assert.equal(all.filter((t) => t.ok).length, 9);
    assert.ok(all.every((t) => t.ok || (t.limit === "day" && t.retryAfter === 3600)));
    const refused = all.findIndex((t) => !t.ok), tomorrow = await meter.take(`p${refused}`, new Date("2027-01-01T00:00:01Z"));
    assert.ok(tomorrow.ok && tomorrow.left === 4, "a refused show was not counted, and a new day opens again");
  });

  test(`${name}: giving back undoes one count, and the daily one only when asked`, async () => {
    const meter = await make({ perMonth: 1, perDay: 2, callsPerDay: 9 });
    const one = await meter.take("a", now); assert.ok(one.ok);
    assert.ok(!(await meter.take("a", now)).ok);
    await meter.giveBack(one.ticket, ["month"]);
    const two = await meter.take("a", now); assert.ok(two.ok);
    await meter.giveBack(two.ticket, ["month"]);
    const three = await meter.take("a", now); assert.ok(!three.ok && three.limit === "day");
    await meter.giveBack(two.ticket, ["month", "day", "calls"]);
    await meter.giveBack(two.ticket, ["month", "day"]);
    const four = await meter.take("a", now); assert.ok(four.ok && four.left === 0, "never below zero");
  });

  test(`${name}: calls per purchase and day are one count, first calls and second ones, however many at once`, async () => {
    const meter = await make({ perMonth: 100, perDay: 100, callsPerDay: 6 });
    const first = await meter.take("a", now); assert.ok(first.ok);
    const more = await Promise.all(Array.from({ length: 30 }, (_, i) => (i % 2 ? meter.take("a", now) : meter.again(first.ticket, now))));
    assert.equal(more.filter((t) => t.ok).length, 5);
    assert.ok(more.every((t) => t.ok || (t.limit === "calls" && t.retryAfter === 3600)));
    assert.ok((await meter.take("b", now)).ok, "nobody else is held up");
    await meter.giveBack(first.ticket, ["calls"]);
    assert.ok((await meter.again(first.ticket, now)).ok);
    assert.ok((await meter.take("a", new Date("2027-01-01T00:00:01Z"))).ok, "a new day opens again");
  });
}

test("redis: only a keyed hash is stored, and every entry expires", { skip: !redis }, async () => {
  const meter = await kinds.redis!({ perMonth: 5, perDay: 5, callsPerDay: 5 });
  const t = await meter.take("700000000000001", now); assert.ok(t.ok);
  await meter.again(t.ticket, now);
  await meter.giveBack(t.ticket, ["month", "day", "calls"]);
  const keys = (await redis!.command("KEYS", "*")).split("\n").sort();
  assert.equal(keys.length, 3);
  assert.match(keys[0]!, /^lookup:calls:2026-12-31:[0-9a-f]{64}$/);
  assert.match(keys[1]!, /^lookup:day:2026-12-31$/);
  assert.match(keys[2]!, /^lookup:month:2026-12:[0-9a-f]{64}$/);
  assert.ok(!keys.join().includes("700000000000001"));
  for (const k of keys) { const left = Number(await redis!.command("TTL", k)); assert.ok(left > 7000 && left <= 7200, `${k} ${left}`); }
});

test("a store that refuses or is not there is an error, never a pass", async () => {
  const limits = { perMonth: 5, perDay: 5, callsPerDay: 5 };
  if (redis) await assert.rejects(new UpstashMeter({ url: redis.url, token: "wrong", key, limits }).take("a", now));
  await assert.rejects(new UpstashMeter({ url: "http://127.0.0.1:9", token: "x", key, limits }).take("a", now));
});
