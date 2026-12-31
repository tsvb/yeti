import { createHmac } from "node:crypto";

export type Limits = { perMonth: number; perDay: number };
export type Ticket = { month: string; day: string };
export type Taken =
  | { ok: true; left: number; ticket: Ticket }
  | { ok: false; why: "allowanceUsed" | "busy"; retryAfter: number };

/** Counts shows. `take` both checks and counts in one step, so requests side by side can never pass a limit together. */
export interface Meter {
  take(purchase: string, now: Date): Promise<Taken>;
  /** Undoes one `take`. `day: false` leaves the service's daily count as it is, because the model was paid for. */
  giveBack(ticket: Ticket, day: boolean): Promise<void>;
}

const ends = (now: Date) => {
  const y = now.getUTCFullYear(), m = now.getUTCMonth(), d = now.getUTCDate();
  return { month: Date.UTC(y, m + 1, 1), day: Date.UTC(y, m, d + 1) };
};
const seconds = (until: number, now: Date) => Math.max(1, Math.ceil((until - now.getTime()) / 1000));
const refuse = (why: "allowanceUsed" | "busy", now: Date): Taken =>
  ({ ok: false, why, retryAfter: seconds(why === "busy" ? ends(now).day : ends(now).month, now) });

/** The purchase id is only ever stored like this. The month is part of it, so two months cannot be linked either. */
export function ticketFor(purchase: string, key: string, now: Date): Ticket {
  const iso = now.toISOString(), month = iso.slice(0, 7);
  const id = createHmac("sha256", key).update(`${month}\n${purchase}`).digest("hex");
  return { month: `lookup:month:${month}:${id}`, day: `lookup:day:${iso.slice(0, 10)}` };
}

/** For tests and the local server only: each copy of the service would have its own counts. */
export class MemoryMeter implements Meter {
  counts = new Map<string, number>();
  private limits: Limits; private key: string;
  constructor(limits: Limits, key = "local") { this.limits = limits; this.key = key; }
  async take(purchase: string, now: Date): Promise<Taken> {
    const ticket = ticketFor(purchase, this.key, now);
    const month = this.counts.get(ticket.month) ?? 0, day = this.counts.get(ticket.day) ?? 0;
    if (month >= this.limits.perMonth) return refuse("allowanceUsed", now);
    if (day >= this.limits.perDay) return refuse("busy", now);
    this.counts.set(ticket.month, month + 1).set(ticket.day, day + 1);
    return { ok: true, left: this.limits.perMonth - month - 1, ticket };
  }
  async giveBack(t: Ticket, day: boolean) {
    for (const k of day ? [t.month, t.day] : [t.month]) this.counts.set(k, Math.max(0, (this.counts.get(k) ?? 0) - 1));
  }
}

// Redis runs a script as one step. Returns shows left this month, -1 for no allowance, -2 for the daily limit.
const takeScript = `
local month = tonumber(redis.call('GET', KEYS[1]) or '0')
local day = tonumber(redis.call('GET', KEYS[2]) or '0')
if month >= tonumber(ARGV[1]) then return -1 end
if day >= tonumber(ARGV[2]) then return -2 end
redis.call('INCR', KEYS[1]) redis.call('EXPIRE', KEYS[1], ARGV[3])
redis.call('INCR', KEYS[2]) redis.call('EXPIRE', KEYS[2], ARGV[4])
return tonumber(ARGV[1]) - month - 1`;
// DECR keeps the expiry. A count that has already expired is not brought back.
const giveBackScript = `
for _, k in ipairs(KEYS) do
  if tonumber(redis.call('GET', k) or '0') > 0 then redis.call('DECR', k) end
end
return 0`;

/** Upstash Redis over its REST interface: one command per POST, as a JSON list. */
export class UpstashMeter implements Meter {
  private o: { url: string; token: string; key: string; limits: Limits };
  constructor(o: { url: string; token: string; key: string; limits: Limits }) { this.o = o; }

  private async run(script: string, keys: string[], args: number[]): Promise<number> {
    const response = await fetch(this.o.url, {
      method: "POST", headers: { Authorization: `Bearer ${this.o.token}`, "Content-Type": "application/json" },
      body: JSON.stringify(["EVAL", script, String(keys.length), ...keys, ...args.map(String)]),
      signal: AbortSignal.timeout(5000), redirect: "error",
    });
    const body = (await response.json()) as { result?: unknown };
    if (!response.ok || typeof body.result !== "number") throw new Error(`meter answered ${response.status}`);
    return body.result;
  }

  async take(purchase: string, now: Date): Promise<Taken> {
    const { limits, key } = this.o, ticket = ticketFor(purchase, key, now), end = ends(now);
    // An hour longer than needed, so a show counted at midnight can still be given back.
    const left = await this.run(takeScript, [ticket.month, ticket.day],
      [limits.perMonth, limits.perDay, seconds(end.month, now) + 3600, seconds(end.day, now) + 3600]);
    return left === -1 ? refuse("allowanceUsed", now) : left === -2 ? refuse("busy", now) : { ok: true, left, ticket };
  }
  async giveBack(t: Ticket, day: boolean) { await this.run(giveBackScript, day ? [t.month, t.day] : [t.month], []); }
}
