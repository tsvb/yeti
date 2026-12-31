import type { Count, Meter, Refused, Taken } from "./meter.ts";
import { ReadError, type Reader, type Spent } from "./reader.ts";
import { checkRequest, maxBytes, RequestError, type ShowRequest } from "./request.ts";

type Code = "badRequest" | "notUnlocked" | "tooLarge" | "allowanceUsed" | "busy" | "unavailable";
const statusOf: Record<Code, number> = { badRequest: 400, notUnlocked: 401, tooLarge: 413, allowanceUsed: 429, busy: 429, unavailable: 503 };

/** One line per request. Numbers and fixed words only: nothing the customer sent and nothing the model wrote. */
export type LogLine = {
  status: number; error?: Code; why?: string; provider?: number; ms: number;
  bytes: number; files: number; notes: number; dropped?: number; giveBackFailed?: true;
} & Spent;

export type Parts = {
  check: (signed: string) => Promise<string | null>;
  meter: Meter; read: Reader;
};

class Stop extends Error {
  code: Code; why: string; retryAfter: number | undefined;
  constructor(code: Code, why: string, retryAfter?: number) {
    super(code); this.code = code; this.why = why; this.retryAfter = retryAfter;
  }
}

const headers = { "Cache-Control": "no-store", "X-Content-Type-Options": "nosniff" };
const failed = (code: Code, retryAfter?: number) =>
  Response.json({ error: code }, { status: statusOf[code], headers: { ...headers, ...(retryAfter ? { "Retry-After": String(retryAfter) } : {}) } });

/** Reads at most the allowed size, whatever the headers claim. */
async function body(request: Request, line: LogLine): Promise<Buffer> {
  if (Number(request.headers.get("content-length")) > maxBytes) throw new Stop("tooLarge", "size");
  const chunks: Uint8Array[] = [];
  try {
    if (request.body) for await (const chunk of request.body) {
      line.bytes += chunk.byteLength;
      if (line.bytes > maxBytes) throw new Stop("tooLarge", "size");
      chunks.push(chunk);
    }
  } catch (e) { throw e instanceof Stop ? e : new Stop("badRequest", "body"); }
  return Buffer.concat(chunks);
}

function parse(raw: Buffer): ShowRequest {
  let json: unknown;
  try { json = JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(raw)); } catch { throw new Stop("badRequest", "json"); }
  try { return checkRequest(json); } catch (e) {
    if (e instanceof RequestError) throw new Stop(e.code, "request");
    throw e;
  }
}

/** `parts` is null while a setting is missing: every request is then `unavailable`. */
export function service(parts: Parts | null, log = (line: LogLine) => console.log(JSON.stringify(line))) {
  async function answer(request: Request, line: LogLine): Promise<Response> {
    if (!["/v1/read", "/api/read"].includes(new URL(request.url).pathname) || request.method !== "POST") throw new Stop("badRequest", "address");
    if (!parts) throw new Stop("unavailable", "settings");

    const raw = await body(request, line);
    const signed = /^Bearer ([\w-]+\.[\w-]+\.[\w-]+)$/i.exec(request.headers.get("authorization") ?? "")?.[1];
    const purchase = signed && signed.length <= 16_384 ? await parts.check(signed) : null;
    if (!purchase) throw new Stop("notUnlocked", "purchase");
    const show = parse(raw);
    line.files = show.files.length; line.notes = show.notes.length;
    if (request.signal.aborted) throw new Stop("unavailable", "left");

    const limit = (r: Refused) => new Stop(r.limit === "month" ? "allowanceUsed" : "busy", `${r.limit}Limit`, r.retryAfter);
    let taken: Taken;
    try { taken = await parts.meter.take(purchase, new Date()); } catch { throw new Stop("unavailable", "meter"); }
    if (!taken.ok) throw limit(taken);
    const { ticket, left } = taken;

    let counted = 1;
    const again = async () => {
      let more;
      try { more = await parts.meter.again(ticket, new Date()); } catch { throw new Stop("unavailable", "meter"); }
      if (!more.ok) throw limit(more);
      counted++;
    };

    try {
      const { answer, dropped } = await parts.read(show, line, request.signal, again);
      line.dropped = dropped;
      return Response.json({ version: 1, ...answer, allowance: { left } }, { headers });
    } catch (e) {
      const why = e instanceof ReadError || e instanceof Stop ? e.why : "error";
      // A caller who hangs up keeps every count: otherwise hanging up would be a way to read without limit.
      if (why !== "left") {
        const back: Count[] = ["month"];
        // The other two protect the bill. A call is given back only when the provider itself turned it down: after a
        // timeout or a lost connection nobody knows whether it was paid for.
        const turnedDown = e instanceof ReadError && e.status >= 400 && e.status !== 408 && e.status !== 504 && counted > line.calls;
        if (turnedDown) back.push("calls");
        if (turnedDown && line.calls === 0) back.push("day");
        try { await parts.meter.giveBack(ticket, back); } catch { line.giveBackFailed = true; }
      }
      if (e instanceof Stop) throw e;
      if (e instanceof ReadError) line.provider = e.status;
      throw e instanceof ReadError && why === "busy" ? new Stop("busy", why, e.retryAfter) : new Stop("unavailable", why);
    }
  }

  return async (request: Request): Promise<Response> => {
    const start = performance.now();
    const line: LogLine = { status: 200, ms: 0, bytes: 0, files: 0, notes: 0, calls: 0, in: 0, cacheWrite: 0, cacheRead: 0, out: 0 };
    let response: Response;
    try { response = await answer(request, line); } catch (e) {
      const stop = e instanceof Stop ? e : new Stop("unavailable", "unexpected");
      response = failed(stop.code, stop.retryAfter);
      line.error = stop.code; line.why = stop.why;
    }
    line.status = response.status; line.ms = Math.round(performance.now() - start);
    log(line);
    return response;
  };
}
