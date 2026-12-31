# What only the owner can do

Everything in this folder is a draft. **Nothing has been submitted, published or paid.** Do the steps in order. Unless a step
says otherwise, they happen at [App Store Connect](https://appstoreconnect.apple.com), Apple's site for selling apps. Apple's
pages were read on 2026-12-31; button names can change.

## Decide first
- [ ] **Name.** Have a trademark check done. Put the name in `APP_DISPLAY_NAME` in `App/project.yml`.
- [ ] **Bundle ID.** The app's permanent ID with Apple is now `com.timvbs.showshelf`, which contains the working title. It cannot be
      changed after the first upload. Customers don't normally see it, but if you want another, change it now. The
      purchase ID (`com.timvbs.showshelf.unlock`) is written in `UnlockStore.swift`, `Unlock.storekit` and the review notes.
- [ ] **Price.**
- [ ] **iPad.** The app is set to run on iPad, so iPad screenshots are required. The automatic checks photograph iPhone only,
      and some screens say "iPhone". Test it on an iPad, or make the first version iPhone only.
- [ ] **Family Sharing** for the purchase. Our test setup has it on. Once on in App Store Connect, it can't be turned off.
      ([Apple](https://developer.apple.com/help/app-store-connect/configure-in-app-purchase-settings/turn-on-family-sharing-for-in-app-purchases/))
- [ ] **Encryption answer.** Read [export-compliance.md](export-compliance.md). The project already says "exempt".

## 1. Membership and agreements
- [ ] Have an active [Apple Developer Program](https://developer.apple.com/programs/enroll/) membership. As an individual, your
      legal name is shown as the seller.
- [ ] Click **Business**, then on **Agreements** find **Paid Apps** and choose **View and Agree to Terms**. Only the Account
      Holder can. It can't be undone.
      ([steps](https://developer.apple.com/help/app-store-connect/manage-agreements/sign-and-update-agreements/))
- [ ] Same page, **Bank Accounts**, **Add Bank Account**. Type the holder's name exactly as the bank has it.
      ([steps](https://developer.apple.com/help/app-store-connect/manage-banking-information/enter-banking-information/))
- [ ] Same page, **Tax Forms**, **Add Tax Info**. Check carefully: you can't edit it after submitting.
      ([steps](https://developer.apple.com/help/app-store-connect/manage-tax-information/provide-tax-information/))
- [ ] Wait until the Paid Apps agreement says **Active**. Purchases can't be tested or reviewed before that.
      ([Apple](https://developer.apple.com/help/app-store-connect/configure-in-app-purchase-settings/overview-for-configuring-in-app-purchases))
- [ ] Same page, **Compliance**: say whether you are a "trader" under EU law. Everyone must answer. A trader's address or P.O.
      box, phone and email are shown on the EU store page. Ask an adviser if unsure.
      ([steps](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/))

## 2. Small Business Program
- [ ] Enroll at [Apple's page](https://developer.apple.com/app-store/small-business-program/) for the reduced commission. You must
      have accepted the Paid Apps agreement, and list any other developer accounts you own or control.
- [ ] Do it well before launch: the lower rate starts 15 days after the end of Apple's fiscal month in which you are approved.

## 3. One app record for both devices
**Use one record, not two.** One purchase can only cover Mac and iPhone if both are in the same record with the **same bundle
ID**. Apple calls this [universal purchase](https://developer.apple.com/support/universal-purchase/).

**Checked in `App/project.yml`: both apps use `com.timvbs.showshelf`. Nothing needs fixing.** They are separate targets, as Apple
asks.

| | One record, one ID (chosen) | Two records, two IDs |
|---|---|---|
| Purchase | Bought once, works on both | Bought separately on each |
| Store page and reviews | One app | Two apps |
| Changing later | Once both are approved, neither can be taken out | Two existing records can't be merged |

- [ ] Register the bundle ID under [Identifiers](https://developer.apple.com/account/resources/identifiers/list) as an explicit ID.
- [ ] **Apps**, **+**, **New App**. Tick **iOS and macOS**. Enter the name, language, bundle ID and a private code (SKU) of your choice.
      ([steps](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app/))

## 4. The purchase
- [ ] **In-App Purchases**, **+**, **Non-Consumable**. Product ID: `com.timvbs.showshelf.unlock`. It can't be edited after saving.
- [ ] Enter the purchase name and description from [listing.md](listing.md), the price, and a picture of the purchase screen.
- [ ] **Prove that one purchase works on both devices.** Apple's pages disagree: one says a single purchase
      [can be shared by the iOS and macOS versions](https://developer.apple.com/help/app-store-connect/configure-in-app-purchase-settings/overview-for-configuring-in-app-purchases),
      another says iOS and macOS apps [need separate identifiers](https://developer.apple.com/help/app-store-connect/reference/in-app-purchases-and-subscriptions/in-app-purchase-information/).
      The second probably means separate records. Create a
      [test account](https://developer.apple.com/help/app-store-connect/test-in-app-purchases/create-a-sandbox-apple-account/),
      buy on the iPhone, and check that the Mac unlocks. Then try the other way around.
- [ ] Add the purchase to the first submission; Apple requires it to go
      [with an app version](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase/).

## 5. Web pages
- [ ] Fill in every `{{...}}` in `privacy.html` and `support.html`, read them, and put both online together. The support page must
      have real contact details.
- [ ] Give the addresses to the builders: the app itself must link to the privacy page, and doesn't yet.

## 6. The store page
- [ ] Copy in the text from [listing.md](listing.md), for iOS and macOS. Answer the age questions and content rights.
- [ ] **App Privacy**: use [privacy-answers.md](privacy-answers.md), then **Publish**.
- [ ] Upload the pictures in [screenshots.md](screenshots.md).
- [ ] Paste [review-notes.md](review-notes.md) into App Review Information. Add the video, the folder of invented shows and your phone
      number.

## 7. Before you press Submit
- [ ] The builders have fixed the two items in [privacy-answers.md](privacy-answers.md): two missing entries in the privacy file, and
      the privacy link in the app.
- [ ] On a real Mac and iPhone: buy, restore, pair, copy, play with the phone locked, and play a run of joined songs.
- [ ] Follow [the final check](../docs/FINAL-CHECK.md) and [the copy check](../docs/SYNC-CHECK.md).
- [ ] No `{{...}}` is left: `grep -rn '{{' store` lists them.
- [ ] iPhone uploads from April 2027 must be [built with the iOS 27 SDK](https://developer.apple.com/app-store/submitting/) or later.
- [ ] Press **Submit for Review** yourself, for both platforms. Choose manual release so that you decide the day.
