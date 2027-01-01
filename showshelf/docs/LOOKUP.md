# Online lookup

An optional reader for shows the sorter is unsure about. The owner approved it on 12/31/2026 on these terms, which are not a builder's to change:

- **Off until the customer turns it on.** A plain sheet says what is sent, to whom and for how long it is kept, and takes a clear yes first. It can be turned off at any time.
- **Only shows with an open question** (`!isSorted`) are sent, for good: the owner's decision, 12/31/2026. Shows the app is sure of are not. `--every` in the two commands below is a measuring tool for made-up shows only, as is `--doubt`, which also counts a show as unsure when its band, date or venue is only likely, or its venue is nowhere written down by itself; the app has no such settings.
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
`nearby` is at most 12 names of neighboring folders, the nearest; for a folder that is only a number ("Tape 17"), also the one band's folder among them. Of a list of the whole collection, its heading and the whole part about this show are sent, from its line to where the next show begins; where that can't be told, the part goes on. A list one folder up without a line for this show goes whole. In a folder that several shows share, a note named after another show's files is left out and any other is sent. Notes are cut at 24 KB each and 60 KB together, and `cut` says so. `asking` lists the open topics, by their names in `Question.Topic`.
The notes that lie beside a second copy, or beside another side or disc of the show by the folders' names, go along too, after the show's own. A `.log` is sent when a person wrote it, and not when a ripper or an encoder did.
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
  "shows": null,
  "allowance": { "left": 480 }
}
```
- Any fact, and any part of `place`, may be `null`: the text does not say.
- `basis` is `stated` (the text says it, abbreviations included) or `guess` (worked out, or known from elsewhere).
- `place` has a third one, `known`: the text states the venue, which the quote shows, and the reader knows the town, region and country from it. A name that fits several places gets no town.
- `quote` is copied exactly from one name, tag or note that was sent. It is always a string, and empty for a guess with nothing to quote.
- `songs` lists every audio file exactly once, or is `null`. A `title` is `null` when the text has no name for that one song, or when its disc or set does not line up with the list though another does. A file with several songs has their titles joined with ` > `. A song spread over several files has the same title on each.
- `order` holds every file number exactly once, or is `null`. With `notAShow`, every fact is `null`.
- Unknown date parts are `??`, as in `ShowDate.text`. `contains` is `oneShow`, `severalShows` or `notAShow`.
- `shows` may come with `severalShows`; otherwise it is `null` or left out. 2 to 12 entries `{ "files": [1, 2, 3], "band": …, "date": …, "place": …, "showOfDay": "early" }`, the facts in the same form as above, and every file in exactly one of them. `showOfDay` is `early`, `late` or `null`. `songs` and `order` still cover all files, and the `band`, `date` and `place` outside `shows` hold for every file.

Errors: `{ "error": "<code>" }` with 400 `badRequest`, 401 `notUnlocked`, 413 `tooLarge`, 429 `allowanceUsed` or `busy` (with `Retry-After`), 503 `unavailable`. `allowanceUsed` and `busy` both carry `Retry-After`, in seconds.
`busy` can mean a short wait, or that today's calls are used up, by this purchase or by the whole service: then `Retry-After` runs to midnight UTC.

## What the engine does with a reply
On the shows that are sent, the reader's answer is the answer. It saw everything the sorter saw, and every rule that weighed the two against each other did worse on folders it wasn't written for than no rule at all. What is checked is only that nothing is made up. Don't add rules here that say when the sorter knows better.
1. A `stated` or `known` fact counts when its quote was sent (ignoring case and spacing); otherwise it is a guess. Counted facts replace the sorter's as `.likely`, with "online lookup" in the evidence; where both agree, the fact goes up one step, once.
2. How a quote says the day is the reader's business: dates come in every language, and a year can stand somewhere else ("Friday, July 16"). Only a quote that is nothing but another day in figures, whichever way it is read, makes the date a guess, and so does one cut out of a longer number. One that can be read two ways is taken the reader's way. A stated month or year replaces a full date of ours, which becomes a choice of the question.
3. A `known` place needs the room's name as its quote and is never more than `.likely`. A town alone doesn't answer which room, nor a room which town: both stay a question.
4. A guess settles nothing. It becomes the first suggested answer to the question, with the sorter's value beside it when they differ.
5. `null` means the text doesn't say. The sorter's value stays when it was sure of it and it is written down as a name of its own: a whole tag, line, file or folder name, or a part set off in one. Otherwise it is asked about, with that value as the answer.
6. Songs are used only when every audio file is listed exactly once; a list that doesn't fit changes nothing. A list with every file on it has the last word, however sure the sorter was: on how many songs a file holds, and on which files have no name for their song. Where songs begin within a file is kept when all of them are among the sorter's. "Unknown", "Track 2" and "não sei o nome" are no titles.
7. An order settles one the sorter couldn't tell, and only that. `notAShow` changes nothing.
8. `severalShows` with `shows` divides the folder's show as the reply says (`Lookup.split`). Each part is a show of its own with its share of the reply, which then goes through the same checks as any other; what the sorter made of the whole is only a suggestion for the parts. Without `shows`, or when it doesn't give every file to exactly one show, a grouping question is asked. Only the files of the one show that was sent are dealt out, so nothing moves from one show to another. Nothing is divided that the customer has corrected or confirmed, or that has a second copy. A new scan keeps the division, "Put Back as One Show" undoes it for good, and only the app's own records change, never the files.
9. Once the replies are in, neighbors are laid side by side (`Lookup.gather`). Two or more with the same band, full date and place become one show when their names mark them as sides, discs or halves that follow each other ("lato A" and "lato B", "CD1" and "CD2"), or their file numbers run on, or the labels in folders that follow each other count on ("disc 1 of 2" in `CD_0231`, "disc 2 of 2" in `CD_0232`; a date only the first label has then holds for both). Never when one is called early or late, when they share songs, when a reply just divided them, or while one still waits for its answer. Without such a mark, or when they name different places, a question is asked. Recordings with the same band, date and lengths are copies, by the sorter's own rule. The app works this out each time it builds the shelf and leaves out what the customer has corrected; "Separate into 2 Shows" undoes it for good: nothing is asked again, and what the customer typed or marked goes with the songs it is about.
10. The customer's own corrections are laid over the result, so they always win, and a later lookup never replaces them. What the reader replaced is shown with a way to put it back. Merging the same reply again changes nothing.

`Lookup.alternatives(before:after:)` gives what the reader replaced: `before` is the sorter's show, `after` the merged one. At most one entry for each of band, date, venue and songs, with `choices` [value now, the sorter's value] and no text. A fact with an open question, or one that was only completed, is not in it.

## Which shows are sent
Only unsure ones: some fact is open. A fact that is only likely is not asked about. Tried and measured on the 3,651 practice shows, before any lookup: if a likely fact made a show unsure, a likely band would have sent 545 shows that were right and caught 9 wrong ones, a likely date 142 and 7, a likely venue or town (they share one certainty) 170 and 4, a likely song title 1,174 and 9. Each is far too many questions for what it finds, and customers without the lookup would have to answer them all. Letting a guessed venue settle its question when the folder's name holds all its words was tried too: it made no show right and two wrong.

## What the service keeps
Per purchase, a count of shows read this month and a count of calls to the model today. Not the text, the reply, the address or a name. Logs hold sizes, times and status codes only.
The model provider may keep requests for up to 30 days; the permission sheet and the privacy page say so.
A monthly allowance per purchase, a daily limit of model calls per purchase and a daily limit for the whole service are settings, so a mistake or misuse cannot run up a bill.
