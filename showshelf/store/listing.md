# App Store listing (draft)

Nothing here has been sent to Apple. `{{APP_NAME}}` stands for the final name, which the owner picks.
`scripts/check-store.sh` checks the length of every boxed field, assuming the longest name Apple allows. Each statement
was checked against the source on 2026-12-31; check again if the app changes.

## Name
Apple's limit: 30 characters.
```text
{{APP_NAME}}
```

## Subtitle
Limit: 30 characters. No prices, no other apps' names.
```text
Your live recordings, sorted
```

## Promotional Text
Limit: 170 characters. Can be changed later without a new version.
```text
Point it at the folder where you keep your concert recordings. It works out the band, date, venue and songs, and asks when it isn’t sure. No account needed.
```

## Description
Limit: 4000 characters, plain text.
```text
You kept the recordings. The folders are another story: odd names, missing tags, text files, two copies of the same night.

{{APP_NAME}} reads a folder of live recordings and turns it into a shelf of shows. It looks at folder names, file names, tags and the text files saved with them, and works out the band, date, venue, songs and running order.

HONEST ABOUT WHAT IT KNOWS
• Guesses are marked as guesses, and each show has a “How We Know” section.
• When something isn’t clear, the show waits under Needs a Look with a plain question.
• Correct the band, date, place, song titles or order yourself. Your corrections are kept when the folder is read again.
• Extra copies it recognizes are listed with the show instead of filling the shelf twice. Different tapes of one night are linked.

YOUR FILES STAY AS THEY ARE
Folders you add are only read. Nothing in them is moved, renamed, retagged or deleted.

MADE FOR LISTENING TO WHOLE SHOWS
• Songs that run together keep running together. The app adds no gap between them.
• Plays FLAC, SHN, MP3, AAC, Apple Lossless, WAV and AIFF.
• Queue, shuffle, repeat and favorites. Your place is kept for next time.
• Search by band, date, venue, city or song.
• Keeps playing with the iPhone locked, with controls on the Lock Screen and in Control Center.

FROM MAC TO IPHONE
Pair the two once by scanning a code. Then choose shows on your Mac, and they are copied straight to your iPhone over your own Wi-Fi network. You can also add a folder on the iPhone itself.

PRIVATE
No account, no ads, no tracking. Your recordings and your library are not sent to us or to anyone else. The app contacts the App Store for the purchase. If a folder is in iCloud Drive, you can ask the system to download its files.

FREE TO SORT
Sorting, browsing and correcting your whole collection is free. So is playing or copying your first 3 shows. One purchase unlocks playing and copying every show on both Mac and iPhone. It is not a subscription.

Two made-up sample shows are included, so you can look around first. They don’t count toward the 3.

{{APP_NAME}} comes with no recordings other than the samples and doesn’t find or download any. It is for recordings you already have.
```

## Keywords
Limit: 100 bytes. Commas without spaces. No words already in the name; no names of bands, services or other apps.
```text
concert,tape,taper,flac,shn,gapless,setlist,soundboard,audience,collection,offline,music,player,show
```

## What's New
Limit: 4000 characters. Apple does not ask for this on the very first version; keep it for the next one, or use it for
testers.
```text
The first version. Add a folder of live recordings, answer a question or two, and play.
```

## Purchase Name
Limit: 30 characters.
```text
Unlock everything
```

## Purchase Description
Limit: 45 characters.
```text
Play and copy every show, on Mac and iPhone.
```

## Category
Primary: **Music**. It matches `LSApplicationCategoryType` in `App/project.yml`, as Apple asks for Mac apps. Secondary: none.

## Age rating answers
One set of answers covers Mac and iPhone. Expected result: **4+**. The owner gives these answers himself.

| Question | Answer | Why |
|---|---|---|
| Parental controls, age assurance | No | None in the app |
| Unrestricted web access | No | The app has no browser |
| User-generated content, social media | No | Nothing is shared with other people |
| Messaging and chat | No | None |
| Shared location | No | Location is never read. Venues come from the user's own files |
| Advertising | No | None |
| Profanity, horror, alcohol, tobacco, drugs | None | The samples are instrumental, with invented titles |
| Dating and relationships | No | None |
| Medical and wellness | None | None |
| Sexuality or nudity | None | None |
| Violence and weapons | None | None |
| Gambling, contests, loot boxes | None | None |
| Made for Kids | No | Not aimed at children |

The answers describe what the app supplies. A user's own recordings may contain anything, as with any file player.

## Content rights
Apple asks whether the app contains, shows or accesses third-party content. The app supplies only its own samples, but it
plays files the user chooses. **Owner's decision;** the honest wording is in [review-notes.md](review-notes.md).

## Only when LOOKUP_URL is set
Not true of the app as committed. In the Description, replace the paragraph under PRIVATE with:
> No account, no ads, no tracking. Your music never leaves your devices, except to go from your Mac to your own iPhone. The app contacts the App Store for the purchase, and iCloud Drive if you ask it to download your files. Nothing else is sent unless you allow the optional online lookup.

After HONEST ABOUT WHAT IT KNOWS, add:
> OPTIONAL ONLINE LOOKUP
> For shows that still have a question, an AI model can read the file names, tags and notes and suggest the answers. It comes with the purchase, is off until you allow it, and has a daily and a monthly limit. The text goes to our service and to Anthropic, whose model reads it. Your music is never sent.

In FREE TO SORT, "One purchase unlocks playing and copying every show" becomes "One purchase unlocks playing and copying every show, and the online lookup,".
The age rating answers stay the same: the app has no chat and shows only short facts about the user's own files.

## Still to fill in
Name, support address, privacy address, copyright line (year and legal name) and the price.

## Sources
Read 2026-12-31:
[name, subtitle and category](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information/),
[other text fields](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/),
[purchase fields](https://developer.apple.com/help/app-store-connect/reference/in-app-purchases-and-subscriptions/in-app-purchase-information/),
[age ratings](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/),
[guideline 2.3](https://developer.apple.com/app-store/review/guidelines/#accurate-metadata).
