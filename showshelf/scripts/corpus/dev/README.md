# Development corpus

162 made-up folders of traded live recordings, with answers, for finding bugs in the sorter. It is not the
final check: that uses other folders, which nobody building the engine has seen.

**Everything here is invented.** Band, venue and song names are real, used as plain facts. The pairing of band, date,
venue and setlist is made up, and so are the tapers, the lineage lines, the lengths, the sizes and the hashes. No text
file is copied from a real one, and nothing was fetched. Don't use it as a source of tour history.

`python3 scripts/corpus/dev/build.py` turns `cases_N.py` into `Tests/ShowKitTests/Corpus/dev-N.json`. The folder names,
file names, text files, tags and answers are written by hand; the script adds only sizes, lengths and hashes, and gives
the same output every time. In the sources, `«Song»` marks what a careful stranger reads as a title and
`«Sugeree|Sugaree»` gives the corrected spelling. The marks never reach the JSON.

## How to read an answer
- `null` means the folder does not reveal it, and "unknown" is the right result. A guess is wrong.
- `songs` has one entry per track, in playing order, without segue arrows, footnotes or numbers. A `null` entry is a
  track the folder does not name (often crowd noise or tuning). Where one file holds a whole show there is one entry per song.
- A `null` city or region beside a known venue or city means only that nobody wrote it down. Filling in the correct one
  is not a mistake.
- `region` is a US state, Canadian province or Australian state code; elsewhere the country.
- `folders` are the folders that hold this copy's audio. `""` is the chosen folder itself.
- `duplicateOf` is the first folder of the copy to keep. A different taper's recording of the same night is not a duplicate.

Extra keys, present only where needed:
- `files`: this show's files, when a folder holds more than one show.
- `venueAlso`: other names in the folder that are just as right (a festival and its stage).
- `day`: `early` or `late`. `partialDate`: what is known of a date that is not fully revealed, such as `1984-07`.
- `notSongs`: positions (from 0) of tracks the folder calls intro, banter, tuning and the like. Their wording doesn't matter.
- `bandAlso`, `cityAlso`, `regionAlso`: other correct names, such as a romanized one, or
  the city of a famous venue when the folder leaves the city out.
- `songsAlso`: other correct song titles, by the title in `songs`: `{"Full Title": ["Short", "Other Spelling"]}`.
- `dupEither`: the two copies are equally good (say SHN and FLAC), so keeping either is right.
- `repeatedFiles`: the same track downloaded twice into one folder.
- `starts`: seconds at which each song begins, for one-file shows whose timings are given.
- `loose` (beside `shows`): studio albums and strays, which are not shows.

Score them with `swift run showsort score-corpus Tests/ShowKitTests/Corpus/dev-*.json --detail`.
