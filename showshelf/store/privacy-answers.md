# App Store privacy questions (draft)

**These answers are for the app as committed, with `LOOKUP_URL` empty. If the online lookup is switched on, use the section "Only when LOOKUP_URL is set" instead.**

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

## Only when LOOKUP_URL is set
**Then the answer is "Yes, we collect data from this app."** Apple counts data as collected when it leaves the device and we, or a partner,
can still read it after the request has been answered. Being optional does not change that. Two things outlast the request:
Anthropic may keep the text for up to 30 days, and our service keeps two counts for each purchase, one until the month ends and one until the day ends.

| Apple's data type | What it is here | Used for | Linked to the user | Tracking |
|---|---|---|---|---|
| User Content > **Other User Content** | Names of files and folders, song lengths, tags, text notes | App Functionality | **No**: sent to Anthropic without the purchase, an address or an ID, and not kept by our service. Notes can contain names; choose Yes if in doubt | No |
| Purchases > **Purchase History** | The signed purchase is checked and not kept; a monthly and a daily count stay under a keyed hash of its transaction ID | App Functionality | **Yes**: the counts belong to one purchase | No |

- Apple describes "third-party partners" as vendors whose code is in the app, which Anthropic is not. The text is still sent on our behalf
  and kept after the request, so declaring it is the safe reading.
- Don't use Apple's "optional disclosure" exception. It needs every condition met, and the purchase count is linked to the user.
- Internet addresses: our service does not store them. If the hosting company's logs keep them, check whether that needs declaring too.
- This follows `lookup/README.md`, "What is kept and logged". If that changes, so must this.

### Before LOOKUP_URL is set
1. Publish the privacy and help pages with their lookup wording: delete everything from each `<!--NO-LOOKUP-->` to `<!--/NO-LOOKUP-->`, then delete the
   marks `<!--LOOKUP` and `LOOKUP-->`. The copy inside the app switches by itself.
2. Give the answers above in App Store Connect, and use the lookup wording in `listing.md` and `review-notes.md`.
3. In `App/Shared/PrivacyInfo.xcprivacy`, replace the empty list under `NSPrivacyCollectedDataTypes`. `scripts/check-store.sh` fails until this is done:
   ```xml
   <array>
     <dict>
       <key>NSPrivacyCollectedDataType</key><string>NSPrivacyCollectedDataTypeOtherUserContent</string>
       <key>NSPrivacyCollectedDataTypeLinked</key><false/>
       <key>NSPrivacyCollectedDataTypeTracking</key><false/>
       <key>NSPrivacyCollectedDataTypePurposes</key><array><string>NSPrivacyCollectedDataTypePurposeAppFunctionality</string></array>
     </dict>
     <dict>
       <key>NSPrivacyCollectedDataType</key><string>NSPrivacyCollectedDataTypePurchaseHistory</string>
       <key>NSPrivacyCollectedDataTypeLinked</key><true/>
       <key>NSPrivacyCollectedDataTypeTracking</key><false/>
       <key>NSPrivacyCollectedDataTypePurposes</key><array><string>NSPrivacyCollectedDataTypePurposeAppFunctionality</string></array>
     </dict>
   </array>
   ```
4. Guideline 5.1.1(i) wants us to confirm that whoever receives the data protects it as well as we promise to. Read Anthropic's commercial terms first.

### How the app meets guideline 5.1.2(i)
The rule: "You must clearly disclose where personal data will be shared with third parties, including with third-party AI, and obtain explicit
permission before doing so." The permission sheet (`App/Shared/Views/LookupViews.swift`) names what is sent and what is not, our service, Anthropic and its AI
model, and the 30 days, and links the privacy page. Its two buttons look the same. Nothing is sent before Allow, and Settings withdraws it.
Guideline 5.1.1(ii) says paid features must not depend on giving access to data: everything else in the purchase works without the lookup.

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
[guidelines 5.1.1 and 5.1.2](https://developer.apple.com/app-store/review/guidelines/#data-collection-and-storage).
