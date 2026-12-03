# Admin CMS: Flutter web → Next.js migration plan

Branch: `feat/admin-nextjs` · Status: **Phases 1–4 built and tested; Phase 5 verification done locally; cutover (6) and cleanup (7) waiting on the setup steps in §11** · Written 2026-12-02

The Long Ký CMS (`apps/admin`, Flutter web, ~4.4k lines of Dart + ~1.3k lines of tests) is rebuilt as a
Next.js app with a new UI. Every current capability is kept (§3 lists each one), the bugs found during the
inventory are fixed (§4), and the backend doesn't change: the Cloudflare Worker `services/cms_api` stays as it is,
and so do its API, Google sign-in via Firebase Auth, the email allowlist, and Firebase Hosting on
`long-ky-admin.web.app`.

---

## 1. What the admin is today (inventory)

**Stack:** Flutter web · Riverpod · go_router · firebase_auth (Google popup) · `http` → Worker ·
`core_domain` (Dart, shared with CLI/CI) for `ContentFormatter` + `ContentValidator`.

**Data model.** One `GET /content` loads every `content/**/*.json` at `main`'s head plus `sha`. The
whole CMS is an in-memory **draft**: `baseline` (as loaded), `files` (edited), `deletedPaths`.
`pendingChanges` = changed paths → new text, or `null` for a delete, which is exactly the body of `POST /commit`.
Every edit is re-serialised by the canonical formatter so a one-field change produces a one-line diff.

**Worker API (unchanged):**

| Call | Use |
| --- | --- |
| `GET /content` | `{sha, files}` — load / reload the draft |
| `POST /commit {baseSha, files, message}` | atomic commit; **409** = `main` moved → reload, no merge |
| `PUT /media?path=` (raw bytes) | upload/replace an original in R2 `long-ky-sources` (old one backed up) |
| `GET /media?path=` | download the untouched original |
| `POST /publish {dryRun, mode:'incremental', expectedSha?}` | trigger the publish workflow |
| `GET /publish/status` | latest run `{status, conclusion, htmlUrl, createdAt, headSha?, title?}` or `null` |
| `GET /publish/dry-run-ok?sha=` | K3 gate: a successful dry run exists for *this exact* sha |

Auth: `Authorization: Bearer <Firebase ID token>`, fetched fresh per request. Responses are always
decoded as UTF-8, because of the Vietnamese diacritics. Errors come back as `{error}` JSON or plain text.
CORS allows `CMS_ORIGIN` (`https://long-ky-admin.web.app`) plus any `localhost` origin, so **keeping the same
hosting origin means the Worker needs no change.**

**External URLs:** CDN media `https://media.binh-nt.dev/media/<key>?v=<v>` (from
`content/media-manifest.json`), narration `https://media.binh-nt.dev/audio/vi/<kind>/<slug>.mp3?v=<hash>`
(from `content/audio/narration-jobs.json`).

---

## 2. Target architecture

### 2.1 Stack

| Concern | Choice | Why |
| --- | --- | --- |
| Framework | **Next.js 15 App Router, `output: 'export'`**, React 19, TypeScript `strict` | All data goes through the Worker with a browser-held ID token, so there's no server rendering to gain. A static export keeps Firebase Hosting, the same origin and the same CORS. |
| UI primitives | **Radix UI** (Dialog, AlertDialog, Popover, Select, Tabs, Toast, Tooltip, Checkbox, ToggleGroup) | Accessible behaviour without a component library's look; we style every piece ourselves (§6). |
| Styling | **CSS Modules + `tokens.css`** (OKLCH custom properties) | Hallmark's locked-token discipline; no Tailwind class soup in a form-heavy app. |
| Draft state | **Zustand** store around a **pure** `draft` module | The pure functions port 1:1 from `ContentDraftController` and are unit-tested without React. |
| Server state | plain hooks | `publishStatus` polled every 10 s while a run is going; `dryRunOk(sha)` re-checked whenever the sha on screen changes. (TanStack Query turned out unnecessary.) |
| Forms | local state + a small `unsaved` store | Per-form dirty tracking → "unstaged edits" guard (§4 fix B5). Save logic lives in pure functions (`lib/content/forms.ts`, `eventFieldsFromForm`). |
| Auth | Firebase JS SDK v11 (`firebase/auth`, `signInWithPopup(GoogleAuthProvider)`) | Same project `long-ky-app`, same web app config (moved from `firebase_options.dart` to `NEXT_PUBLIC_FIREBASE_*`). |
| Validation | **Ajv 2020** (`ajv/dist/2020`) + TS port of the referential rules, run in a **Web Worker** | The schemas are draft 2020-12. The corpus is ~2 MB of JSON, so validation runs off the main thread with a 250 ms debounce. |
| Diff view | `diff` (jsdiff) | New Publish review (§5). |
| Tests | **Vitest + React Testing Library + jsdom + MSW**, plus an in-memory fake Worker (`lib/api/fake-backend.ts`) | §7. End-to-end flows were checked in the browser through demo mode (§11) rather than Playwright. |
| Lint/format | ESLint (next + jsx-a11y), Prettier, `tsc --noEmit` | |

### 2.2 Location and coexistence

- New app at **`apps/admin_web/`**. The Flutter app stays untouched in `apps/admin/` until cutover sign-off
  (§8), so we keep a rollback.
- Same Firebase Hosting **target** `long-ky-admin`. The new `firebase.json` points `public` at
  `apps/admin_web/out`. During development, preview deploys go to a **hosting channel**
  (`firebase hosting:channel:deploy next-preview`). Channel URLs are not `CMS_ORIGIN`, so for a live
  preview against the real Worker we either (a) temporarily add the channel origin to the Worker's CORS
  check, or (b) test previews via `localhost` only. **Recommendation: (b)** — no Worker change at all.

### 2.3 Source layout

```
apps/admin_web/
  app/
    layout.tsx                 fonts, tokens, <Providers>, theme bootstrap (no-flash script)
    sign-in/page.tsx
    (shell)/layout.tsx         auth gate + side rail + staged-changes tray
    (shell)/page.tsx           Overview (was Dashboard)
    (shell)/eras/page.tsx      Content tree + period pane
    (shell)/eras/[slug]/page.tsx   Era editor (see 2.4 for static-export routing)
    (shell)/events/page.tsx
    (shell)/people/page.tsx
    (shell)/media/page.tsx     ?focus=<path> opens that item
    (shell)/publish/page.tsx
  src/
    lib/api/        cms-api-client.ts, errors.ts (CommitConflictError, CmsApiError)
    lib/auth/       firebase.ts, use-auth.ts, id-token.ts
    lib/content/    json.ts (lossless parse/print), formatter.ts, slugify.ts,
                    draft.ts (pure model + every mutation), references.ts,
                    media-refs.ts, media-manifest.ts, narration.ts,
                    person-asset-path.ts, png.ts, image-probe.ts
    lib/validation/ validator.ts (Ajv + referential rules), anniversary.ts,
                    event-inlining.ts, validator.worker.ts
    lib/search/     jump-index.ts (draft → ⌘K entries, diacritic-insensitive match)
    state/          draft-store.ts (Zustand), media-session-store.ts, theme-store.ts,
                    draft-persistence.ts (IndexedDB save/restore)
    components/     shell/, fields/ (LocalizedField, YearRangeField, EventYearField,
                    AnniversaryField, CitationField, HexColorField, FigurePicker,
                    EventPicker), media/ (MediaSlot, MediaReplaceDialog),
                    narration/ (NarrationPanel, NarrationBadge), events/ (EventSheet,
                    DeleteEventDialog), ui/ (Button, IconButton, Chip, Field, Toast…)
    styles/         tokens.css, globals.css
  test/             fixtures/, msw/handlers.ts, setup.ts
  e2e/              smoke.spec.ts
```

### 2.4 Static export and the era editor URL

*Changed during the build.* A static-export dynamic segment (`/eras/[slug]`) makes every era link a full
page load, which would throw away the in-memory draft. The era editor is therefore **`/era/?slug=<slug>`**
(a query parameter, so it's a client-side navigation). Old `/eras/<slug>` links still work:
`apps/admin_web/firebase.json` has a regex redirect `^/eras/([^/]+)/?$` → `/era/?slug=:1`, covered by
`test/firebase-config.test.ts`. People and Events gained `?id=` deep links, and Media keeps `?focus=`.

### 2.5 The hard part: formatter and validator parity with Dart

CI (`content-check.yml`) still gates every commit with the **Dart** `format_content.dart --check`,
`validate_content.dart` and the `core_domain` tests. The CMS used to share that exact code. After the port,
the TypeScript code has to produce **identical bytes** from the formatter and **equivalent verdicts** from the
validator. The repo already has a precedent for this: `tool/event_inline.mjs` is a JS twin of Dart code, kept
honest by a parity test in CI. We follow the same pattern.

**Formatter.** A naive `JSON.stringify(x, null, 2) + '\n'` is **not** byte-identical. All 37 era files plus
`streets/hcm.json` contain `"depth": 0.0` / `1.0`. Dart round-trips them as `0.0`, while JS writes `0`, so every
era edit would rewrite unrelated lines. Plan: a small lossless JSON parser/printer (`lib/content/json.ts`,
~150 lines) that

- keeps a number's double-ness (integral values that were written with a fraction or exponent print as `N.0`,
  as Dart does),
- keeps key insertion order even for integer-like keys (a JS object would reorder `"1"`, `"2"` to the front;
  use an ordered representation),
- matches Dart's `JsonEncoder.withIndent('  ')` string escaping.

**Parity gate:** `format(parse(f)) === f` for **every** `content/**/*.json` in the repo (the corpus is
already canonical, so this is an exact round-trip test), plus targeted fixtures for escapes, empty
objects/arrays, nested empties, unicode and doubles.

**Validator.** Port `ContentValidator.validateAll` (493 lines) plus `anniversary.dart`, `event_inlining.dart` and
the needed bits of `json_util.dart` to TS. Schema checks use Ajv 2020 with `allErrors`. Ajv's messages
differ from Dart `json_schema`'s, so parity is defined as **the same set of (file, rule-kind) failures and the
same `isValid`**, not identical wording.

**Parity gate:** add a `--json` flag to `tool/validate_content.dart` (a tiny, additive change) that prints
`{issues:[{file,message}], counts}`. A Node script then runs both validators over (a) the real corpus, which must
both be valid with equal counts, and (b) ~30 **mutation fixtures**, one per referential rule: a dangling
character ref, a figureId off the roster, an unknown period, an index/disk mismatch, a slug ≠ filename, a
standalone event without a dated year, one without a hero, a bad anniversary, a duplicate id, and so on. Per
file, the issue counts must match. This runs in CI.

*Alternative considered:* compile `core_domain` to JS with `dart compile js` and call it from the app. That
gives one source of truth, but it ships a ~300–500 KB dart2js blob, needs the Dart SDK in the admin build, and
dart2js numbers are JS numbers anyway, so the `0.0` problem comes back in the formatter. **Decided (2026-12-02):
TS twin + CI parity gate**, which matches the existing `event_inline.mjs` approach.

---

### 2.6 Admin roles (added 2026-12-02)

| Role | Signs in with | Can |
| --- | --- | --- |
| **Superadmin** | Google — an email in the Worker's `SUPERADMIN_EMAILS` (`binhnt.010896@gmail.com`) | everything, plus the **Admins** screen |
| **Admin** | email + a password the superadmin sets | edit, commit and publish content; change their own password |

- The account lives in Firebase Auth (normal email/password sign-in in the browser). **Authorisation lives
  in the Worker**: a Cloudflare KV namespace `ADMINS` maps each email to the Firebase uid the Worker itself
  created. A password account someone else registered for the same email never matches.
- Setting a new password bumps the record's `boundAt`; sessions that signed in before it are refused, so
  a reset signs the admin out everywhere. Removing an admin deletes the KV record first (access ends at
  once), then the Firebase account (so the email can be added again later).
- Creating, re-passwording and deleting accounts uses the Identity Toolkit admin API with a service
  account (`FIREBASE_SA_KEY` Worker secret). Without it the Admins screen says so (HTTP 501); everything else
  works.
- New Worker routes: `GET /me` (email + role), `GET/POST/DELETE /admins`, `POST /admins/password`
  (superadmin only, 403 otherwise). The superadmin email can't be added as an admin, and Google is the only
  way in for it.

## 3. Feature parity matrix (nothing may be dropped)

Each row has a Vitest test (unit or component) unless marked *e2e*.

### Shell, auth, appearance
| # | Feature (Flutter source) | Next.js home |
| --- | --- | --- |
| S1 | Google sign-in popup, error text (incl. `FirebaseAuthException.message`), loading state, allowlist note (`sign_in_screen.dart`) | `app/sign-in` |
| S2 | Route guard: signed-out → `/sign-in`; signed-in on `/sign-in` → `/` (`app_router.dart`) | `(shell)/layout.tsx` + sign-in redirect |
| S3 | Nav: Dashboard, Content, Events, People, Media, Publish; Content stays active on `/eras/*` | side rail |
| S4 | Menu: Appearance dialog + sign out showing the user's email | rail footer |
| S5 | Theme mode Light/Dark/Auto, persisted (`cms.themeMode`); accent swatches Slate/Blue/Teal/Green/Oxblood, persisted (`cms.seedColor`); still works when storage throws (`theme_prefs.dart`) | `theme-store.ts` (localStorage in try/catch) |
| S6 | Fresh ID token on every request; UTF-8 decoding; `{error}` extraction; 409 → `CommitConflictError` (`cms_api_client.dart`) | `cms-api-client.ts` |

### Overview (Dashboard)
| D1 | Counts of eras / people / periods, each a link | Overview |
| D2 | Validity summary (valid, or N issues), unsaved-change count, "Go to Publish" | Overview + global tray |
| D3 | Load error + **Retry** (reload) | shared `<LoadError>` |

### Content tree (periods + eras)
| C1 | Periods sorted by `order`, eras nested and sorted by global `order`, era count, per-era issue-count badge, draft marker | `/eras` |
| C2 | Period up/down reorder (renumbers `order`) | `reorderPeriod` |
| C3 | Era up/down nudge (swaps `order` with its neighbour, no other files touched) | `nudgeEraOrder` |
| C4 | Move an era to another period | `moveEraToPeriod` |
| C5 | New period dialog: title/kicker vi+en, id auto-slugified from the vi title until edited, locked after creation, default yearRange + accent `#5f8f74`, `order` appended | `addPeriod` |
| C6 | New era dialog: title/kicker/subtitle, slug suggestion, accent, primary source (work required), "Create as draft" (default on), placeholder event moved into `events.json` as a `{ref}`, `index.json` updated, global order = max+1, then navigate to the era | `addEra` |
| C7 | Period pane: title/kicker/subtitle, YearRange (display + BCE toggles), accent hex + swatch, cover MediaSlot, Stage | period panel |
| C8 | Delete period: blocked with a list while it has eras, otherwise confirm; remaining periods renumbered | `deletePeriod` |

### Era editor (`/eras/:slug`)
| E1 | Header: slug, DRAFT chip, Guided / Events / Images / Raw JSON tabs, delete | era page |
| E2 | Per-era validation issues listed | issue panel |
| E3 | Guided: draft toggle (removes the key when off), bilingual title/kicker/subtitle/overview, Stage | Guided tab |
| E4 | Events tab: ordered list (n, title vi, year, kind, id); move up/down; edit; remove from era (disabled when it's the last event; the event becomes standalone); delete permanently; "Add existing event (N standalone)"; "Add event" | Events tab |
| E5 | Images tab: cover; scene layers (image slot, or a note for non-image layers; video slot); event heroes (slot, or "no hero image") | Images tab |
| E6 | Raw JSON: edit, Stage (reformat; invalid JSON shows an error and stages nothing) | Raw tab (CodeMirror 6, JSON mode) |
| E7 | Delete era: type the slug to confirm, note that its events are kept as standalone events, removes the file and the `index.json` entry, goes back to `/eras` | `deleteEra` |
| E8 | "not found in the loaded draft" state | era page |

### Events (registry)
| V1 | Title with total + standalone count; filter All / Standalone only (N) / Era: slug; search over title vi/en, id, year | `/events` |
| V2 | Row: era or Standalone chip, narration badge, edit, move/add to era (menu without the current era), remove from era (rules as E4), delete | row |
| V3 | New standalone event | EventSheet |
| V4 | **Event editor**: id (auto from title, locked after creation; helper text explains why); title, summary, body, details (vi/en); kind (historical / semi-historical / legend); year (dated toggle, BCE, ≈ approximate, auto display "≈ 938 TCN"/"938 BCE"/"Huyền sử"/"Legend" until hand-edited); anniversary (on/off, day, month 1–12, solar/lunar; bad day → 0 so validation flags it); citation (work required, section vi/en, author); pull quote (toggle, text, attribution); figures (standalone: roster people only; in an era: picking someone adds them to the roster); related events (any event except itself, search, era neighbours shown by default); narration panel (edit only); hero (existing one shown as a MediaSlot and preserved, otherwise a "create slot" option with default path `eras/<era>/events/<id>.png` or `events/<id>/hero.png` and a lacquer caption); save rules (id, title vi and citation work required) | `EventSheet` |
| V5 | Delete dialog lists the era it is removed from, the events whose "related" lose it, and streets that lose it as a target or get removed; type the id to confirm; the cascade drops empty `relatedEventIds` and removes streets with no targets left | `DeleteEventDialog` + `deleteEvent` |
| V6 | `moveEventToEra` puts the event's figures on the target roster; an era always keeps at least one event | draft.ts |

### People
| P1 | List sorted by en name, count, search (vi/en/id), filters "Missing portrait" and "Unused", narration badge | `/people` |
| P2 | New person: vi name, id slug suggestion (locked), en = vi on create | dialog |
| P3 | Detail: name/epithet/bio vi+en (epithet/bio removed when both are empty), Stage | person panel |
| P4 | Avatar / Full body slots; "Add …" creates the asset ref at `eras/<first-era>/characters/<id>-<avatar|full>.png` (or `people/…`) and opens upload | `PersonImageSlot` |
| P5 | Legacy portrait slot with its two caption variants | person panel |
| P6 | "Photo fidelity confirmed" reminder checkbox (session only, never saved) | person panel |
| P7 | Narration panel; "Used in" era chips | person panel |
| P8 | Delete: blocked while referenced (**eras and standalone events** — see bug B3), otherwise confirm | `deletePerson` |

### Media
| M1 | Every referenced path (periods, era covers, scene layers + videos, era event heroes, standalone heroes, person portrait/avatar/fullBody), grouped by usage | `media-refs.ts` |
| M2 | Count, "N missing" chip, search path/usage, "Missing only" filter (excludes items replaced this session), grid with Missing/Replaced badges, video tile icon, "+N more" usages | `/media` |
| M3 | `?focus=<path>` opens that item | `/media` |
| M4 | **Replace dialog**: usage chips; preview background checker/black/white/magenta; zoom/pan (`InteractiveViewer`); current dimensions + served WebP KB; looping muted video preview with size and duration; download original (from R2) with its MB; pick file limited to the slot's extension; picked dimensions/KB, or MB for a video; warnings for aspect >1 %, smaller image, and PNG alpha → opaque; upload or replace; error text; backup note | `MediaReplaceDialog` |
| M5 | Session cache of replaced bytes shown everywhere that path appears (MediaSlot, grid, dialog) | `media-session-store.ts` (object URLs, revoked on sign-out) |
| M6 | MediaSlot: label, caption, thumbnail / video icon / not-published / error, Upload… vs Replace… | `MediaSlot` |

### Narration
| N1 | Index from `narration-jobs.json` (`kind/slug`), tolerant of a missing or malformed file | `narration.ts` |
| N2 | Panel: empty / queued / ready; play/pause, seek, `m:ss / m:ss`, playback error text, chars + hash chips, open mp3, copy link (toast), collapsible script; player created on first play and reset when the clip URL changes | `NarrationPanel` (native `<audio>`) |
| N3 | Badge with a tooltip showing the duration | `NarrationBadge` |

### Publish
| U1 | Pending list: `+ new`, `~ changed`, `− deleted` | `/publish` step 1 |
| U2 | Commit blocked while there are validation issues, nothing staged, or a request in flight; commit message (default `content: edit via CMS`); 409 → "reload the draft and redo your edit" | step 1 |
| U3 | Dry run; **Publish for real** unlocked only when `dryRunOk(baseSha)` for the sha on screen; `expectedSha` sent on a real publish | step 2 |
| U4 | Status polled every 10 s until done, plus a manual refresh; run title/status/conclusion and "View run" link; poll errors swallowed; the gate is re-checked whenever `baseSha` changes | step 2 |

---

## 4. Bugs found in the current admin (fixed in the port, each with a regression test)

| # | Bug | Fix |
| --- | --- | --- |
| B1 | **Data loss:** the era editor's Raw JSON text is seeded once (`if (_rawController.text.isEmpty)`). Add or reorder an event in the Events tab, open Raw JSON, press Stage, and the stale text overwrites the era, **silently dropping the event changes**. | Raw tab is derived from the current draft. If the file changed underneath an unsaved raw edit, show "File changed since you started editing: Reload / Overwrite". |
| B2 | The Dashboard "Periods" card links to `/periods`, which doesn't exist. | Link to `/eras`. |
| B3 | Deleting a person who is featured only by a **standalone event**: the UI checks era references only, `deletePerson` throws a `StateError`, the exception goes unhandled, and the user gets no feedback. | The guard dialog lists eras **and** standalone events. |
| B4 | Event editor "Related events" shows `.take(40)` of the registry order, so a selected event past position 40 can't be seen or deselected. | Selected events are always shown first (as removable tokens); search results are capped separately. |
| B5 | Period/person/era guided forms lose unstaged edits silently on navigation, and closing the tab loses the whole staged draft. | Dirty-form guard on in-app navigation, a `beforeunload` prompt, and the IndexedDB draft restore. |
| B6 | `draft.validate()` runs synchronously in every screen's build: the full corpus is re-validated on each rebuild. | One memoised validation per draft revision, in a Web Worker. |
| B7 | The Media "N missing" count includes items already replaced this session, while the filter excludes them. | Both use the same predicate. |
| B8 | HexColorField accepts anything and the swatch just goes blank. | Inline `#rrggbb` validation; Stage disabled while invalid. |
| B9 | Era up/down swapped `order` with the neighbour in the *global* list, so nothing visibly moved when two periods' orders interleave. | Swap with the neighbour in the same period. |
| B10 | The event year's display text never auto-filled: the "edited by hand" flag started out true. | It follows the number until the text is typed by hand. |
| B11 | Saving an event rebuilt it from the form: `slug` was dropped, every key reordered, and empty `en` / `approximate: false` added — a big diff for a one-field edit. | Form fields are merged into the existing object in place (`mergeManaged`, `locValue`, `keepShape`). |
| B12 | **Data loss:** citations carry `url` and `note` fields the form doesn't show; saving an event deleted them (and dropped an empty `figureIds`). | `citationValue` keeps every field it doesn't edit; untouched id lists are written back verbatim. |
| B13 | An era whose `period` doesn't exist disappeared from the Content tree, so it couldn't be found or fixed. | An "Eras with no period" group with the move-to-period menu. |
| B14 | Untouched guided forms still wrote: e.g. staging an era with no `overview` added an empty one. | Empty fields the file never had are skipped. **Proof:** opening and staging every period, era, person and event in the repo without edits produces zero changes (`forms.test.ts`, `events-corpus.test.ts`). |

---

## 5. UI revamp (Hallmark)

**Pre-flight findings**

- Brand fonts: **Playfair Display** (display) + **Be Vietnam Pro** (body), self-hosted woff2 in
  `apps/landing/src/assets/fonts` (`apps/landing/src/styles/_tokens.scss` L3–8).
- Brand palette: lacquer `#07100f`, gold `#c9a24b`, parchment `#f2ead9` (`_tokens.scss` L2–6), oxblood
  `#4B0102` (`theme_prefs.dart`).
- No motion library, no existing Hallmark stamp, no `design.md`.
- **Kept:** brand fonts and palette. **Added:** an OKLCH token system, a component state discipline, and
  layouts.

**Inferred brief** (the brief left the design to me): *audience* = the one allowlisted
editor-maintainer, bilingual, on a desktop, in long sessions · *use* = stage content edits safely, then commit →
dry run → publish · *tone* = **utilitarian-editorial**: an archivist's ledger, not a SaaS dashboard.

**Hallmark · plan**

- **Genre** · editorial (a content-led archive tool)
- **Shell** · N3 side-rail (collapses to a top bar below 768 px) · no marketing footer; the rail foot
  carries the account menu
- **Page shapes** · Overview = *Index-First* (a ledger of what needs attention, not stat cards) · Publish
  = *Narrative Workflow* (three numbered stages: Review → Commit → Dry run & publish) · editors = a
  two-pane list/detail workbench with hairline separators instead of cards
- **Theme** · custom, *"lacquer and parchment archive ledger"*. Light: parchment paper
  `oklch(95% 0.02 85)`, lacquer ink `oklch(18% 0.02 170)`. Dark: lacquer paper `oklch(16% 0.015 170)`,
  parchment ink. Accent = brand gold `oklch(72% 0.11 85)`, used at under 5 % (focus, selection, primary
  action). Danger = oxblood `oklch(35% 0.12 25)`. **The five existing accent picks stay** (S5) as alternative
  accent tokens, and **brand gold is the new default** (decided 2026-12-02; slate still available). A
  stored `cms.seedColor` keeps winning, so anyone who picked an accent before sees no change.
- **Type** · Playfair Display (roman only) for page titles · Be Vietnam Pro for everything else (built for
  Vietnamese diacritics) · **IBM Plex Mono** for ids, slugs, paths and the JSON editor (+1 font). Tabular
  numerals for counts and years.
- **Motion** · cut: 120–160 ms opacity/transform on dialogs and toasts only, nothing else;
  `prefers-reduced-motion` respected
- **States** · every control ships all 8 (default, hover, focus-visible, active, disabled, loading, error,
  success); focus ring in gold at ≥3:1, shown instantly

**Changes that make the CMS easier to use** (UI only; data rules unchanged):

1. **Staged-changes tray** always visible in the rail: pending file count, validity dot, "Review &
   publish →". It replaces the "Staged — commit from Publish" snackbar on every Stage.
2. **Validation panel**: issues grouped by file, each linking to the editor that fixes it (era → its page,
   people.json → People, events.json → Events filtered to the id when the message names one).
3. **Publish review diff**: per-file unified diff (baseline vs draft) before committing, so the editor sees
   exactly what goes to `main`. New, read-only, no API change.
4. **Event editor as a right-hand sheet** (wide, scrollable, sectioned) instead of a fixed 640×640 modal.
   Figures and Related events become **searchable multi-select comboboxes** instead of 150+ chips.
5. **Side-by-side bilingual fields** kept (vi | en), with the vi column marked as schema-required.
6. **Raw JSON** in CodeMirror 6: syntax highlighting, bracket matching, parse errors at line and column.
7. Long ids, paths and Vietnamese titles never break layouts (`overflow-wrap:anywhere`, `min-width:0`,
   truncation with a tooltip on rows).

8. **⌘K jump-to** (included, decided 2026-12-02): `cmdk` inside a Radix Dialog, opened with ⌘K / Ctrl+K
   from anywhere in the shell (and a "Jump to…" button in the rail for discoverability). The index is
   built from the draft:
   eras (vi/en title, slug), periods, people (vi/en name, id), events (vi/en title, id, display year),
   media paths, plus the six screens and actions "Review & publish" and "Reload draft". Matching ignores
   diacritics (reuses the `slugify` table), so `hong bang` finds *Hồng Bàng*. Picking a result navigates:
   era → `/eras/<slug>`, period → `/eras` with it selected, person → `/people?id=`, event → `/events?id=`
   (opens the sheet), media → `/media?focus=`. The People and Events pages therefore gain `?id=` deep links,
   which `?focus=` on Media already has.
9. **Draft restore after reload** (included, decided 2026-12-02): after every staged change, the store
   writes `{uid, baseSha, pendingChanges, savedAt}` to IndexedDB (`idb-keyval`, key per Firebase uid,
   debounced 500 ms, wrapped in try/catch, so private windows still work without it). When the
   app starts:
   - **same `baseSha` as the fresh load** → banner "Restore N staged changes from 14:32?" with
     Restore / Discard. Restore replays `pendingChanges` onto the loaded baseline (re-formatted).
   - **`main` moved** → never auto-applied (it would bypass the 409 conflict rule). The banner offers
     *Download as JSON* (the pending files, so nothing is lost) and *Discard*.
   - The saved draft is cleared on successful commit, on Discard, and on sign-out. A different uid
     never sees it.
   The `beforeunload` prompt (B5) stays as the first line of defence.

**Slop guards for this app:** no card-in-card, no gradient buttons, no stat-card dashboard, no emoji
icons (Phosphor icons, already a repo dependency in landing), no pure black or white, no italic headings,
no invented numbers (every count comes from the draft).

---

## 6. Design tokens (sketch, finalised in Phase 4)

```css
/* Hallmark · app: Long Ký CMS · genre: editorial · theme: custom (lacquer & parchment ledger)
 * paper oklch(95% 0.02 85) · accent oklch(72% 0.11 85) gold · Playfair Display + Be Vietnam Pro + IBM Plex Mono */
:root {
  --color-paper: oklch(95% 0.02 85);   --color-paper-2: oklch(92% 0.022 85);
  --color-ink: oklch(18% 0.02 170);    --color-ink-muted: oklch(42% 0.02 170);
  --color-rule: oklch(82% 0.02 85);    --color-accent: oklch(72% 0.11 85);
  --color-accent-ink: oklch(30% 0.06 85); --color-danger: oklch(35% 0.12 25);
  --color-ok: oklch(48% 0.09 150);     --color-focus: var(--color-accent);
  --font-display: 'Playfair Display', serif; --font-body: 'Be Vietnam Pro', system-ui, sans-serif;
  --font-mono: 'IBM Plex Mono', ui-monospace, monospace;
  --space-1: 4px; --space-2: 8px; --space-3: 12px; --space-4: 16px; --space-6: 24px; --space-8: 32px;
  --radius-sm: 4px; --radius-md: 8px;
  --ease-out: cubic-bezier(.2,.7,.2,1); --dur-fast: 120ms; --dur-med: 160ms;
}
/* [data-theme=dark] / prefers-color-scheme: paper ↔ lacquer, ink ↔ parchment; [data-accent=…] swaps --color-accent */
```

---

## 7. Testing strategy ("no bugs" = proven by tests, not asserted)

**Targets:** `src/lib/**` ≥ 95 % lines and branches; components ≥ 80 %; CI fails below the thresholds.

1. **Pure domain unit tests (Vitest)**, written first (red → green), one file per module:
   - `json.ts` / `formatter.ts`: escapes, doubles (`0.0`), key order, empties, unicode, plus the **corpus
     round-trip** over every repo content file.
   - `slugify.ts`: every Vietnamese diacritic in the map, `đ`, punctuation runs, trimming.
   - `draft.ts`: **port all 36 cases of `apps/admin/test/content_draft_test.dart`**, then add cases for each
     mutation edge: reorder clamping, nudge at the ends, a swap that touches only two files, delete
     cascades (related, street keeps targets vs removed), remove-last-event guard, move from standalone, move
     to the same era (no-op), `ensureInRoster` idempotence, `addEra` inline → registry conversion,
     `settled()`, `pendingChanges` for create→delete of a new file (must vanish, not become `null`), invalid
     era JSON skipped by every getter.
   - `media-refs.ts` (port 4 tests + standalone heroes + videos), `media-manifest.ts`, `narration.ts`
     (port 3 + malformed file), `person-asset-path.ts`, `png.ts` (alpha types 0/2/3/4/6, truncated,
     non-PNG), `cms-api-client.ts` (MSW: headers, UTF-8 Vietnamese body, `{error}` vs text, 409 → conflict,
     `null` status, query encoding of paths).
   - `validator.ts`: one test per rule + the **Dart parity harness** (§2.5) in CI.
   - `jump-index.ts`: diacritic-insensitive matching (`hong bang` → *Hồng Bàng*, `đ` → `d`), every
     entity kind maps to the right route, invalid era JSON skipped, index rebuilt on draft change.
   - `draft-persistence.ts` (with `fake-indexeddb`): save debounce; restore when the sha matches; no
     auto-apply when the sha differs (download offered instead); cleared on commit, discard and
     sign-out; other uid isolated; storage throwing → app still loads.
2. **Store tests**: Zustand draft store (load, reload, edit, commit success, commit 409 keeps the draft),
   theme store (persistence, storage throwing → still applies, ported from `theme_prefs_test.dart`),
   media session (ported from `media_session_test.dart`).
3. **Component tests (RTL + MSW)**: every dialog and form field: EventYearField display auto-suggest
   (all four branches + stops after a hand edit), AnniversaryField (off → null, bad day → 0),
   CitationField emits, YearRangeField BCE signs, HexColorField validation, EventSheet create/edit/
   standalone restrictions/hero preservation, DeleteEventDialog listing + type-to-confirm,
   MediaReplaceDialog (port `media_replace_dialog_test.dart`: warnings, download, upload error),
   NarrationPanel (fake player seam, as in Flutter), Events screen filters (port
   `events_screen_test.dart`), Publish gating matrix (dirty × valid × busy × dryRunOk × sha match).
   **One regression test for each of B1–B8.**
4. **Accessibility**: `vitest-axe` on every page shell and dialog; keyboard-only flows for the tree
   reorder and the dialogs.
5. **E2E smoke (Playwright)** against `next build` output with the Worker mocked by MSW and auth faked via
   a test-only provider: sign in → edit a person → stage → publish review diff → commit → dry run →
   publish unlocks; deep link `/eras/<slug>`; 375 px and 1280 px viewports.
6. **CI** — new `.github/workflows/admin-web.yml` (paths `apps/admin_web/**`, `content/**`,
   `packages/core_domain/**`): `npm ci` → lint → typecheck → vitest with coverage → **formatter corpus
   round-trip + validator parity vs `dart run tool/validate_content.dart --json`** → `next build`.
7. **Manual QA checklist** generated from §3: each row ticked against the Flutter app side by side on the
   same draft before cutover.

---

## 8. Phases

| Phase | Scope | Exit criteria |
| --- | --- | --- |
| **0** | Branch `feat/admin-nextjs` (done) · this plan | Plan approved |
| **1. Foundation** | Scaffold `apps/admin_web` (Next 15, TS strict, ESLint/Prettier, Vitest/RTL/MSW, Playwright), `tokens.css` + fonts, Firebase auth + guard, API client, shell + routing incl. `/eras/[slug]` rewrite, theme store, CI workflow | Sign in → empty shell on localhost against the real Worker; CI green |
| **2. Domain core (test-first)** | `json`/formatter, slugify, draft model + every mutation, references, media refs/manifest, narration, png/probe, validator + worker; `--json` flag on the Dart validator; parity harness | §7.1 green, corpus round-trip identical, validator parity green |
| **3. Screens at parity** | Overview, Content tree + period pane, Era editor (4 tabs), Events + EventSheet + delete, People, Media + replace dialog, Narration, Publish | Every §3 row implemented with its test; B1–B8 regression tests green |
| **4. Revamp pass** | Hallmark tokens and states, tray, validation panel, diff review, comboboxes, CodeMirror, ⌘K jump-to + `?id=` deep links, IndexedDB draft restore, responsive 320–1440, Hallmark slop test + pre-emit critique | Slop test passes; axe clean; screenshots at 375/768/1280 in light and dark |
| **5. Verification** | Coverage gates, e2e smoke, manual QA checklist vs Flutter, a real low-risk edit committed through the new CMS on a scratch commit (then reverted) | All green; checklist complete |
| **6. Cutover** | `firebase.json` → `apps/admin_web/out`, deploy to `long-ky-admin`; keep `apps/admin` + its last `build/web` for one-command rollback | Live and used for one real content edit |
| **7. Cleanup** *(approved 2026-12-02, runs only after Phase 6 is live)* | Delete `apps/admin`, drop it from the root `pubspec.yaml` workspace, update docs/EXECUTION.md references | Separate PR |

---

## 9. Decisions (settled 2026-12-02)

1. **Validator/formatter strategy:** TS twin + CI parity gate against the Dart tools (§2.5).
2. **Extras beyond parity:** all included: tray, validation panel, diff review, sheet editor, comboboxes,
   **⌘K jump-to** and **IndexedDB draft restore** (§5 items 8–9).
3. **Default accent:** brand gold.
4. **Cleanup:** deleting the Flutter `apps/admin` is approved, as a separate PR after the Next.js admin is live
   (Phase 7).

## 10. Risks

| Risk | Mitigation |
| --- | --- |
| TS validator drifts from Dart | CI parity harness on the corpus + mutation fixtures; Dart CI stays the final gate on `main` anyway |
| Formatter byte drift → noisy diffs | Corpus round-trip test; the publish diff view would show it immediately |
| ~2–3 MB `GET /content` parse + validation jank | Parse once; validate in a Web Worker; memoise per revision |
| Static export + dynamic era routes | `/eras/**` rewrite + `usePathname`, with an e2e deep-link test |
| Popup sign-in blocked by the browser | Same as today; error text shown; `signInWithRedirect` fallback behind a button |
| Object-URL leaks for replaced media | Revoke on replace and on sign-out; covered by a store test |

## 11. Progress and what's left (2026-12-02)

**Done (uncommitted on `feat/admin-nextjs`):** Phases 1–4, plus local verification.
- `apps/admin_web`: 376 tests across 32 files, ~98 % line coverage (thresholds enforced on `src/lib/**`), lint +
  typecheck clean, static export builds. `npm run parity`: 32/32 cases agree with the Dart validator.
- `services/cms_api`: roles + admin management, 54 tests.
- `.github/workflows/admin-web.yml`: web (lint, typecheck, coverage, build), Dart parity, Worker tests.
- Verified in the browser through demo mode (`npm run demo` → http://localhost:3101: the real UI on the
  repo's content with a fake Worker and sign-in; `next build` refuses to build with it on): sign-in, every
  screen, edit → stage → diff → commit → dry run → publish unlock, draft restore after reload, light /
  dark, 375 px with no horizontal scroll.

**Before cutover (only the owner can do these):**
1. Firebase console → Authentication → Sign-in method → enable **Email/Password**.
2. `cd services/cms_api && npx wrangler kv namespace create ADMINS`, then put the printed id into
   `wrangler.toml` (replacing `REPLACE_WITH_ADMINS_KV_ID`).
3. Firebase console → Project settings → Service accounts → generate a key, then
   `npx wrangler secret put FIREBASE_SA_KEY` (paste the whole JSON). Delete the downloaded file afterwards.
4. `npm run deploy` in `services/cms_api` (the var is now `SUPERADMIN_EMAILS`; the old `ALLOWED_EMAILS` still works).

**Cutover (Phase 6):** `cd apps/admin_web && npm run deploy` (builds, deploys to hosting target
`long-ky-admin`). Rollback: `cd apps/admin && flutter build web && firebase deploy --only hosting:long-ky-admin`.

**Cleanup (Phase 7, approved):** after the new admin has been used live — delete `apps/admin`, remove it
from the root `pubspec.yaml` workspace and from `.claude/launch.json`, update EXECUTION.md references.
