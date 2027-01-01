# Show Shelf (working title): design

A paid Mac and iPhone player for live recordings people already own. Point it at a folder; it works out band,
date, venue, songs and order, finds duplicates, plays without gaps and copies shows to the phone.

"Show Shelf" is a placeholder. The display name lives in ONE build setting (`APP_DISPLAY_NAME` in `App/project.yml`)
and is read at run time from the bundle (`AppInfo.name`). Never type the name into code, copy or tests.

## Hard rules
- No nugs.net sign-in, code, name or catalog. No "Yeti" name or design (blister packs, stickers, foil).
  `scripts/check-clean.sh` fails the build if either word appears.
- No catalog bundled from or looked up at archive.org, phish.in, elgoose.net, setlist.fm or phish.net.
  The app makes no internet requests except StoreKit's own, and no AI reads anyone's shows: sorting happens on the
  device. Nothing leaves the devices, and that is a feature.
- Band abbreviations and aliases are plain facts written by hand (`Gazetteer`). No scraped setlists.
- Never change, move, rename or delete the user's original files. The library is an index over them; the Mac
  opens folders with security-scoped bookmarks, read-only. Only copies the app itself made may be deleted.
- Unknown shows as unknown. A guess is labelled a guess. A confident wrong answer is the worst result.
- System controls and layout before custom ones. Both platforms stay warning-free under strict concurrency.
- Never commit recordings or real people's text files. All fixtures are invented or synthesized.

## Shape
- `Sources/ShowKit`: pure Swift, **no Foundation, no platform imports**. Tag readers, text-file parser, resolver,
  duplicate finder, gapless trim maths, sync planning. Runs on macOS, iOS, Linux and in the browser (WebAssembly).
- `Sources/showsort`: command line. `scan`, `answers`, `score`. What the outside checker runs.
- `Sources/ShowKitWasm`: C-ABI shim so the try-it page runs this exact engine.
- `App/`: SwiftUI app, built by XcodeGen from `App/project.yml`. Targets `ShowShelf` (macOS 14+) and `ShowShelf-iOS` (iOS 18+).
- `App/Tests/`: tests that need Apple frameworks (audio engine, store, sync loopback). Run on the macOS runner.

## Data flow
Host walks a folder → `[InputFile]` (path, size, tags via `TagReader`, text-file bytes) → `Sorter.sort(_:)` →
`SortResult` (shows, loose files). User corrections are stored separately as `ShowEdit`s and always win on rescan. What a user decides about joining and dividing (`ShowOrigin`, `GroupingChoice`) goes into `Sorter.sort` as `keepTogether` and `keepApart` instead, because it changes which files are a show; with neither, the rules decide alone.

## Status of an answer
`Certainty.sure` = shown as fact. `.likely` = shown, small mark. `.unsure` = "Needs a look" and a plain question.
A show is **sorted** only when band, date, venue, songs and order are all `.sure` or `.likely`, and it has no open question.
Independent agreeing evidence raises certainty; conflict lowers it. Never raise it just to improve the numbers.

## Playback
`AVAudioEngine` + `AVAudioPlayerNode`: each file is decoded to PCM, trimmed by its encoder delay/padding, converted
to one output format, and scheduled back to back on the sample. That makes the join measurable offline
(manual rendering) in CI. Queue, resume, interruption and Now Playing behavior are ported from the owner's own
MIT player. SHN is decoded by our own reader, since Apple has none.

## Sync
Mac to iPhone on the local network (Bonjour + TLS with a key from a QR code shown on the Mac). No server, no account.

## Price
Free to sort and browse everything. Playing and phone copying are free for the first 3 shows. One $29.99 purchase
unlocks both platforms. All of this is the owner's to change; nothing is sold until he says so.
