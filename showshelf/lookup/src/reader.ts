import { readFileSync } from "node:fs";
import Anthropic from "@anthropic-ai/sdk";
import { showMessage } from "./message.ts";
import type { ShowRequest } from "./request.ts";
import { answerSchema, checkAnswer, ShapeError, type Answer } from "./reply.ts";
import type { Effort } from "./settings.ts";

const prompt = readFileSync(new URL("../prompt.md", import.meta.url), "utf8");

// Room for thinking and about twice a long reply: hundreds of files, each with a title and a quote.
const maxTokens = 32_000;

export type Spent = { calls: number; in: number; cacheWrite: number; cacheRead: number; out: number };
export type Failure = "refused" | "cutOff" | "shape" | "busy" | "error" | "outOfTime" | "left";

export class ReadError extends Error {
  why: Failure; retryAfter: number;
  /** The provider's HTTP status, 0 when there was none. */
  status: number;
  constructor(why: Failure, status = 0, retryAfter = 30) {
    super(why); this.why = why; this.status = status; this.retryAfter = retryAfter;
  }
}

/** `again` is awaited before a second call to the model, and throws when there may not be one. */
export type Reader = (r: ShowRequest, spent: Spent, gone: AbortSignal, again: () => Promise<void>) => Promise<{ answer: Answer; dropped: number }>;

export function reader(o: { model: string; effort: Effort; apiKey: string; baseURL?: string; milliseconds: number }): Reader {
  // The SDK's own log could hold parts of a request, so it stays off. So do its retries: they would be calls to the model
  // that no count sees, and the app tries again later by itself.
  const client = new Anthropic({ apiKey: o.apiKey, logLevel: "off", maxRetries: 0, timeout: o.milliseconds, ...(o.baseURL ? { baseURL: o.baseURL } : {}) });

  return async (r, spent, gone, again) => {
    const outOfTime = AbortSignal.timeout(o.milliseconds);
    const signal = AbortSignal.any([gone, outOfTime]);
    const ask = async () => {
      const reply = await client.beta.messages.create({
        model: o.model, max_tokens: maxTokens,
        betas: ["server-side-fallback-2026-07-01"], fallbacks: "default",
        system: [{ type: "text", text: prompt, cache_control: { type: "ephemeral" } }],
        messages: [{ role: "user", content: showMessage(r) }],
        output_config: { effort: o.effort, format: { type: "json_schema", schema: answerSchema } },
      }, { signal });

      spent.calls++;
      // After a fallback the top-level numbers cover only the last attempt.
      for (const u of reply.usage.iterations?.length ? reply.usage.iterations : [reply.usage]) {
        spent.in += u.input_tokens; spent.out += u.output_tokens;
        spent.cacheWrite += u.cache_creation_input_tokens ?? 0; spent.cacheRead += u.cache_read_input_tokens ?? 0;
      }

      if (reply.stop_reason === "schema_enforcement_failed") throw new ShapeError("schema");
      if (reply.stop_reason === "refusal") throw new ReadError("refused", 200);
      if (reply.stop_reason !== "end_turn") throw new ReadError("cutOff", 200);
      const last = reply.content.filter((b) => b.type === "text").at(-1);
      let json: unknown;
      try { json = JSON.parse(last?.text ?? ""); } catch { throw new ShapeError("json"); }
      return checkAnswer(json, r, new Date());
    };

    try {
      try { return await ask(); } catch (e) {
        if (!(e instanceof ShapeError)) throw e;
        await again();
        return await ask();
      }
    } catch (e) {
      if (gone.aborted) throw new ReadError("left");
      if (outOfTime.aborted || e instanceof Anthropic.APIConnectionTimeoutError) throw new ReadError("outOfTime");
      if (e instanceof ShapeError) throw new ReadError("shape", 200);
      if (e instanceof Anthropic.APIError && (e.status === 429 || e.status === 529)) {
        const wait = Number(e.headers?.get("retry-after"));
        throw new ReadError("busy", e.status, wait >= 1 && wait <= 3600 ? Math.ceil(wait) : 30);
      }
      if (e instanceof Anthropic.APIError) throw new ReadError("error", e.status ?? 0);
      throw e;
    }
  };
}
