import type { Limits } from "./meter.ts";
import type { PurchaseRules } from "./purchase.ts";

const efforts = ["low", "medium", "high", "xhigh", "max"] as const;
export type Effort = (typeof efforts)[number];
export type Settings = {
  model: string; effort: Effort; apiKey: string;
  purchase: PurchaseRules; limits: Limits;
  store: { url: string; token: string; key: string };
};

/** Reads the host's settings. `wrong` lists the names, never the values, of those missing or unusable. */
export function readSettings(env: Record<string, string | undefined>): { settings?: Settings; wrong: string[] } {
  const wrong: string[] = [];
  const get = (...names: string[]) => names.map((n) => env[n]?.trim()).find(Boolean);
  const need = (...names: string[]) => get(...names) ?? (wrong.push(names[0]!), "");
  const count = (name: string, digits = 9) => {
    const v = need(name);
    if (v && (!/^[1-9]\d*$/.test(v) || v.length > digits)) wrong.push(name);
    return Number(v);
  };
  const sandbox = get("LOOKUP_ALLOW_SANDBOX");
  if (sandbox && !["yes", "no"].includes(sandbox)) wrong.push("LOOKUP_ALLOW_SANDBOX");
  const allowSandbox = sandbox === "yes";
  const effort = efforts.find((e) => e === (get("LOOKUP_EFFORT") ?? "medium"));
  if (!effort) wrong.push("LOOKUP_EFFORT");
  const appleAppId = get("LOOKUP_APPLE_APP_ID") || !allowSandbox ? count("LOOKUP_APPLE_APP_ID", 15) : undefined;
  const key = need("LOOKUP_ID_KEY");
  if (key && key.length < 32) wrong.push("LOOKUP_ID_KEY");
  const url = need("UPSTASH_REDIS_REST_URL", "KV_REST_API_URL");
  if (url && !URL.canParse(url)) wrong.push("UPSTASH_REDIS_REST_URL");

  const perMonth = count("LOOKUP_MONTHLY_LIMIT"), perDay = count("LOOKUP_DAILY_LIMIT");
  // One purchase gets a tenth of the day unless set otherwise, and never the whole of it. Two, so a retry fits.
  const callsPerDay = get("LOOKUP_DAILY_CALLS_PER_PURCHASE") ? count("LOOKUP_DAILY_CALLS_PER_PURCHASE") : Math.max(2, Math.floor(perDay / 10));
  if (get("LOOKUP_DAILY_CALLS_PER_PURCHASE") && callsPerDay >= perDay) wrong.push("LOOKUP_DAILY_CALLS_PER_PURCHASE");

  const settings: Settings = {
    model: need("LOOKUP_MODEL"), effort: effort ?? "medium", apiKey: need("ANTHROPIC_API_KEY"),
    purchase: {
      bundleId: need("LOOKUP_BUNDLE_ID"), productId: need("LOOKUP_PRODUCT_ID"), allowSandbox,
      ...(appleAppId === undefined ? {} : { appleAppId }),
    },
    limits: { perMonth, perDay, callsPerDay },
    store: { url, token: need("UPSTASH_REDIS_REST_TOKEN", "KV_REST_API_TOKEN"), key },
  };
  return wrong.length ? { wrong } : { settings, wrong };
}
