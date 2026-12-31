# Online lookup

An optional reader for shows the sorter is unsure about. The owner approved it on 12/31/2026 on these terms, which are not a builder's to change:

- **Off until the customer turns it on.** A plain sheet says what is sent, to whom and for how long it is kept, and takes a clear yes first. It can be turned off at any time.
- **Only shows with an open question** (`!isSorted`) are sent, for good: the owner's decision, 12/31/2026. Shows the app is sure of are not. `--every` in the two commands below is a measuring tool for made-up shows only; the app has no such setting.
- **Only text is sent:** file and folder names below the chosen folder, song lengths, tags and text notes. Never audio, artwork, the path above the chosen folder, account names, device names or the customer's own corrections.
- **No other lookup.** The service reads only what it was sent. It has no web access and no catalog, and calls no setlist or archive site.
- **Nothing is live until the owner puts it live.** The address is the build setting `LOOKUP_URL`. While that is empty, which is how it is committed, the app shows no trace of the feature and sends nothing.

## Pieces
| Piece | Where | Job |
|---|---|---|
| Engine | `Sources/ShowKit/Lookup` | Makes the request for one show; checks the reply; merges it into the `SortedShow` |
| Command line | `showsort lookup-ask`, `showsort lookup-merge` | The same two steps on files, for measuring |
| Service | `lookup/` (TypeScript, outside the app) | Checks the purchase and the allowance, asks the model, returns the reply |
| App | `App/Shared/Lookup`, a settings page, the "Needs a look" page | Permission, sending, progress, showing the result |

## Request: `POST {LOOKUP_URL}/v1/read`
One show per request. `Authorization: Bearer <signed StoreKit transaction for the unlock>`. JSON, at most 200 KB.
```json
{
  "version": 1,
  "folders": ["Box 3/gd77-05-08/d1", "Box 3/gd77-05-08/d2"],
  "nearby": ["Box 3/gd77-05-09"],
  "files": [{ "n": 1, "path": "Box 3/gd77-05-08/d1/t01.flac", "seconds": 312,
              "tags": { "title": "Track 1", "album": "…" } }],
  "notes": [{ "path": "Box 3/gd77-05-08/info.txt", "text": "…", "cut": false }],
  "asking": ["band", "venue"]
}
```
`files` are the audio files in the sorter's order, `n` from 1. A tag that is the same on every file is sent once, in `sharedTags`.
`nearby` is at most 12 names of neighboring folders. Notes are cut at 24 KB each and 60 KB together, and `cut` says so. `asking` lists the open topics, by their names in `Question.Topic`.
Tag values are always strings, numbers included (`"track": "3"`). `sharedTags`, `nearby`, `notes`, `asking`, and a file's `seconds` and `tags` may be left out.
A field not named here is refused as `badRequest`, so nothing extra can be sent by mistake.
Going over a limit is `tooLarge`: 400 files, 400 folders, 50 notes, 40 tags in one set, 24 KB in one tag, 64 bytes in a tag's name, 1 KB in one path.

## Reply: 200
```json
{
  "version": 1,
  "band":  { "value": "…", "basis": "stated", "quote": "gd77-05-08" },
  "date":  { "value": "1977-05-08", "basis": "stated", "quote": "gd77-05-08" },
  "place": { "venue": "…", "city": "…", "region": "…", "country": "…", "basis": "stated", "quote": "…" },
  "songs": [{ "file": 1, "title": "…", "basis": "stated", "quote": "…" }],
  "order": [1, 2, 3],
  "contains": "oneShow",
  "allowance": { "left": 480 }
}
```
- Any fact, and any part of `place`, may be `null`: the text does not say.
- `basis` is `stated` (the text says it, abbreviations included) or `guess` (worked out, or known from elsewhere).
- `quote` is copied exactly from one name, tag or note that was sent. It is always a string, and empty for a guess with nothing to quote.
- `songs` names every audio file exactly once, or is `null`. A file with several songs has their titles joined with ` > `. A song spread over several files has the same title on each.
- `order` holds every file number exactly once, or is `null`. With `notAShow`, every fact is `null`.
- Unknown date parts are `??`, as in `ShowDate.text`. `contains` is `oneShow`, `severalShows` or `notAShow`.

Errors: `{ "error": "<code>" }` with 400 `badRequest`, 401 `notUnlocked`, 413 `tooLarge`, 429 `allowanceUsed` or `busy` (with `Retry-After`), 503 `unavailable`. `allowanceUsed` and `busy` both carry `Retry-After`, in seconds.
`busy` can mean a short wait, or that today's calls are used up, by this purchase or by the whole service: then `Retry-After` runs to midnight UTC.

## What the engine does with a reply
A confident wrong answer is still the worst result, so the reply is evidence to be checked, never the truth.
1. A quote that is not in what was sent (ignoring case and spacing), or that does not support a date it is given for, makes that fact a guess.
2. `stated` and checked fills an open fact as `.likely`, never `.sure`, with "online lookup" in its evidence.
3. A guess never fills anything. It becomes the first suggested answer to the open question.
4. A reply that disagrees with a `.likely` or `.sure` fact asks the customer, showing both. The app's value stays, but it is `.unsure` until they answer, and the same reply merged again can't settle it.
   No question is asked when the reply quotes the app's own words and only writes them another way (another alphabet, initials spelled out). A `.likely` title one or two letters off is corrected from the same line.
   A `.likely` fact that rests on tags alone and is `null` in the reply is asked about too.
5. Songs are used only when every audio file is named exactly once. `severalShows` leaves the show open with a grouping question.
6. The customer's own corrections always win, and a later lookup never replaces them.

`Lookup.alternatives(before:after:)` gives what the reader replaced: `before` is the sorter's show, `after` the merged one. At most one entry for each of band, date, venue and songs, with `choices` [value now, the sorter's value] and no text. A fact with an open question, or one that was only completed, is not in it.

## What the service keeps
Per purchase, a count of shows read this month and a count of calls to the model today. Not the text, the reply, the address or a name. Logs hold sizes, times and status codes only.
The model provider may keep requests for up to 30 days; the permission sheet and the privacy page say so.
A monthly allowance per purchase, a daily limit of model calls per purchase and a daily limit for the whole service are settings, so a mistake or misuse cannot run up a bill.
