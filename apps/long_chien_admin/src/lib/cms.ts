'use client';

/** services/cms_api: reads content at main's head and commits changes. */
import { idToken } from './auth';
import { CMS_API_BASE_URL } from './config';

export class CmsError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message);
  }
}

async function request<T>(path: string, init: RequestInit = {}): Promise<T> {
  const res = await fetch(`${CMS_API_BASE_URL}${path}`, {
    ...init,
    headers: { Authorization: `Bearer ${await idToken()}`, 'Content-Type': 'application/json', ...init.headers },
  });
  const text = await res.text();
  let body: unknown = null;
  try {
    body = text ? JSON.parse(text) : null;
  } catch {
    // not JSON
  }
  if (!res.ok) {
    const msg = (body as { error?: string } | null)?.error ?? (text || res.statusText || `HTTP ${res.status}`);
    throw new CmsError(res.status, msg);
  }
  return body as T;
}

export const cms = {
  me: () => request<{ email: string; role: string }>('/me'),
  /** Every content/**.json file at main's head, and that head's sha. */
  content: () => request<{ sha: string; files: Record<string, string> }>('/content'),
  /** One commit on main. 409 if main moved since [baseSha]. */
  commit: (baseSha: string, files: Record<string, string | null>, message: string) =>
    request<{ sha: string }>('/commit', { method: 'POST', body: JSON.stringify({ baseSha, files, message }) }),
};
