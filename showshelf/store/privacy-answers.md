# App Store privacy questions (draft)

**Suggested answer: "No, we do not collect data from this app."** The product page then says **Data Not Collected**.
One set of answers covers Mac and iPhone. The owner gives and publishes them, and must update them if the app changes.

## Why
Apple counts data as collected when it is sent off the device in a way that lets the developer or a partner keep access to
it beyond serving the request. Data handled only on the device does not count.

| What the app does | Where in the source | Collected by us? |
|---|---|---|
| Reads chosen folders; keeps an index, corrections and favorites | `App/Shared/Library` | No. Stays on the device |
| Keeps the queue and settings | `App/Shared/Player/PlaybackStateStore.swift`, `UserDefaults` | No. Stays on the device |
| Copies shows, corrections and device names between paired devices | `App/Shared/Sync` | No. Goes straight between the user's own devices, encrypted; no server |
| Keeps pairing keys | `App/Shared/Sync/SyncKeychain.swift` | No. In the device's Keychain |
| Buys and checks the purchase | `App/Shared/Store` | No. Apple handles it; no payment details reach us |
| Uses the camera for the pairing code | `App/iOS/CopyPage.swift` | No. No picture is kept |
| Asks iCloud Drive for missing files when the user presses Download Them | `LibraryStore.downloadMissing` | No. The system fetches the user's own files |

A search of `App` and `Sources` on 2026-12-31 found no web requests, web views, advertising, analytics, crash-reporting
service or outside package. Tracking: **No**.

## What would change the answer
Adding analytics, a crash service, a feedback form, or any server of our own. Sales figures and crash reports that Apple
shows developers are Apple's collection; Apple says developers need not disclose data collected by Apple.

## Must be fixed before the first upload
`App/Shared/PrivacyInfo.xcprivacy` lists two kinds of restricted system call, but the iPhone app uses four. Apple does not accept
iPhone uploads with undeclared ones. Missing:

| Category | Reason | Used in |
|---|---|---|
| `NSPrivacyAccessedAPICategorySystemBootTime` | `35F9.1`, time between events in the app | `ProcessInfo.systemUptime` in `PlayerModel.swift` |
| `NSPrivacyAccessedAPICategoryDiskSpace` | `E174.1`, checking there is room to write | `volumeAvailableCapacityForImportantUsage` in `SyncFolder.swift` |

Apple also requires a link to the privacy policy **inside the app**. There is none yet.

## Sources
Read 2026-12-31: [what counts as collected](https://developer.apple.com/app-store/app-privacy-details/),
[answering the questions](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/),
[restricted system calls](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api),
[their reasons](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype),
[guideline 5.1.1](https://developer.apple.com/app-store/review/guidelines/#data-collection-and-storage).
