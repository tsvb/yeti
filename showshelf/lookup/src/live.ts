// The service as the host runs it, built from the host's settings. There is no way to run it here without the durable
// count: if the store is not set, every request is answered `unavailable`.
import { UpstashMeter } from "./meter.ts";
import { purchaseChecker } from "./purchase.ts";
import { reader } from "./reader.ts";
import { service } from "./service.ts";
import { readSettings } from "./settings.ts";

/** The host stops a request after 300 seconds (api/read.ts). Ours ends sooner, to leave time for giving the count back. */
const milliseconds = 280_000;

export function live(env: Record<string, string | undefined>) {
  const { settings: s, wrong } = readSettings(env);
  if (!s) {
    console.error(`Online lookup is off. Settings missing or not usable: ${wrong.join(", ")}`);
    return service(null);
  }
  return service({
    check: purchaseChecker(s.purchase),
    meter: new UpstashMeter({ ...s.store, limits: s.limits }),
    read: reader({ model: s.model, effort: s.effort, apiKey: s.apiKey, milliseconds }),
  });
}
