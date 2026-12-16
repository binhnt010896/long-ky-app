# Long Ký CMS (`apps/admin_web`)

The admin site for editing `content/` (periods, eras, events, people, media) and
publishing it — a static Next.js app that talks only to the Cloudflare Worker in
`services/cms_api`. It replaces the Flutter `apps/admin`; the migration plan,
bug list and progress live in `docs/admin-nextjs-migration-plan.md`.

## Run

```bash
npm install
npm run dev        # http://localhost:3100 against the real Worker (sign in for real)
npm run demo       # http://localhost:3101 — repo content + a fake Worker + fake sign-in
```

## Check

```bash
npm run lint && npm run typecheck
npm test           # unit + component tests
npm run coverage   # with thresholds
npm run parity     # TS validator vs tool/validate_content.dart (needs the Dart SDK)
npm run build      # static export to out/
```

## Deploy

```bash
npm run deploy           # Firebase Hosting target long-ky-admin (same origin as before)
npm run deploy:preview   # a preview channel
```

## How it fits together

- **Draft**: one `GET /content` load; every edit is a pure function in
  `src/lib/content/draft.ts` over an in-memory copy, written in the canonical
  layout (`json.ts` keeps Dart's `0.0` doubles, so untouched lines never diff).
  `POST /commit` sends exactly the changed files.
- **Validation**: `src/lib/validation/validator.ts` is the TypeScript twin of
  `packages/core_domain`'s `ContentValidator`, run in a Web Worker; CI's parity
  job keeps them in step.
- **Forms write only what changed**: `src/lib/content/forms.ts` and
  `eventFieldsFromForm` — proven over the whole corpus by tests.
- **Roles**: the superadmin signs in with Google; admins with the email and
  password the superadmin sets on the Admins screen. The Worker decides access.
