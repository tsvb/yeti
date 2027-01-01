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
`nearby` is at most 12 names of neighboring folders, the nearest; for a folder that is only a number ("Tape 17"), also the one band's folder among them. Notes are cut at 24 KB each and 60 KB together, and `cut` says so. `asking` lists the open topics, by their names in `Question.Topic`.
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
- `place` has a third one, `known`: the text states the venue, which the quote shows, and the reader knows the town, region and country from it. A name that fits several places gets no town.
- `quote` is copied exactly from one name, tag or note that was sent. It is always a string, and empty for a guess with nothing to quote.
- `songs` lists every audio file exactly once, or is `null`. A `title` is `null` when the text has no name for that one song, or when its disc or set does not line up with the list though another does. A file with several songs has their titles joined with ` > `. A song spread over several files has the same title on each.
- `order` holds every file number exactly once, or is `null`. With `notAShow`, every fact is `null`.
- Unknown date parts are `??`, as in `ShowDate.text`. `contains` is `oneShow`, `severalShows` or `notAShow`.

Errors: `{ "error": "<code>" }` with 400 `badRequest`, 401 `notUnlocked`, 413 `tooLarge`, 429 `allowanceUsed` or `busy` (with `Retry-After`), 503 `unavailable`. `allowanceUsed` and `busy` both carry `Retry-After`, in seconds.
`busy` can mean a short wait, or that today's calls are used up, by this purchase or by the whole service: then `Retry-After` runs to midnight UTC.

## What the engine does with a reply
A confident wrong answer is still the worst result, so the reply is evidence to be checked, never the truth.
On the shows that are sent, the reader leads and the sorter is the second opinion (rule C in `lookup-merge`; A, which asked about every disagreement, was the first rule and is kept to measure against).
1. A quote that is not in what was sent (ignoring case and spacing), or that does not support a date it is given for, makes that fact a guess. The rest of the text may give the part of a date its quote lacks: the year, or the weekday or other dates that tell day from month.
2. `stated` and checked is used. Where the sorter had nothing or something else, it becomes `.likely`, with "online lookup" in its evidence. Where the two agree, the fact goes up one step, once.
   A date in the quote that can be read two ways is taken the way the reader read it, unless something else in the text is written the other way round.
   A venue is not stated when every line that has it doubts it ("Fox Theatre??"), or a note says the venue isn't certain: it stays a question. A question mark right after the year is about the date.
   This also holds for a band, venue or town the sorter read in a note. For a date or a song there is an exception: when the sorter read its value in a note about this very show and the quote comes from a lesser place (a folder, file or tag), the customer is asked, with both as choices.
   A town that is `known`, or called stated but found nowhere in the text, is `.likely` and never sure. It is not used when the show's own folders or tags name another town.
   For the same venue in two towns the reply's town is used too, and only when it is `known` and the sorter's stands in the text is the customer asked.
3. A guess of the band is used when the band is open, with `.likely` and never more, and `Lookup.guessLabel` as its only evidence, so the app says that it was a guess. In the blind tests 22 of 22 such guesses were right.
   It is not used when the sorter has other candidates, when the show's folder, album or artist names another known band, or when the grouping is in question. A guess that only resembles the sorter's open candidate ("Marlow Kites" for "Marlow Kites Trio") settles neither: both are offered.
   Any other guess never fills, changes or settles anything, also when it agrees with the sorter. It becomes the first suggested answer to the question, for one tap. Against a likely fact both are offered. Dates were right 20 times and wrong 3 times; for 6 of 20 venues the files didn't say.
4. `null` means the text doesn't say. Only what the sorter was sure of stands; a `.likely` fact is asked about. So is a sure one that only a note gave, when the note may be another show's: the reply says `severalShows`, the grouping is in question, or the note lies outside the show's own folders. So a reply names every song it can, not only what was asked. A missing song list is ignored when the sorter lacks some titles too.
   An empty part of a `place` takes nothing away: the sorter's town stays, and so does its question unless the text names that town. A venue whose town nobody knows stays a question.
   A town of the sorter's that is on no map and has no state beside it ("October", "Grand Street") gives way to a quoted one that is. So does a town that is only the room's own word ("Fillmore"), unless it is also written as a town beside the room or its state.
5. Songs are used only when every audio file is listed exactly once. For one without a title the sorter's stands only when sure. A likely one is withdrawn, because the reader saw the same text, and only the ones without a name are asked about. The customer's own short title stays when the reader only spelled it out.
   "Unidentified", "Unknown (new song?)" and the like are no title, whoever says them. A title with a doubting question mark is asked about. A title of one letter counts when the sorter read the same.
   When the reply's songs match the sorter's from the first on and only closing remarks are left over, those remarks are dropped.
   **No reply makes a value say less.** What the sorter had as likely or sure is never replaced by the same value with words left out: not a title ("Jam > Wharf Rat" by "Wharf Rat"), a band, a room, a town with its state and country, or a day by its month or year. Left-out words that are only a number in front, a remark about the tape, the kind of room in a room's name ("Fox" for "Fox Theatre"), a set's label before a title, or another of the show's facts don't count. The label ("Encore: ") never stays in the title. A likely value the reader finds nothing for is asked about, with the sorter's value as the answer.
   "Fox Theatre?? no, Orpheum": what the writer puts right on the spot is no doubt. Words about the tape ("SBD", "Maxell XLII 90", a label) among the sorter's candidates don't keep a band from being used.
6. Order, grouping and copies stay the sorter's. An order that agrees settles an open one; another order is only suggested. `notAShow` changes nothing. `severalShows` first tries `Lookup.split`: when every file's name or folder says which show it is from (another night, early or late, first or second show, two ways of naming files that each count from 1, or one of two bands that the folder names, by its tags or file names), the folder is sorted anew as several shows, and those still unsure can be looked up one by one. Facts of a `severalShows` reply hold for every file, so a part without an answer gets the place when the text bears it out, and the day too when early and late, or two bands, still tell the parts apart; otherwise two parts would look like one show. The discs, sides and sets of one show never divide it. When nothing tells the files apart, a grouping question is asked. Nothing is divided without that word from the reader, nor a show the customer has corrected or confirmed. A new scan keeps the division, "Put Back as One Show" undoes it for good, and only the app's own records change, never the files.
7. The customer's own corrections are laid over the result, so they always win, and a later lookup never replaces them. Merging the same reply again changes nothing.

`Lookup.alternatives(before:after:)` gives what the reader replaced: `before` is the sorter's show, `after` the merged one. At most one entry for each of band, date, venue and songs, with `choices` [value now, the sorter's value] and no text. A fact with an open question, or one that was only completed, is not in it.

## Which shows are sent
Only unsure ones: some fact is open. A fact that is only likely is not asked about. Tried and measured on the 3,651 practice shows, before any lookup: if a likely fact made a show unsure, a likely band would have sent 545 shows that were right and caught 9 wrong ones, a likely date 142 and 7, a likely venue or town (they share one certainty) 170 and 4, a likely song title 1,174 and 9. Each is far too many questions for what it finds, and customers without the lookup would have to answer them all. Letting a guessed venue settle its question when the folder's name holds all its words was tried too: it made no show right and two wrong.

## What the service keeps
Per purchase, a count of shows read this month and a count of calls to the model today. Not the text, the reply, the address or a name. Logs hold sizes, times and status codes only.
The model provider may keep requests for up to 30 days; the permission sheet and the privacy page say so.
A monthly allowance per purchase, a daily limit of model calls per purchase and a daily limit for the whole service are settings, so a mistake or misuse cannot run up a bill.
