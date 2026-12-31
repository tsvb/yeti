import assert from "node:assert/strict";
import { after, test } from "node:test";
import { purchaseChecker } from "../src/purchase.ts";
import { rules, store, transaction } from "./help.ts";

const apple = store(), stranger = store(), unmarked = store({ marks: false });
after(() => [apple, stranger, unmarked].forEach((s) => s.close()));
const check = purchaseChecker(rules, [apple.root]);
const id = transaction().originalTransactionId;

test("a good purchase gives its original transaction id", async () => {
  assert.equal(await check(apple.sign(transaction({ transactionId: "8" }))), id);
});

test("everything else is not unlocked", async () => {
  const signed = apple.sign(transaction()), [head, body, end] = signed.split(".") as [string, string, string];
  const other = Buffer.from(JSON.stringify(transaction({ originalTransactionId: "999" }))).toString("base64url");
  const no: Record<string, string> = {
    "another app": apple.sign(transaction({ bundleId: "example.other" })),
    "another product": apple.sign(transaction({ productId: "example.shelf.tip" })),
    "refunded": apple.sign(transaction({ revocationDate: Date.now() - 5 })),
    "refunded at zero": apple.sign(transaction({ revocationDate: 0 })),
    "sandbox": apple.sign(transaction({ environment: "Sandbox" })),
    "made in Xcode": apple.sign(transaction({ environment: "Xcode" })),
    "local testing": apple.sign(transaction({ environment: "LocalTesting" })),
    "no id": apple.sign(transaction({ originalTransactionId: undefined })),
    "someone else's certificates": stranger.sign(transaction()),
    "certificates without Apple's marks": unmarked.sign(transaction()),
    "changed after signing": `${head}.${other}.${end}`,
    "no signature": `${head}.${body}.`,
    "no certificates": apple.sign(transaction(), { x5c: [] }),
    "certificates swapped in": stranger.sign(transaction(), JSON.parse(Buffer.from(head, "base64url").toString())),
    "nonsense": "a.b.c",
  };
  for (const [why, token] of Object.entries(no)) assert.equal(await check(token), null, why);
  assert.equal(await purchaseChecker({ ...rules, allowSandbox: true }, [unmarked.root])(unmarked.sign(transaction())), null, "marks are required even under a trusted root");
});

test("sandbox purchases pass only when the setting says so", async () => {
  const sandbox = apple.sign(transaction({ environment: "Sandbox" }));
  assert.equal(await purchaseChecker({ ...rules, allowSandbox: true }, [apple.root])(sandbox), id);
  const { appleAppId: _, ...noApp } = rules;
  const only = purchaseChecker({ ...noApp, allowSandbox: true }, [apple.root]);
  assert.equal(await only(sandbox), id);
  assert.equal(await only(apple.sign(transaction())), null);
  assert.equal(await purchaseChecker({ ...rules, allowSandbox: true }, [apple.root])(apple.sign(transaction({ environment: "Xcode" }))), null);
});

test("Apple's own root certificates load, and do not trust the pretend store", async () => {
  assert.equal(await purchaseChecker(rules)(apple.sign(transaction())), null);
});
