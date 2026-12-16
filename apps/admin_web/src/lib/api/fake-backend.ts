/**
 * An in-memory stand-in for services/cms_api, speaking the same HTTP API as a
 * `fetch` function — so tests and the local demo exercise the real
 * CmsApiClient. Never used against real data.
 */
import type { AdminAccount, PublishRunStatus, Role } from './cms-api-client';

export interface FakeBackendOptions {
  files: Record<string, string>;
  sha?: string;
  role?: Role;
  email?: string;
  /** Milliseconds a publish run stays "in_progress". */
  runMs?: number;
  /** Media originals already in R2. */
  media?: Record<string, Uint8Array>;
}

export class FakeBackend {
  files: Record<string, string>;
  sha: string;
  role: Role;
  email: string;
  media: Record<string, Uint8Array>;
  runs: Array<PublishRunStatus & { dryRun: boolean; startedAt: number }> = [];
  admins: AdminAccount[] = [];
  commits: Array<{ baseSha: string; files: Record<string, string | null>; message: string }> = [];
  publishes: Array<Record<string, unknown>> = [];
  /** Force the next response for a path to an HTTP error. */
  failNext: Record<string, { status: number; error: string }> = {};
  private n = 0;
  private runMs: number;

  constructor(opts: FakeBackendOptions) {
    this.files = { ...opts.files };
    this.sha = opts.sha ?? 'sha-0';
    this.role = opts.role ?? 'superadmin';
    this.email = opts.email ?? 'binhnt.010896@gmail.com';
    this.media = { ...(opts.media ?? {}) };
    this.runMs = opts.runMs ?? 0;
  }

  /** Someone else commits to main (for 409 tests). */
  moveMain() {
    this.sha = `sha-ext-${++this.n}`;
  }

  fetch: typeof fetch = async (input, init) => {
    const url = new URL(typeof input === 'string' ? input : input instanceof URL ? input.href : input.url);
    const method = (init?.method ?? 'GET').toUpperCase();
    const route = `${method} ${url.pathname}`;
    const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });
    const forced = this.failNext[route];
    if (forced) {
      delete this.failNext[route];
      return json({ error: forced.error }, forced.status);
    }
    const body = async () => JSON.parse(String(init?.body ?? '{}')) as Record<string, unknown>;

    switch (route) {
      case 'GET /me':
        return json({ email: this.email, role: this.role });
      case 'GET /content':
        return json({ sha: this.sha, files: this.files });
      case 'POST /commit': {
        const b = (await body()) as { baseSha: string; files: Record<string, string | null>; message: string };
        if (b.baseSha !== this.sha) return json({ error: 'main moved since this draft was loaded — reload and retry' }, 409);
        for (const [p, t] of Object.entries(b.files)) {
          if (t === null) delete this.files[p];
          else this.files[p] = t;
        }
        this.commits.push(b);
        this.sha = `sha-${++this.n}`;
        return json({ sha: this.sha });
      }
      case 'PUT /media': {
        const path = url.searchParams.get('path')!;
        const raw = init?.body;
        this.media[path] = raw instanceof Uint8Array ? raw : new Uint8Array(await new Response(raw as BodyInit).arrayBuffer());
        return json({ ok: true });
      }
      case 'GET /media': {
        const m = this.media[url.searchParams.get('path')!];
        return m ? new Response(m as BodyInit) : json({ error: 'not found' }, 404);
      }
      case 'POST /publish': {
        const b = (await body()) as { dryRun: boolean; expectedSha?: string };
        this.publishes.push(b);
        if (!b.dryRun && b.expectedSha && b.expectedSha !== this.sha) return json({ error: 'main moved past the dry-run commit' }, 409);
        this.runs.push({
          dryRun: b.dryRun,
          startedAt: Date.now(),
          status: 'in_progress',
          conclusion: null,
          htmlUrl: `https://github.com/example/actions/runs/${this.runs.length + 1}`,
          createdAt: new Date().toISOString(),
          headSha: this.sha,
          title: b.dryRun ? 'Publish content (dry run)' : 'Publish content',
        });
        return json({ ok: true });
      }
      case 'GET /publish/status': {
        const r = this.runs.at(-1);
        if (!r) return json(null);
        if (Date.now() - r.startedAt >= this.runMs) Object.assign(r, { status: 'completed', conclusion: 'success' });
        const { dryRun: _d, startedAt: _s, ...pub } = r;
        return json(pub);
      }
      case 'GET /publish/dry-run-ok': {
        const sha = url.searchParams.get('sha');
        const ok = this.runs.some((r) => r.dryRun && r.headSha === sha && Date.now() - r.startedAt >= this.runMs);
        return json({ ok });
      }
      case 'GET /admins':
        return this.role === 'superadmin' ? json({ admins: this.admins }) : json({ error: 'Only the superadmin can manage admins' }, 403);
      case 'POST /admins': {
        const b = (await body()) as { email: string; password: string };
        if (this.admins.some((a) => a.email === b.email)) return json({ error: 'That email is already an admin' }, 409);
        if (String(b.password).length < 8) return json({ error: 'Password must be at least 8 characters' }, 400);
        const a = { email: b.email, uid: `uid-${++this.n}`, createdAt: new Date().toISOString(), createdBy: this.email };
        this.admins.push(a);
        return json(a, 201);
      }
      case 'POST /admins/password': {
        const b = (await body()) as { email: string };
        return this.admins.some((a) => a.email === b.email) ? json({ ok: true }) : json({ error: 'That email is not an admin' }, 404);
      }
      case 'DELETE /admins': {
        const email = url.searchParams.get('email');
        const before = this.admins.length;
        this.admins = this.admins.filter((a) => a.email !== email);
        return before === this.admins.length ? json({ error: 'That email is not an admin' }, 404) : json({ ok: true });
      }
      default:
        return json({ error: `fake backend: no route ${route}` }, 404);
    }
  };
}
