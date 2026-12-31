import { readFileSync } from "node:fs";
import { Environment, SignedDataVerifier } from "@apple/app-store-server-library";

// Written out one by one so the host's bundler sees each file.
const appleRoots = () => [
  readFileSync(new URL("../certs/AppleRootCA-G3.cer", import.meta.url)),
  readFileSync(new URL("../certs/AppleRootCA-G2.cer", import.meta.url)),
  readFileSync(new URL("../certs/AppleIncRootCertificate.cer", import.meta.url)),
];

export type PurchaseRules = {
  bundleId: string; productId: string;
  /** The app's number in App Store Connect. Without it only sandbox purchases can be checked. */
  appleAppId?: number;
  allowSandbox: boolean;
};

/** Returns the original transaction id of a good purchase of the unlock, or null. Never goes online. */
export function purchaseChecker(rules: PurchaseRules, roots: Buffer[] = appleRoots()) {
  const verifiers: SignedDataVerifier[] = [];
  // Only these two. The library's Xcode and local-testing environments skip the signature.
  if (rules.appleAppId !== undefined) verifiers.push(new SignedDataVerifier(roots, false, Environment.PRODUCTION, rules.bundleId, rules.appleAppId));
  if (rules.allowSandbox) verifiers.push(new SignedDataVerifier(roots, false, Environment.SANDBOX, rules.bundleId));

  return async (signed: string): Promise<string | null> => {
    for (const verifier of verifiers) {
      try {
        const t = await verifier.verifyAndDecodeTransaction(signed);
        if (t.productId !== rules.productId || t.revocationDate !== undefined || !t.originalTransactionId) return null;
        return t.originalTransactionId;
      } catch { /* not signed by Apple, another app, or the other environment */ }
    }
    return null;
  };
}
