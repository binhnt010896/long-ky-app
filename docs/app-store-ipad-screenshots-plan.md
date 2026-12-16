# Plan: App Store screenshots for 13-inch iPad

Planned 2026-10-27. **iPad support kept** (decided 2026-10-27).
**iPad set built (2026-10-27).** It uses your simulator captures, copied from
`~/Downloads/Screenshots/{VN,EN}` into `brand/app-store/src-ipad/{vi,en}/`.
Output: 6 cards per language in `screenshots-{vi,en}/2064x2752/`, with the
street map as card 3.

All three scripts (Play Store, iPhone, iPad) now share two changes, both in
`brand/play-store/make_screenshots.py`:
- the `street-map` card in `CARDS`;
- `find_src`, which reads `SRC/<lang>/<card>.*` first, then `SRC/<card>.*`.

The raw capture folders `src-ipad/` and `src-iphone/` are git-ignored.

**Phone sets rebuilt (2026-10-27).** They come from clean recaptures: iPhone at
1170 × 2532 in `src-iphone/{vi,en}/`, Android at 1080 × 2400 in
`brand/play-store/src/{vi,en}/`. The old renumbered outputs were deleted first.
- App Store iPhone: 1206 × 2622 and 1179 × 2556.
- Play Store: 1080 × 1920.
- 6 cards per language, with no Android chrome in the iPhone set any more.

## What was asked

> How can we plan to generate screenshots for 13-inch iPad displays?

## Specs (Apple)

- **Sizes:** 2064 × 2752 or 2048 × 2732, in portrait or landscape. The 13-inch
  set is the only iPad set you must provide. App Store Connect scales it down
  for smaller iPads.
- **Count:** at least 1, up to 10.
- **Format:** PNG or JPEG, **no alpha channel**.
- Screenshots must show the app actually running on iPad
  (App Review 2.3.3). Another platform's chrome, such as Android bars, gets
  rejected.

## What the repo tells us

| Finding | Consequence |
| --- | --- |
| `TARGETED_DEVICE_FAMILY = "1,2"` in `apps/mobile/ios/Runner.xcodeproj` | The app ships for iPad, so the 13-inch screenshots are **required** before *Add for Review*. |
| `MaxWidthFrame` caps the layout at **768 pt** and centres it on lacquer. | On a 13-inch iPad (1032 × 1376 pt portrait) the app is a 768-pt column with ~132-pt lacquer bars on each side. In landscape (1376 pt wide) the bars are much bigger. **Portrait** screenshots look best. |
| **No Xcode installed.** `xcode-select` points at CommandLineTools, and `simctl` is missing. | No iPad or iPhone simulator on this Mac yet. |
| `brand/play-store/src/` (the raw captures the iPhone script reads) no longer exists, and the current iPhone set shows Android chrome. | Raw captures need redoing anyway, for iPhone as well as iPad. |
| `brand/app-store/make_screenshots.py` already makes the iPhone set: same 5 cards, vi/en copy, lacquer background, device mock-up. | Reuse its cards, copy, background and fonts. Only the layout and the device frame are new. |
| `apps/mobile/web/` exists | A fallback capture path without Xcode (step 1b). |

## Decision first: keep iPad support?

Apple doesn't let a later update drop a device family the app has already
shipped for. So decide **before 1.0 goes out**:

- **Keep iPad (current setting).** Make the 13-inch set below. iPad users get
  the centred 768-pt column.
- **iPhone-only** (`TARGETED_DEVICE_FAMILY = 1`). No iPad screenshots needed.
  iPad users run the iPhone app in compatibility mode. This is fast, but it
  closes off a native iPad version on this app record.

The rest of this plan assumes **keep iPad**.

## Steps

### 1. Raw captures (2064 × 2752, portrait)

**1a. Recommended: iPad simulator.**

1. Install Xcode, then run
   `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`.
   This needs your password. Then add the iOS Simulator runtime.
2. Boot **iPad Pro 13-inch (M4)** and set a clean status bar:
   `xcrun simctl status_bar booted override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3`
3. Run `flutter run -d "iPad Pro 13-inch (M4)"` from `apps/mobile`.
4. On each of the 5 card screens, capture with
   `xcrun simctl io booted screenshot brand/app-store/src-ipad/<name>.png`.
   The 5 screens are the same as the iPhone set: `hong-bang`, `map`,
   `quang-trung`, `son-tinh`, `khang-chien`. Each capture comes out at native
   2064 × 2752.
5. In the same session, boot **iPhone 17 Pro Max** and capture the same 5
   screens into `src-iphone/`. That fixes the Android chrome in the iPhone set.

**1b. Fallback without Xcode: Flutter web.**

- Run `flutter run -d web-server` and open it in the in-app browser with the
  viewport at 1032 × 1376 and DPR 2. That gives 2064 × 2752 captures.
- It's the same Flutter UI, but it has no iOS status bar, and web rendering or
  Firebase may differ slightly.
- It's acceptable inside a device frame. Use it only if installing Xcode isn't
  an option.

### 2. Composition: `make_screenshots_ipad.py` (new, beside the iPhone script)

- **Canvas** 2064 × 2752 (3:4). It's much wider than the phone canvas
  (0.46), so this is a **new layout**, not the phone one scaled:
  - **Top ~24%:** eyebrow, a 2-line Playfair headline (gold on the second
    line) and the italic subline. Same copy as `CARDS`, vi and en.
  - **Below:** an **iPad Pro mock-up**, upright with no tilt:
    - about 78% of the canvas width;
    - thin even bezels, rounded corners, and the front camera dot on the
      landscape edge;
    - no Dynamic Island;
    - the device runs off the bottom edge, so the screen stays large.
  - Same lacquer gradient, gold glow and dust as the iPhone set, with the
    card's tint.
- **Imports** `CARDS`, `background()`, the fonts and `spaced()` from the
  existing scripts (the iPhone script already imports the Play script the
  same way).
- **Output:** `brand/app-store/screenshots-{vi,en}/2064x2752/NN-<name>.png`.
  These paths are already git-ignored.
- The script runs a check that each file is 2064 × 2752, RGB, with no alpha.

### 3. Review

1. Send a contact sheet of all 10 (5 cards × 2 languages).
2. At full size, check the headline length in both languages; Vietnamese
   diacritics need line height.
3. Check that the lacquer bars at the screen edges read as intended. If they
   look empty, a mitigation is to frame tighter on the 768-pt column.

### 4. Upload (you)

In App Store Connect → iOS App 1.0 → **iPad 13" Display**, drag in the 5 files
for Vietnamese, then the 5 for English.

## Costs and risks

- **No Higgsfield credits needed.** Everything comes from real app captures
  plus PIL.
- Installing Xcode is large (~10+ GB) but needed anyway for building and
  testing iOS locally.
- If App Review flags the bars as "not optimised for iPad", the fix is in the
  app (an iPad layout), not the screenshots. That's out of scope here.
