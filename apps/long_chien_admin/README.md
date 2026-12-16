# Long Chiến admin

Edits the game's content in `content/long_chien/*.json`: heroes (with tier and
starter flag), enemies, gear, stages (with boss drops) and the starter set.
Separate from the Long Ky CMS (`apps/admin`, `apps/admin_web`).

Next.js 15 (App Router). The pages are client components; the API routes run
on the local Next.js server.

```bash
cd apps/long_chien_admin
npm install
npm run dev        # http://localhost:3050
```

## How it works

The content rules and the battle simulator live in Dart, in
`packages/battle_engine`. This app does not copy them. Each API route runs the
engine's content CLI (`packages/battle_engine/bin/content_cli.dart`), which
reads and writes the content files:

| Route | CLI command | What it does |
|---|---|---|
| `GET /api/content` | `load` | Every file, its issues, and the option lists (tiers, classes, binh chủng…) taken from the engine's enums |
| `POST /api/check` | `check` | Issues if the posted unsaved files replaced the saved ones (the editor calls it 450 ms after each edit) |
| `PUT /api/content/<name>` | `save` | Replaces one file. Refused (422) if the result has errors, for example deleting an enemy a stage still uses. Otherwise it is written in the canonical layout. |
| `POST /api/simulate` | `simulate` | Runs 300 auto battles of the starters against a stage, including unsaved edits |

`npm run dev` and `npm run build` first compile the CLI to `.bin/content-cli`,
so each call takes about 20 ms. The compile is skipped when the executable is
newer than the engine sources. If the executable is missing, the routes fall
back to `dart run`, which is much slower.

## Notes

- It listens on 127.0.0.1 only and has no sign-in. Saved files are ordinary
  repo files: review and commit them like code.
- Restart the game prototype (`apps/battle_proto`) to pick up content changes.
- Engine messages (issue texts) are in English; the UI is Vietnamese.

```bash
npm run typecheck && npm run lint && npm test
```
