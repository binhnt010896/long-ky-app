# cms_api

The backend for the Long Ký admin CMS (`apps/admin_web`, the Next.js app that
replaces the Flutter `apps/admin`). A small Cloudflare Worker, because the CMS
itself is a static web app and can never safely hold a GitHub token or R2
keys — anything shipped to a browser is readable.

It holds exactly two things the CMS can't:

- **R2 access** to the private `long-ky-sources` bucket, via a bucket
  **binding** (`SOURCES_BUCKET`) — no R2 access keys exist anywhere in this
  service's code or config.
- **A GitHub token**, scoped to `long-ky-app` only (contents + actions:
  write), stored as a Worker **secret** — never in a file, never in
  `wrangler.toml`.

## Auth

Every request needs `Authorization: Bearer <Firebase ID token>`. The Worker
verifies the token's signature against Google's own published JWKS and checks
it's for the `long-ky-app` Firebase project, then decides the role:

- **superadmin** — signed in with Google, verified email listed in
  `SUPERADMIN_EMAILS` (`wrangler.toml`; the older name `ALLOWED_EMAILS` still
  works). Everything, including managing admins.
- **admin** — signed in with email + password, *and* the `ADMINS` KV namespace
  has a record for that email naming this exact Firebase uid (the account this
  Worker created), *and* the sign-in happened after the record's `boundAt`
  (bumped on every password reset, which signs the admin out everywhere).
  Everything except managing admins.

Anyone else gets 403. The CMS's own URL is otherwise public — this check is
what actually gates access.

Creating, re-passwording and deleting admin accounts calls the Identity
Toolkit admin API with a service account (`FIREBASE_SA_KEY` secret). Without
it, the `/admins` write routes answer 501 and everything else still works.

## Endpoints

| Method & path | Does |
|---|---|
| `GET /content` | Every `content/**/*.json` file at `main`'s head, plus the head commit's sha (the caller's `baseSha` for a later commit). |
| `POST /commit` | One atomic multi-file commit (`{baseSha, files, message}`) via the Git Data API. `files` maps path → new text, or `null` to delete. **409** if `main` has moved since `baseSha` at all (a simple, safe-by-construction policy — reload and retry). |
| `PUT /media?path=` | Streams an original into `long-ky-sources` at `path`. 415/413 for a disallowed type or a file over 100 MB. |
| `GET /media?path=` | Streams an original back — used for previewing art that hasn't been published (so isn't on the public `long-ky-content` CDN) yet. |
| `POST /publish {dryRun}` | Triggers `.github/workflows/publish-content.yml` on `main`. |
| `GET /publish/status` | The most recent publish run's status/conclusion/URL. |
| `GET /publish/dry-run-ok?sha=` | Whether that exact commit has a successful dry run (the CMS's Publish gate). |
| `GET /me` | `{email, role}` for the caller. |
| `GET /admins` | Superadmin only: the password admins. |
| `POST /admins {email, password}` | Superadmin only: creates the Firebase account (password ≥ 8) and authorises it. 409 if the email already has a Firebase account. |
| `POST /admins/password {email, password}` | Superadmin only: sets a new password and ends that admin's sessions. |
| `DELETE /admins?email=` | Superadmin only: revokes access at once, then deletes the Firebase account. |

## Local dev

```bash
npm install
npm run typecheck
npm test
```

`npm test` runs against a real (in-memory) R2 simulator for `SOURCES_BUCKET`
and a fake `fetch` for the GitHub API calls — no live network, no real
secrets needed to run the suite.

To actually run the Worker locally (`npm run dev`), create `.dev.vars`
(gitignored) with a real `GITHUB_TOKEN=…` line — `wrangler dev` picks it up
automatically. Don't put it in `wrangler.toml`.

## Deploying

```bash
npx wrangler login                        # once
npx wrangler kv namespace create ADMINS   # once — put the printed id in wrangler.toml
npx wrangler secret put GITHUB_TOKEN      # once, or whenever the token rotates
npx wrangler secret put FIREBASE_SA_KEY   # once — the Firebase service-account JSON
npm run deploy
```

Also enable **Email/Password** under Firebase Authentication → Sign-in method,
or admins can't sign in.
