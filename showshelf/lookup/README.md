# Online lookup service

The small web service behind the app's optional online lookup. The app sends the text of one show (file and folder names, tags, notes). The service checks the purchase and the allowance, asks Claude to read the text, checks the reply and returns it. The contract is [`docs/LOOKUP.md`](../docs/LOOKUP.md).

**It is not live.** Nothing here runs until the owner follows the steps below, and the app shows no trace of the feature while its `LOOKUP_URL` is empty.

| File | Job |
|---|---|
| `prompt.md` | The model's instructions, used unchanged both live and for measuring |
| `src/request.ts` | Checks what the app sent |
| `src/message.ts` | Turns a request into the user message, with the show's text fenced off as data |
| `src/reader.ts` | Asks the model: structured output, cached instructions, refusal fallback, one retry for a badly shaped reply |
| `src/reply.ts` | The reply's shape, and the checks on what the model wrote |
| `src/purchase.ts` | Checks the signed App Store transaction without going online |
| `src/meter.ts` | The monthly allowance and the daily limit |
| `src/service.ts` | Puts these together: `Request` in, `Response` out |
| `api/read.ts` | The entry point on Vercel |

## Working on it

Node 22. Nothing in the tests leaves the machine: the App Store, Claude and the store are pretend ones.

```sh
npm ci
npm run check
npm test                                # needs openssl; redis-server too, or the Redis tests are skipped
npm run -s show-message < request.json  # prints exactly the user message for a request
```

## Settings

Enter these in the host's own settings page. **Never put a key in the repository or in a chat.** If one is missing or unusable, every request is answered `unavailable` and the host's log names the setting.

| Setting | Meaning |
|---|---|
| `LOOKUP_MODEL` | The model's name. There is no default. |
| `LOOKUP_EFFORT` | `low`, `medium`, `high`, `xhigh` or `max`. Default `medium`. The model must support the level. |
| `ANTHROPIC_API_KEY` | The Claude API key. Use one made only for this service. |
| `LOOKUP_BUNDLE_ID` | The app's bundle id |
| `LOOKUP_PRODUCT_ID` | The product id of the unlock |
| `LOOKUP_APPLE_APP_ID` | The app's Apple ID, the number in App Store Connect. Optional while sandbox purchases are allowed; without it only those pass. |
| `LOOKUP_ALLOW_SANDBOX` | `yes` accepts test purchases (TestFlight and sandbox). Default `no`. Test purchases are free, so never leave this on in public. |
| `LOOKUP_MONTHLY_LIMIT` | Shows per purchase per calendar month, UTC |
| `LOOKUP_DAILY_LIMIT` | Shows per day for the whole service, UTC. This is what caps the bill. |
| `LOOKUP_DAILY_CALLS_PER_PURCHASE` | Calls to the model per purchase per day, UTC. Default: a tenth of `LOOKUP_DAILY_LIMIT`, at least 2. Must be below `LOOKUP_DAILY_LIMIT`. |
| `LOOKUP_ID_KEY` | A random secret of at least 32 characters, from `openssl rand -hex 32`. Changing it starts every allowance again. |
| `UPSTASH_REDIS_REST_URL`, `UPSTASH_REDIS_REST_TOKEN` | The store for the counts. `KV_REST_API_URL` and `KV_REST_API_TOKEN` work too. |

## Putting it live on Vercel

1. **Claude API.** In the Claude Console, make a workspace for this service, set a monthly spend limit on it, and make an API key in it. Keep the key for step 4.
2. **Project.** In Vercel choose *Create New > Project* and import this repository. Set *Root Directory* to `showshelf/lookup` and leave the build settings alone: `vercel.json` holds them. Pick the branch to publish under *Settings > Git*. The first deployment answers `unavailable`, which is right.
3. **Store.** In the project's *Storage* tab add Upstash for Redis and connect it to *Production* only. That adds the store's settings. Turn eviction off in Upstash, or counts could be thrown away when it is full.
4. **Settings.** Under *Settings > Environment Variables* enter the rest of the table, for *Production* only, and mark the secrets as sensitive. Start with small limits.
5. **Deploy again.** Settings only reach new deployments.
6. **Check.** This must print `{"error":"notUnlocked"}`. If it prints `unavailable`, the log says which setting is missing.

   ```sh
   curl -s -X POST https://YOUR-ADDRESS/v1/read -d '{}'
   ```
7. **Try it** with a test build of the app and `LOOKUP_ALLOW_SANDBOX` set to `yes`. Then set it to `no` and deploy again.
8. **Turn the app on:** put the address in the app's `LOOKUP_URL` build setting and ship that build. Check first that the permission sheet and the privacy page match what is sent.

Every push to the published branch deploys again. To deploy only by hand, turn that off under *Settings > Git*.

## Turning it off at once

Do either one. No app update is needed, and the app must treat an unreachable service as "try later".

- **Vercel:** *Settings > General > Pause Project*. Callers get a 503 from Vercel. *Resume Project* undoes it.
- **Claude Console:** disable the API key. New reads fail as `unavailable` and cost nothing.

Removing a setting works too, but only after another deployment.

## Limits

- A show is counted before the model is called. The check and the count are one step inside Redis, so parallel requests can never pass a limit together: with 3 shows left and 20 requests at once, exactly 3 are read and 17 get `allowanceUsed`.
- The same step counts each purchase's calls to the model that day. When they are used up the answer is `busy` until the next day (UTC). A second try after a badly shaped reply is a second call, counted before it is made; if none is left, there is no second try. This keeps one purchase from using up the whole service's day, by failing again and again or otherwise. It also bounds a big library: with the default, one customer can read about a tenth of the daily limit in a day, and the rest on the days after.
- If the read fails, the monthly allowance is given back. The day's count and the call are given back only when the provider turned the call down with an error, so nothing was paid for. A refusal, a cut-off or badly shaped reply, a timeout and a lost connection stay counted.
- A caller who hangs up stops the model call, but every count stays. Otherwise hanging up would be a way to read without limit.
- If the service is stopped in the middle of a read, that show stays counted.
- One show is one model call, or two when the first reply had the wrong shape. Nothing else is tried again. The daily limit counts shows, so allow for twice as many calls at worst. The spend limit from step 1 is the second line of defense.
- If the store does not answer, nothing is read.

## What is kept and logged

- **Store:** for each purchase, one count per month under a keyed hash (HMAC-SHA256) of the original transaction id and the month; one count of calls per day under such a hash of the id and the day; and one count per day for the service. Each expires an hour after its month or day ends.
- **Log:** one line per request, with status, fixed words for the reason, time, sizes and token counts. Never text, replies, the token or an address. The host keeps its own request log, which can include callers' addresses; see its settings.
- **Nothing else.** The model provider may keep requests for up to 30 days.

`in`, `cacheWrite`, `cacheRead` and `out` in the log are the token counts for a show; `calls` is the number of finished model calls.

## The purchase check

It uses Apple's `@apple/app-store-server-library` with online checks off: the certificate chain up to Apple's root, the signature, the bundle id, the product id, the environment, and no revocation date. Being offline has a limit: a transaction the app fetched *before* a refund still passes, because only a newly signed one carries the revocation. In the same way, a transaction that is shared or stolen passes for whoever holds it. All of them count as one purchase, so together they get one monthly allowance and one day's calls, whatever the number of people or devices.

The root certificates in `certs/` came from <https://www.apple.com/certificateauthority/> on December 31, 2026. SHA-256 fingerprints:

| File | Fingerprint |
|---|---|
| `AppleIncRootCertificate.cer` | `B0:B1:73:0E:CB:C7:FF:45:05:14:2C:49:F1:29:5E:6E:DA:6B:CA:ED:7E:2C:68:C5:BE:91:B5:A1:10:01:F0:24` |
| `AppleRootCA-G2.cer` | `C2:B9:B0:42:DD:57:83:0E:7D:11:7D:AC:55:AC:8A:E1:94:07:D3:8E:41:D8:8F:32:15:BC:3A:89:04:44:A0:50` |
| `AppleRootCA-G3.cer` | `63:34:3A:BF:B8:9A:6A:03:EB:B5:7E:9B:3F:5F:A7:BE:7C:4F:5C:75:6F:30:17:B3:A8:C4:88:C3:65:3E:91:79` |

Compare them with `openssl x509 -inform der -in certs/AppleRootCA-G3.cer -noout -fingerprint -sha256`.
