import { createHmac } from "node:crypto";

/** `callsPerDay` is per purchase and counts calls to the model, so one purchase cannot use up everyone's `perDay`. */
export type Limits = { perMonth: number; perDay: number; callsPerDay: number };
export type Count = "month" | "day" | "calls";
/** The names under which one show was counted. */
export type Ticket = Record<Count, string>;
export type Refused = { ok: false; limit: Count; retryAfter: number };
export type Taken = { ok: true; left: number; ticket: Ticket } | Refused;

/**
 * Counts shows per purchase and month, shows per day, and model calls per purchase and day. Checking and counting are
 * one step, so requests side by side can never pass a limit together.
 */
export interface Meter {
  /** Counts one show and its first call to the model. */
  take(purchase: string, now: Date): Promise<Taken>;
  /** Counts one more call for the same show. */
  again(ticket: Ticket, now: Date): Promise<{ ok: true } | Refused>;
  /** Takes one off each count named. */
  giveBack(ticket: Ticket, counts: Count[]): Promise<void>;
}

const ends = (now: Date) => {
  const y = now.getUTCFullYear(), m = now.getUTCMonth(), d = now.getUTCDate();
  return { month: Date.UTC(y, m + 1, 1), day: Date.UTC(y, m, d + 1) };
};
const seconds = (until: number, now: Date) => Math.max(1, Math.ceil((until - now.getTime()) / 1000));
const refuse = (limit: Count, now: Date): Refused =>
  ({ ok: false, limit, retryAfter: seconds(limit === "month" ? ends(now).month : ends(now).day, now) });

/** The purchase id is only ever stored hashed. The month or day is part of it, so two of them cannot be linked either. */
export function ticketFor(purchase: string, key: string, now: Date): Ticket {
  const day = now.toISOString().slice(0, 10), month = day.slice(0, 7);
  const id = (period: string) => createHmac("sha256", key).update(`${period}\n${purchase}`).digest("hex");
  return { month: `lookup:month:${month}:${id(month)}`, day: `lookup:day:${day}`, calls: `lookup:calls:${day}:${id(day)}` };
}

/** For tests only: each copy of the service would have its own counts. */
export class MemoryMeter implements Meter {
  counts = new Map<string, number>();
  private limits: Limits; private key: string;
  constructor(limits: Limits, key = "local") { this.limits = limits; this.key = key; }
  private at(k: string) { return this.counts.get(k) ?? 0; }
  async take(purchase: string, now: Date): Promise<Taken> {
    const { perMonth, perDay, callsPerDay } = this.limits, ticket = ticketFor(purchase, this.key, now);
    if (this.at(ticket.month) >= perMonth) return refuse("month", now);
    if (this.at(ticket.calls) >= callsPerDay) return refuse("calls", now);
    if (this.at(ticket.day) >= perDay) return refuse("day", now);
    for (const k of Object.values(ticket)) this.counts.set(k, this.at(k) + 1);
    return { ok: true, left: perMonth - this.at(ticket.month), ticket };
  }
  async again(t: Ticket, now: Date) {
    if (this.at(t.calls) >= this.limits.callsPerDay) return refuse("calls", now);
    this.counts.set(t.calls, this.at(t.calls) + 1);
    return { ok: true } as const;
  }
  async giveBack(t: Ticket, counts: Count[]) {
    for (const c of counts) this.counts.set(t[c], Math.max(0, this.at(t[c]) - 1));
  }
}

// Redis runs a script as one step. Returns shows left this month, or which limit was reached.
const reached: Record<string, Count> = { "-1": "month", "-2": "calls", "-3": "day" };
const takeScript = `
for i = 1, 3 do
  if tonumber(redis.call('GET', KEYS[i]) or '0') >= tonumber(ARGV[i]) then return -i end
end
for i = 1, 3 do redis.call('INCR', KEYS[i]) redis.call('EXPIRE', KEYS[i], ARGV[i + 3]) end
return tonumber(ARGV[1]) - tonumber(redis.call('GET', KEYS[1]))`;
const againScript = `
if tonumber(redis.call('GET', KEYS[1]) or '0') >= tonumber(ARGV[1]) then return -2 end
redis.call('INCR', KEYS[1]) redis.call('EXPIRE', KEYS[1], ARGV[2])
return 0`;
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
    const month = seconds(end.month, now) + 3600, day = seconds(end.day, now) + 3600;
    const left = await this.run(takeScript, [ticket.month, ticket.calls, ticket.day],
      [limits.perMonth, limits.callsPerDay, limits.perDay, month, day, day]);
    const limit = reached[left];
    return limit ? refuse(limit, now) : { ok: true, left, ticket };
  }
  async again(t: Ticket, now: Date) {
    const answer = await this.run(againScript, [t.calls], [this.o.limits.callsPerDay, seconds(ends(now).day, now) + 3600]);
    return answer < 0 ? refuse("calls", now) : { ok: true } as const;
  }
  async giveBack(t: Ticket, counts: Count[]) { await this.run(giveBackScript, counts.map((c) => t[c]), []); }
}
