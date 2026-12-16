# Long Chiến admin

Edits the game's content in `content/long_chien/*.json`: heroes (with tier and
starter flag), enemies, gear, stages (with boss drops) and the starter set.
Separate from the Long Ky CMS (`apps/admin_web`), but it shares that CMS's
sign-in and backend.

Live at **https://long-chien-admin.web.app** (Firebase Hosting site
`long-chien-admin`, project `long-ky-app`).

```bash
cd apps/long_chien_admin
npm install
npm run dev        # http://localhost:3050
npm run deploy     # build, then firebase deploy --only hosting:long-chien-admin
```

## How it works

A static Next.js 15 export. There is no server of its own.

- **Sign-in**: Firebase Auth, the same accounts as the Long Ký CMS: the
  superadmin with Google, and the password admins created on the CMS's Admins
  page. `services/cms_api` decides who may read and save.
- **Content**: loaded from `main` on GitHub through `cms_api` (`GET /content`,
  which returns every `content/**/*.json`).
- **Rules, canonical layout and simulation**: the Dart battle engine compiled
  to JavaScript (`packages/battle_engine/web/long_chien_engine.dart` →
  `public/engine/long-chien-engine.js`). `npm run dev` and `npm run build`
  compile it first; the compile is skipped when the file is newer than the
  engine sources. The admin never re-implements a rule.
- **Saving**: each save is checked by the engine, written in the canonical
  layout, and committed to `main` as one commit through `cms_api`
  (`POST /commit`), e.g. `content(long-chien): update Trần Hưng Đạo (heroes)`.
  A save with errors is refused (for example, deleting an enemy a stage still
  uses). If `main` moved since the page loaded, the save is refused too:
  reload and redo the change.

Local dev uses the same live Worker and commits to `main` too (`cms_api`
allows any localhost origin). Pull to get saved changes into your checkout.

`cms_api` must list this site's origin in `CMS_ORIGIN`
(`services/cms_api/wrangler.toml`), or the browser blocks its calls.

## Notes

- Engine messages (issue texts) are in English; the UI is Vietnamese.
- Restart the game prototype (`apps/battle_proto`) to pick up content changes.

```bash
npm run typecheck && npm run lint && npm test
```
