# Encryption and export (draft)

**Owner's decision.** This is a legal statement to Apple and the US government. What follows is a reading of Apple's pages, not
legal advice.

**Likely answer:** the app uses encryption, but only what is built into Apple's systems, so **no documents to upload** and
`ITSAppUsesNonExemptEncryption` = `NO`.

`App/project.yml` **already contains that answer** (`false`), so App Store Connect will not ask at upload. The owner should
agree with it before the first upload, TestFlight included.

## What the code uses
| Use | Provided by | Where |
|---|---|---|
| TLS 1.2 with a pre-shared key (AES-128-GCM, SHA-256) between Mac and iPhone | Apple's Network framework | `App/Shared/Sync/SyncNetwork.swift` |
| HMAC and HKDF with SHA-256, to prove and derive pairing keys | Apple's CryptoKit | `App/Shared/Sync/SyncSecrets.swift` |
| SHA-256, to check copied files | Apple's CryptoKit | `SyncOffer.swift`, `SyncFolder.swift` |
| Keychain, to store pairing keys | Apple's Security framework | `SyncKeychain.swift` |
| App Store connections | Apple's StoreKit | `App/Shared/Store` |
| MD5 and CRC-32 of our own, to match audio and catch typing slips | Our code. Checksums, not encryption | `Sources/ShowKit` |

CommonCrypto is not used. There is no home-made encryption and no outside encryption library.

## What Apple says
- "Your app uses encryption limited to that within the Apple operating system": **"No documentation required in App Store
  Connect."** ([table](https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption/))
- Encryption built into the operating system is "typically" exempt from uploading documents, with web connections given as the example.
  ([guide](https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations))
- `NO` means no encryption, or only exempt encryption.
  ([key](https://developer.apple.com/documentation/bundleresources/information-property-list/itsappusesnonexemptencryption))
- The French declaration is listed for encryption that is *not* limited to Apple's system. (same table)

## What is not settled
1. Apple's example is a web connection. Ours is a private connection with its own key. The table's wording covers it, but Apple
   does not name this case. Apple offers a contact route for export questions.
2. Apple says apps with exempt encryption **might** have to send the US government a yearly self-classification report. The
   [government's page](https://www.bis.gov/learn-support/encryption-controls/annual-self-classification) sets the deadline at
   February 1 for the year before. Whether this app must file is a question for an export adviser.

The answer changes if the app ever adds its own encryption or an outside library.

All pages read 2026-12-31.
