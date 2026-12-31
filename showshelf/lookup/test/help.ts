// A pretend App Store, a pretend Claude and a pretend Upstash. Nothing here leaves the machine.
import { execFile, execFileSync, spawn } from "node:child_process";
import { createPrivateKey, sign } from "node:crypto";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { createServer, type IncomingMessage, type ServerResponse } from "node:http";
import type { AddressInfo } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { promisify } from "node:util";

export const sample = () => JSON.parse(readFileSync(new URL("show.json", import.meta.url), "utf8"));

// --- the App Store ---

export type Store = { root: Buffer; sign: (payload: object, header?: object) => string; close: () => void };

/** A root, an intermediate and a leaf with the marks Apple puts on its own. */
export function store(options: { marks?: boolean } = {}): Store {
  const dir = mkdtempSync(join(tmpdir(), "lookup-certs-"));
  const at = (f: string) => join(dir, f);
  const mark = (oid: string) => (options.marks === false ? "" : `${oid}=ASN1:NULL\n`);
  writeFileSync(at("ext"), `[root]\nbasicConstraints=critical,CA:TRUE\n[mid]\nbasicConstraints=critical,CA:TRUE\n${mark("1.2.840.113635.100.6.2.1")}[leaf]\nbasicConstraints=critical,CA:FALSE\n${mark("1.2.840.113635.100.6.11.1")}`);
  const run = (...args: string[]) => execFileSync("openssl", args, { stdio: "pipe" });
  for (const [name, by] of [["root", "root"], ["mid", "root"], ["leaf", "mid"]] as const) {
    run("ecparam", "-name", "prime256v1", "-genkey", "-noout", "-out", at(`${name}.key`));
    run("req", "-new", "-key", at(`${name}.key`), "-subj", `/CN=Pretend ${name}`, "-out", at(`${name}.csr`));
    run("x509", "-req", "-in", at(`${name}.csr`), "-days", "3650", "-extfile", at("ext"), "-extensions", name, "-outform", "der", "-out", at(`${name}.der`),
      ...(name === by ? ["-signkey", at(`${name}.key`)] : ["-CA", at(`${by}.pem`), "-CAkey", at(`${by}.key`), "-CAcreateserial"]));
    run("x509", "-inform", "der", "-in", at(`${name}.der`), "-out", at(`${name}.pem`));
  }
  const der = (n: string) => readFileSync(at(`${n}.der`));
  const key = createPrivateKey(readFileSync(at("leaf.key")));
  const x5c = ["leaf", "mid", "root"].map((n) => der(n).toString("base64"));
  const part = (o: object) => Buffer.from(JSON.stringify(o)).toString("base64url");
  return {
    root: der("root"),
    sign(payload, header = {}) {
      const text = `${part({ alg: "ES256", x5c, ...header })}.${part(payload)}`;
      return `${text}.${sign("sha256", Buffer.from(text), { key, dsaEncoding: "ieee-p1363" }).toString("base64url")}`;
    },
    close: () => rmSync(dir, { recursive: true }),
  };
}

export const rules = { bundleId: "example.shelf", productId: "example.shelf.unlock", appleAppId: 1234567890, allowSandbox: false };
export const transaction = (changes: object = {}) => ({
  transactionId: "700000000000001", originalTransactionId: "700000000000001", bundleId: rules.bundleId, productId: rules.productId,
  type: "Non-Consumable", inAppOwnershipType: "PURCHASED", environment: "Production", purchaseDate: Date.now() - 1000, signedDate: Date.now(), ...changes,
});

// --- small servers ---

async function listen(handler: (req: IncomingMessage, res: ServerResponse) => void) {
  const server = createServer(handler);
  await new Promise<void>((done) => server.listen(0, "127.0.0.1", done));
  return {
    url: `http://127.0.0.1:${(server.address() as AddressInfo).port}`,
    close: () => { server.closeAllConnections(); return new Promise<void>((done) => server.close(() => done())); },
  };
}
const all = async (req: IncomingMessage) => { const c: Buffer[] = []; for await (const x of req) c.push(x as Buffer); return Buffer.concat(c).toString("utf8"); };

/** Runs a Request -> Response handler as the host does, with `request.signal` aborted when the caller hangs up. */
export const host = (handler: (r: Request) => Promise<Response>) => listen((req, res) => {
  const gone = new AbortController();
  res.on("close", () => { if (!res.writableEnded) gone.abort(); });
  const headers = new Headers();
  for (const [k, v] of Object.entries(req.headers)) if (v !== undefined) headers.set(k, String(v));
  const init: RequestInit = { method: req.method!, headers, signal: gone.signal };
  if (req.method === "POST") Object.assign(init, { body: ReadableStream.from(req), duplex: "half" });
  void handler(new Request(`http://${req.headers.host}${req.url}`, init)).then(async (r) => {
    res.writeHead(r.status, Object.fromEntries(r.headers));
    res.end(Buffer.from(await r.arrayBuffer()));
  });
});

// --- Claude ---

export type Asked = { headers: IncomingMessage["headers"]; url: string; body: any };
type Turn = { status?: number; headers?: Record<string, string>; body?: object } | "hang" | "drop";

export const message = (answer: unknown, changes: object = {}) => ({
  body: {
    id: "msg_pretend", type: "message", role: "assistant", model: "pretend", stop_reason: "end_turn", stop_sequence: null,
    content: [{ type: "text", text: typeof answer === "string" ? answer : JSON.stringify(answer) }],
    usage: { input_tokens: 700, output_tokens: 300, cache_creation_input_tokens: 0, cache_read_input_tokens: 2000 }, ...changes,
  },
});
export const apiError = (status: number, type: string, headers: Record<string, string> = {}) =>
  ({ status, headers, body: { type: "error", error: { type, message: "pretend" } } });

/** Answers with `turns` in order, then goes on repeating the last one. */
export async function claude() {
  const asked: Asked[] = [];
  const state = { turns: [] as Turn[], hungUp: 0 };
  const server = await listen(async (req, res) => {
    asked.push({ headers: req.headers, url: req.url!, body: JSON.parse(await all(req)) });
    const turn = state.turns.length > 1 ? state.turns.shift()! : state.turns[0]!;
    if (turn === "hang") { res.on("close", () => state.hungUp++); return; }
    if (turn === "drop") { res.destroy(); return; }
    res.writeHead(turn.status ?? 200, { "content-type": "application/json", ...turn.headers });
    res.end(JSON.stringify(turn.body));
  });
  return { ...server, asked, state };
}

// --- Upstash ---

const run = promisify(execFile);

/** A real Redis behind the REST form Upstash uses, so the scripts themselves are tested. Null when Redis is not installed. */
export async function upstash(token: string) {
  try { execFileSync("redis-server", ["--version"], { stdio: "pipe" }); } catch {
    if (process.env.CI) throw new Error("redis-server must be installed in CI");
    return null;
  }
  const dir = mkdtempSync(join(tmpdir(), "lookup-redis-")), socket = join(dir, "s");
  const redis = spawn("redis-server", ["--port", "0", "--unixsocket", socket, "--save", "", "--dir", dir], { stdio: "ignore" });
  const command = async (...args: string[]) => (await run("redis-cli", ["-s", socket, ...args])).stdout.trim();
  for (let i = 0; ; i++) {
    try { if (await command("PING") === "PONG") break; } catch { /* not up yet */ }
    if (i > 100) throw new Error("redis did not start");
    await new Promise((r) => setTimeout(r, 50));
  }
  const server = await listen(async (req, res) => {
    const reply = (status: number, body: object) => { res.writeHead(status, { "content-type": "application/json" }); res.end(JSON.stringify(body)); };
    if (req.headers.authorization !== `Bearer ${token}`) return reply(401, { error: "Unauthorized" });
    const out = await command(...(JSON.parse(await all(req)) as string[]));
    if (/^-?\d+$/.test(out)) reply(200, { result: Number(out) }); else reply(400, { error: out });
  });
  return {
    url: server.url, command,
    close: async () => {
      await server.close();
      const stopped = new Promise((r) => redis.once("exit", r));
      redis.kill(); await stopped; rmSync(dir, { recursive: true, force: true });
    },
  };
}
