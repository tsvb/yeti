// npm run -s show-message < request.json
// Prints exactly the user message the service would send. prompt.md is the system prompt that goes with it.
import { checkRequest } from "./request.ts";
import { showMessage } from "./message.ts";

const chunks: Buffer[] = [];
for await (const c of process.stdin) chunks.push(c as Buffer);
try {
  process.stdout.write(showMessage(checkRequest(JSON.parse(Buffer.concat(chunks).toString("utf8")))));
} catch (e) {
  process.stderr.write(`${e instanceof Error ? e.message : e}\n`);
  process.exitCode = 1;
}
