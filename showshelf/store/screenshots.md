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
| 5 | iPhone page, show list | Copied shows | Mac to iPhone, over your Wi-Fi | `pairing` (Mac) |
| 6 | Edit a show | Edit a show | Fix anything yourself | `edit` |

For App Review only, not the store page: the purchase screen (`unlock`), attached to the purchase.

## Rules
- Show the app in use, not only a title or first screen
  ([guideline 2.3.3](https://developer.apple.com/app-store/review/guidelines/#accurate-metadata)).
- No prices in screenshots (2.3.7). Keep the purchase screen out.
- No real band, venue, person, artwork or service. **One demo show uses "Hobart College Field House"; Hobart is a real college.**
  Leave that show out or rename the venue in `DemoShelf.swift`.
- Hide any live pairing code.

## Getting them
The workflow already photographs most screens in demo mode (`screens-mac` and `screens-iphone` on each run). Still needed:
- iPhone: the runner uses an iPhone Pro simulator, which should give 1206 × 2622. Check the files.
- Mac: the test photographs the window at its own size. Apple needs an exact 16:10 size, so set the window to one or place the
  picture on a plain background, then flatten it to remove transparency.
- iPad and large iPhone: nothing is captured yet.
- The final name must be in the build first; it appears in the window.
