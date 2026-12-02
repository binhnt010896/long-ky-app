/**
 * Talks to services/cms_api (the Cloudflare Worker). The CMS never holds a
 * GitHub token or R2 keys. [idToken] is called fresh per request because
 * Firebase ID tokens expire hourly.
 */

/** `POST /commit` 409: `main` moved since the draft's baseSha. Reload; no merge. */
export class CommitConflictError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'CommitConflictError';
  }
}

export class CmsApiError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message);
    this.name = 'CmsApiError';
  }
}

export interface ContentAtHead {
  sha: string;
  files: Record<string, string>;
}

export interface PublishRunStatus {
  status: string;
  conclusion: string | null;
  htmlUrl: string;
  createdAt: string;
  headSha?: string | null;
  title?: string | null;
}

export const isRunning = (r: PublishRunStatus) => r.status !== 'completed';
export const succeeded = (r: PublishRunStatus) => r.status === 'completed' && r.conclusion === 'success';

export type Role = 'superadmin' | 'admin';

export interface Me {
  email: string;
  role: Role;
}

export interface AdminAccount {
  email: string;
  uid: string;
  createdAt: string;
  createdBy: string;
}

export interface CmsApiClientOptions {
  baseUrl: string;
  idToken: () => Promise<string>;
  fetch?: typeof fetch;
}

export class CmsApiClient {
  private readonly fetchFn: typeof fetch;

  constructor(private readonly opts: CmsApiClientOptions) {
    this.fetchFn = opts.fetch ?? ((...a) => fetch(...a));
  }

  private url(path: string, query?: Record<string, string>): string {
    const u = new URL(this.opts.baseUrl.replace(/\/$/, '') + path);
    for (const [k, v] of Object.entries(query ?? {})) u.searchParams.set(k, v);
    return u.toString();
  }

  private async request(
    method: string,
    path: string,
    init: { query?: Record<string, string>; json?: unknown; body?: BodyInit; contentType?: string } = {},
  ): Promise<Response> {
    const headers: Record<string, string> = { Authorization: `Bearer ${await this.opts.idToken()}` };
    let body = init.body;
    if (init.json !== undefined) {
      headers['Content-Type'] = 'application/json';
      body = JSON.stringify(init.json);
    } else if (init.contentType) {
      headers['Content-Type'] = init.contentType;
    }
    return this.fetchFn(this.url(path, init.query), { method, headers, body });
  }

  /** Always UTF-8 (Vietnamese), whatever the response's charset. */
  private static async text(res: Response): Promise<string> {
    return new TextDecoder('utf-8').decode(await res.arrayBuffer());
  }

  private static async check(res: Response): Promise<Response> {
    if (res.ok) return res;
    const raw = await CmsApiClient.text(res);
    let message = raw || res.statusText || `HTTP ${res.status}`;
    try {
      const body = JSON.parse(raw) as unknown;
      if (body && typeof body === 'object' && typeof (body as { error?: unknown }).error === 'string') {
        message = (body as { error: string }).error;
      }
    } catch {
      // not JSON — keep the raw text
    }
    throw new CmsApiError(res.status, message);
  }

  private static async json<T>(res: Response): Promise<T> {
    return JSON.parse(await CmsApiClient.text(await CmsApiClient.check(res))) as T;
  }

  async getContent(): Promise<ContentAtHead> {
    return CmsApiClient.json(await this.request('GET', '/content'));
  }

  /** [files]: path → new text, or null to delete. Returns the new head sha. */
  async commit(args: { baseSha: string; files: Record<string, string | null>; message: string }): Promise<string> {
    const res = await this.request('POST', '/commit', { json: args });
    if (res.status === 409) {
      let message = 'main moved';
      try {
        message = (JSON.parse(await CmsApiClient.text(res)) as { error?: string }).error ?? message;
      } catch {
        // keep default
      }
      throw new CommitConflictError(message);
    }
    return (await CmsApiClient.json<{ sha: string }>(res)).sha;
  }

  async putMedia(path: string, bytes: Uint8Array, contentType: string): Promise<void> {
    await CmsApiClient.check(await this.request('PUT', '/media', { query: { path }, body: bytes as BodyInit, contentType }));
  }

  async getMedia(path: string): Promise<Uint8Array> {
    const res = await CmsApiClient.check(await this.request('GET', '/media', { query: { path } }));
    return new Uint8Array(await res.arrayBuffer());
  }

  async publish(args: { dryRun: boolean; mode?: 'incremental' | 'full'; expectedSha?: string | null }): Promise<void> {
    await CmsApiClient.check(
      await this.request('POST', '/publish', {
        json: {
          dryRun: args.dryRun,
          mode: args.mode ?? 'incremental',
          ...(args.expectedSha ? { expectedSha: args.expectedSha } : {}),
        },
      }),
    );
  }

  async publishStatus(): Promise<PublishRunStatus | null> {
    return CmsApiClient.json<PublishRunStatus | null>(await this.request('GET', '/publish/status'));
  }

  /** K3 gate: true only when [sha] has a successful dry run behind it. */
  async dryRunOk(sha: string): Promise<boolean> {
    return (await CmsApiClient.json<{ ok: boolean }>(await this.request('GET', '/publish/dry-run-ok', { query: { sha } }))).ok;
  }

  // --- accounts ----------------------------------------------------------

  async me(): Promise<Me> {
    return CmsApiClient.json(await this.request('GET', '/me'));
  }

  async listAdmins(): Promise<AdminAccount[]> {
    return (await CmsApiClient.json<{ admins: AdminAccount[] }>(await this.request('GET', '/admins'))).admins;
  }

  async addAdmin(email: string, password: string): Promise<AdminAccount> {
    return CmsApiClient.json(await this.request('POST', '/admins', { json: { email, password } }));
  }

  async setAdminPassword(email: string, password: string): Promise<void> {
    await CmsApiClient.check(await this.request('POST', '/admins/password', { json: { email, password } }));
  }

  async removeAdmin(email: string): Promise<void> {
    await CmsApiClient.check(await this.request('DELETE', '/admins', { query: { email } }));
  }
}
