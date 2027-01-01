# Notes for Apple's reviewer (draft)

For App Store Connect, under App Review Information. Limit: 4000 bytes. Fill in every `{{...}}` first. Sign-in required: **No**.

## Review Notes
```text
WHAT IT DOES
{{APP_NAME}} sorts and plays live music recordings the user already has as files. The user picks a folder; the app reads file names, tags and text files on the device and works out band, date, venue and songs. It opens the user's folders read-only.

The app has no catalog, search service, streaming or download from any music source, and no way to share or export recordings to other people. There is no account or sign-in and no server of ours. Its only internet use is the App Store purchase. If the user's folder is in iCloud Drive, a button can ask the system to fetch files that are not on the device yet.

TRY IT WITHOUT ANY FILES
1. Open the app and choose Try the Sample Shows. Two shows appear.
2. Open one and press Play. Songs marked with an arrow run into the next.
The bands, venues and music are invented and made by our own script. If the first screen is gone, find Add the Sample Shows under Folders (iPhone: Settings > Folders).

THE PURCHASE
One non-consumable: com.timvbs.showshelf.unlock. It is always visible:
- iPhone: Settings tab > Purchase
- Mac: app menu > Settings > General > Purchase
Restore Purchase is in the same place. Sorting, browsing and editing are free, and the first 3 shows can be played or copied free. After that, playing another show opens the purchase screen. The limit is a number of shows, not a time period. The samples are always free and don't count. After buying, the same place says "Everything is unlocked".
The Mac and iPhone apps are one app record with one bundle ID and share this purchase. Each device checks it with the App Store.

MAC AND IPHONE
The iPhone app also works on its own: add a folder from the Files app.
Copying from Mac to iPhone needs both devices on the same Wi-Fi. A video of it on real devices: {{VIDEO_LINK}}
With both devices:
1. Mac: Remove Samples if shown, then add the attached folder of invented shows. (Samples are not offered for copying, because both apps include them.)
2. Mac: iPhone in the sidebar > Pair an iPhone. A code appears.
3. iPhone: Settings > Copy from Your Mac > Scan Code, or type the code. Allow Camera and Local Network.
4. Mac: turn on a show under Shows to Copy. It appears on the iPhone.
With one device you can see the pairing screens and permission requests, but not finish pairing:
- Mac alone: step 2 shows the code.
- iPhone alone: step 3 opens the scanner and the typed-code field.
The code only connects the two devices. It never unlocks anything or replaces a purchase. It works once and expires after 10 minutes.

PERMISSIONS
- Camera (iPhone): scanning the pairing code, only after Scan Code is pressed.
- Local network: only once pairing starts, then to reach a paired device.
- Background audio (iPhone): playing music with the screen locked.

CONTACT
{{CONTACT_NAME}}, {{CONTACT_EMAIL}}, {{CONTACT_PHONE}}
```

## Before sending
- **A video is needed.** One device cannot show a finished pairing, and the samples cannot be copied. Record pairing, copying
  and playing the copy on a real Mac and iPhone.
- **Attach a folder of invented shows** (zipped). `scripts/make-samples <folder>` makes two on a Mac. To let the reviewer
  reach the purchase screen by playing, the folder needs at least four shows, so more must be made.
- Walk through these steps on the exact build being sent, with a test Apple Account. They were written from the source and
  have not been run on devices.
- The product ID above must match the one created in App Store Connect.

Sources, read 2026-12-31: [notes limit](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/),
[guideline 2.1 and "Before You Submit"](https://developer.apple.com/app-store/review/guidelines/),
[purchases in review](https://developer.apple.com/help/app-review/before-submitting-for-review/configure-in-app-purchases).
