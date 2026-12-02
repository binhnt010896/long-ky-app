# Plan: App Store Header and Search Results assets (iOS 1.0)

Planned 2026-10-26. **Tests made 2026-10-26.** Nothing has been uploaded to App
Store Connect yet.

## Test results (2026-10-26)

Files are in `brand/app-store/creative/` (git-ignored). `raw/` holds the
Higgsfield outputs, and `header/` and `search/` hold the finished files, the
`-safe` review copies and contact sheets. About 11 credits used.

| Candidate | Verdict |
| --- | --- |
| **H1** `header/h1-hong-bang-sky.png` (upscaled to 5090 × 2160, then cropped) | Weak. The safe area holds only empty teal sky, while the birds and sun fall outside it. On a tight crop it shows as a plain gradient. |
| **H2** `header/h2-panorama-v1.png` (Nano Banana 2.1, 6336 × 2688) | Strongest header. Problem: the model copied the **vertical** logo dragon. It looks flat, like a sticker on the painted landscape, and its head sits above the safe area. Next: a v2 with a horizontal, painted dragon. |
| **S1 v1** | Rejected. The panels fill the whole frame, and the three panels don't share one style. |
| **S1 v2** `search/s1-triptych-v2.png` (made with a layout-guide reference) | One consistent style, good figures. The model still enlarged the arches, which pushes the Hùng King outside the safe area. |
| **S1 v2-wide** `search/s1-triptych-v2-wide.png` | v2 placed on a 1.6× canvas of its own lacquer texture, done locally. The three arches now fit the safe area. Room for one size step up (about 1.35×) if the Preview looks too empty. Before shipping, two flags beside the elephant need their **pseudo-characters** inpainted out. Quang Trung's backdrop wall also looks Chinese-style. |
| **H2 v2** `header/h2-panorama-v2.png` (an edit of v1 that keeps the landscape) | **Pick.** The dragon is now horizontal, painted rather than flat, and sits in the safe area. Its crest and claws only touch the edge. One small flaw: a second gold ball on the snout next to the flaming pearl. |
| **S1 v1b-tight** `search/s1-triptych-v1b-tight.png` (3840 × 2560, RGB) | **Current pick (2026-10-27).** Your crop of v1b-wide: an exact 3:2 crop (5299 × 3533) of the 8848-wide master, scaled down, never up. The arches fill the frame, but the outer panels go past the guaranteed safe area. |
| **S1 v1b-wide** `search/s1-triptych-v1b-wide.png` (3840 × 2560, RGB) | Previous pick. v1 with the malformed Chim Lạc removed:<br>• the four shapes on the lacquer are now gold auspicious clouds (Nano Banana inpaint), matching the existing cloud ornaments;<br>• the faint ghost birds in the left arch's sky and margin are erased.<br>Whole regions were pasted from the inpaints, not boxes, so the clouds aren't clipped. The left arch frame stays original. Then widened ×1.75 as below.<br>Lesson: adding a second image reference to an inpaint made Nano Banana return a 4096² square. Inpaint with only the image and the mask. |
| **S1 v1-wide** `search/s1-triptych-v1-wide.png` | Your first pick (2026-10-27), replacing v3-wide. v1 placed on a 1.75× canvas, so all three arches sit in the safe area. The lacquer tiles are colour-matched to v1's background. The blend is narrow beside the arches, because their outer frames touch the source edge, and wide above and below. The plain crop `search/s1-triptych-v1.png` is the same art at full size, but its outer panels fall outside the safe area. Checked at full size: the marks in the central panel's sky read as Đông Sơn drum pictographs (birds, boats, figures), not fake text. |
| **S1 v3-wide** `search/s1-triptych-v3-wide.png` | Earlier pick. Nano Banana inpainted the flags and backdrop with a mask. Only the masked patches were pasted back into v2, with soft edges: the model had re-rendered the whole image slightly, by about 8/255 on average outside the mask. The flags are plain red now, and the Chinese walls are gone, replaced by misty hills and a simple gate on a hill. Then re-widened ×1.6. |

## What was asked

> Make a plan to generate iOS Header and Search results images.
> Can use the contents in `content/` and Higgsfield as tool if needed.

App Store Connect → iOS App Version 1.0 → Product Page Information shows two
slots: **Header** (0 of 1 asset) and **Search Results**. It lists supported
sizes "5244 × 2950px and 3840 × 1646px".

## Specs

Apple doesn't put these numbers on its public product-page docs. They come
from Apple's templates, as several third-party guides report them, and they
agree with the sizes App Store Connect shows.

| Slot | Canvas | Ratio | Safe area (centred) | Format |
| --- | --- | --- | --- | --- |
| Header | **3840 × 1646** | 21:9 | 1646 × 661 | PNG/JPG, no alpha |
| Search Results | 1920 × 1280 to **3840 × 2560** | 3:2 | 2168 × 1030 | PNG/JPG, no alpha |
| Universal (fills either slot) | 5244 × 2950 | 16:9 | 1402 × 962, above centre | PNG only, no alpha |

Rules that matter for a history app:

- Every asset must suit a **4+ rating**, whatever the app's own rating.
  Action imagery is allowed, but no gore and **no weapon pointed at a person
  or at the viewer**.
- No prices, URLs, © symbols, unverifiable awards, or mentions of other
  platforms.
- Each device and orientation crops differently. Only the safe area is sure
  to show. The safe areas are small: the header's is the middle ~43% × 40%.
- Apple doesn't say what UI it draws on top of the art (icon, name, Get
  button). **Check it in the slot's Preview button before submitting.**

**Decision: one asset per slot, not the Universal one.** The Universal safe
area is tiny (1402 × 962 of 5244 × 2950), and a separate asset per slot lets
each composition fit its own crop.

## What the repo already has

| Asset | Size | Use |
| --- | --- | --- |
| `brand/landing/hong-bang-sky-landscape.png`: Lạc birds over a gold sunrise on a lacquer sky | 3168 × 1344 (**2.36:1**, almost exactly 21:9) | Ready-made header: upscale ×1.23, then crop 40 px |
| 38 era covers, `content/eras/*/cover.png`: oil-painting style | over half are 2528 × 1696 (**3:2**) | Search Results candidates. They are also style and costume references |
| `brand/logo/longky-01-circle-oxblood.png`: gold dragon on oxblood | 2048² | Motif and colour reference |
| `brand/splash/splash-dragon.png` | 1536 × 2752 | Dragon reference |
| Brand tokens (`packages/ui_kit`): lacquer `#07100f`, gold `#C9A24B` / `#E6C877`, parchment `#f2ead9` | | Palette for prompts and the final check |
| Videos in `brand/landing/video-upscaled/` | 1440 × 1080, 5 s | Too small for a 3840-wide header video. Not used |

The era covers don't work as search images as they are. Their subject (for
example Trần Hưng Đạo's face) sits in the top third, which is **outside** the
centred 2168 × 1030 safe area, so some devices would crop it off.

## Concepts

All art is **text-free**. Then one file serves the Vietnamese and English
pages, there's nothing to localise, and nothing clashes with whatever text
Apple overlays. A wordmark variant can come later if the Preview shows a need.

### Header (3840 × 1646)

- **H1: reuse.** Upscale `hong-bang-sky-landscape.png` and crop to 21:9. The
  sunrise and the centre bird sit inside the safe area, and the side birds can
  be cropped without loss. It costs one upscale and matches the app's opening
  screen and first screenshot.
- **H2: new panorama (recommended for testing).** "Four thousand years in one
  frieze": a lacquer-and-gold panorama that runs left to right, from Lạc birds
  and a Đông Sơn bronze drum, to the Bạch Đằng stakes at low tide, the Thăng
  Long citadel roofs, and finally a dawn over the Red River. A **gold dragon
  in the Long Ký logo style** coils through the centre safe area as the focal
  point. The edges stay atmospheric, since they get cropped.
  Guardrails: no recognisable modern leaders, no weapon aimed at the viewer,
  figures small and in silhouette.

### Search Results (3840 × 2560)

- **S1: new triptych band (recommended).** A dark lacquer background. Across
  the middle band (the safe area) sit three painted vignettes framed in gold
  cloud motifs: Hùng King and a bronze drum, Bà Triệu / Hai Bà Trưng on an
  elephant, and Quang Trung's march. They are styled like the era covers so
  the search tile looks like the app. The top and bottom are only texture.
- **S2: reframed cover.** Take one 3:2 era cover and use Higgsfield to move
  the subject into the centre band, extending sky and ground. This is cheaper,
  but it shows only one era.

## Higgsfield workflow

Model: **Nano Banana 2.1** (`nano_banana_2_1`). It takes image references,
supports `21:9` and `3:2`, and has a `4k` resolution option. Fallback:
**FLUX 3** (up to ten references, 4K). Final sizing uses `upscale_image`.

Following the media rules in memory: generate **one** test image per slot,
look at it and measure it, then make variants. Never batch first.

1. **References.** Upload with `media_upload`: the logo, the Hồng Bàng sky,
   and 2–3 era covers (`tran-hung-dao`, `hai-ba-trung`, `tay-son`) for
   painting style and costume.
2. **H1:** run `upscale_image` on the sky, then crop to 3840 × 1646 (step 5).
3. **H2:** make 1 test at `21:9`, `4k`. Check the composition against the
   safe-area overlay. Then make 3 variants of the best prompt.
4. **S1:** make 1 test at `3:2`, `4k`, then 3 variants. Same check.
5. **Finalise.** A new script, `brand/app-store/make_creative.py`, matching
   `make_screenshots.py`, does three things:
   - scale-and-crop each pick to the exact canvas (3840 × 1646 or
     3840 × 2560), RGB with no alpha, PNG;
   - write a `*-safe.png` review copy with the safe-area rectangle and a mock
     icon/title overlay drawn on it;
   - write a contact sheet of all candidates side by side.
   Output goes to `brand/app-store/creative/`, which is git-ignored like the
   screenshots.
6. **Review.** Check every figure for costume and anachronism errors, extra
   fingers, and garbled pseudo-text, since AI tends to invent "Chinese"
   characters on banners. If needed, fix with Nano Banana inpainting
   (`is_inpaint` plus a mask).
7. **Upload (you).** In App Store Connect, upload to Header and to Search
   Results for Vietnamese, and repeat for English if that locale exists. Use
   **Preview** on iPhone and iPad, light and dark, before *Add for Review*.

## Not in scope (possible later)

- **Header and search videos** (5–30 s, 30/60 fps): animate the final stills
  with Higgsfield image-to-video, then `upscale_video`. Do this only after the
  stills are approved.
- A wordmark or tagline version of the header.

## Spotted on the way: the iOS screenshots show Android chrome

`brand/app-store/screenshots-vi/1206x2622/01-hong-bang.png` puts an
**Android** screen inside the iPhone frame: an Android status bar (Bluetooth
icon, battery pill) and the ◼ ● ◀ navigation bar. App Review rejects iOS
screenshots that show another platform (Guideline 2.3.3/2.3.10). They need
new captures from the iOS simulator before submitting.

## Decisions needed

1. Header: **H1** (reuse), **H2** (new panorama), or generate H2 and compare
   it with H1 in Preview? I recommend the last.
2. Search Results: **S1** (triptych) or **S2** (reframed cover)? I recommend
   S1.
3. Text-free art, as planned? (Yes unless you say otherwise.)
