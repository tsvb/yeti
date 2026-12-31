# Screenshots (draft)

## Sizes
From [Apple's specification](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/),
read 2026-12-31. One to ten per size, PNG or JPEG, **no transparency**.

| Device | Pixels, upright | Needed? |
|---|---|---|
| iPhone, medium with Dynamic Island (such as iPhone 17 Pro) | 1206 × 2622 or 1179 × 2556 | **Yes** |
| iPhone, large with Dynamic Island (such as iPhone 17 Pro Max) | 1320 × 2868, 1290 × 2796 or 1260 × 2736 | Recommended. The page's table also calls for a large size (this or 1284 × 2778), though its summary names only the medium one |
| iPad, 13-inch | 2064 × 2752 or 2048 × 2732 | **Yes**, while the app supports iPad (`TARGETED_DEVICE_FAMILY` is `1,2`) |
| Mac | 2880 × 1800, 2560 × 1600, 1440 × 900 or 1280 × 800 (wide) | **Yes** |
| iPhone Duo, outer and inner | 1398 × 2034 and 2007 × 2853 | From April 2027, for apps built with the iOS 27.1 SDK or later |

## Shots
Use the invented demo shows only. The first three matter most. Captions are optional.

| # | Mac | iPhone and iPad | Caption | Demo screen |
|---|---|---|---|---|
| 1 | Shelf, as cards | Shelf | Your recordings, on one shelf | `shelf` |
| 2 | One show with its songs | Same | Band, date, venue, songs | `show` |
| 3 | Needs a Look question | Same | It asks when it isn’t sure | `needslook` |
| 4 | Playing, with Up Next open | Now Playing | No gap added between songs | `nowplaying` |
| 5 | Edit a show | Same | Fix anything yourself | `edit` |

Optional sixth, for the Mac: the iPhone page (`pairing`), "Mac to iPhone, over your Wi-Fi". It is photographed on every run, but
not in the store set, because it shows a pairing code.

For App Review only, not the store page: the purchase screen (`unlock`), attached to the purchase.

## Rules
- Show the app in use, not only a title or first screen
  ([guideline 2.3.3](https://developer.apple.com/app-store/review/guidelines/#accurate-metadata)).
- No prices in screenshots (2.3.7). Keep the purchase screen out.
- No real band, venue, person, artwork or service. Every name in `DemoShelf.swift` is invented. Look up any name you add.
- Hide any live pairing code.

## Getting them
`testPicturesForTheStore` takes all five shots on each device. The "Mac screens" and "iPhone screens" jobs keep them as JPEG, without
transparency, in the `store` folder of the `screens-mac` and `screens-iphone` downloads on each workflow run.

| Files | Pixels | Checked in the files |
|---|---|---|
| `store-mac-…` | 1440 × 900 | Yes. The black corners outside the window are filled in by `scripts/square-corners.swift` |
| `store-iphone-1206-…` | 1206 × 2622 | Yes |
| `store-iphone-1320-…` | 1320 × 2868 | Yes |
| `store-ipad-2064-…` | 2064 × 2752 | Yes |

Still to do before they are uploaded:
- Put the final name in the build. It appears in the window and on some screens.
- Look at every picture once at full size.
- The iPhone Duo sizes, if the app is submitted with that SDK. Nothing is captured for it.
