import { SignJWT, importPKCS8 } from 'jose';

import type { Env } from './types';

/**
 * Password admins: created, re-passworded and removed by the superadmin.
 * The account itself lives in Firebase Auth (so the CMS signs in with the
 * normal Firebase email/password flow); *authorization* lives here in KV,
 * bound to the Firebase uid this Worker created — an account someone else
 * registered for the same email never matches.
 */

export interface AdminRecord {
  email: string;
  uid: string;
  createdAt: string;
  createdBy: string;
  /** Sign-ins before this (seconds) are refused — bumped on every password reset. */
  boundAt: number;
}

export class AdminError extends Error {
  constructor(
    message: string,
    readonly status: 400 | 403 | 404 | 409 | 500 | 501 | 502,
  ) {
    super(message);
  }
}

export type FetchFn = typeof fetch;

const key = (email: string) => `admin:${email.toLowerCase()}`;
const nowSeconds = () => Math.floor(Date.now() / 1000);

export const MIN_PASSWORD_LENGTH = 8;

/** Google accounts with full rights (SUPERADMIN_EMAILS, or the older ALLOWED_EMAILS). */
export function superadminEmails(env: Env): string[] {
  return (env.SUPERADMIN_EMAILS || env.ALLOWED_EMAILS || '')
    .split(',')
    .map((e) => e.trim().toLowerCase())
    .filter(Boolean);
}
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export function normaliseEmail(raw: unknown): string {
  const email = typeof raw === 'string' ? raw.trim().toLowerCase() : '';
  if (!EMAIL_RE.test(email)) throw new AdminError('Enter a valid email address', 400);
  return email;
}

export function checkPassword(raw: unknown): string {
  if (typeof raw !== 'string' || raw.length < MIN_PASSWORD_LENGTH) {
    throw new AdminError(`Password must be at least ${MIN_PASSWORD_LENGTH} characters`, 400);
  }
  return raw;
}

export async function getAdminRecord(env: Env, email: string): Promise<AdminRecord | null> {
  return (await env.ADMINS.get<AdminRecord>(key(email), 'json')) ?? null;
}

export async function listAdmins(env: Env): Promise<Omit<AdminRecord, 'boundAt'>[]> {
  const out: AdminRecord[] = [];
  let cursor: string | undefined;
  do {
    const page = await env.ADMINS.list({ prefix: 'admin:', cursor });
    for (const k of page.keys) {
      const r = await env.ADMINS.get<AdminRecord>(k.name, 'json');
      if (r) out.push(r);
    }
    cursor = page.list_complete ? undefined : page.cursor;
  } while (cursor);
  return out
    .sort((a, b) => a.email.localeCompare(b.email))
    .map(({ email, uid, createdAt, createdBy }) => ({ email, uid, createdAt, createdBy }));
}

// --- Identity Toolkit admin API (service account) -------------------------

interface ServiceAccount {
  client_email: string;
  private_key: string;
}

let cachedToken: { token: string; exp: number; for: string } | null = null;

/** Exchanges the service account for a short-lived Google access token. */
export async function googleAccessToken(env: Env, fetchFn: FetchFn = fetch): Promise<string> {
  if (!env.FIREBASE_SA_KEY) {
    throw new AdminError('Managing admins needs the FIREBASE_SA_KEY secret on the Worker (see services/cms_api/README.md)', 501);
  }
  let sa: ServiceAccount;
  try {
    sa = JSON.parse(env.FIREBASE_SA_KEY) as ServiceAccount;
  } catch {
    throw new AdminError('FIREBASE_SA_KEY is not valid JSON', 500);
  }
  if (cachedToken && cachedToken.for === sa.client_email && cachedToken.exp - 60 > nowSeconds()) {
    return cachedToken.token;
  }
  const iat = nowSeconds();
  const assertion = await new SignJWT({
    scope: 'https://www.googleapis.com/auth/identitytoolkit https://www.googleapis.com/auth/cloud-platform',
  })
    .setProtectedHeader({ alg: 'RS256', typ: 'JWT' })
    .setIssuer(sa.client_email)
    .setAudience('https://oauth2.googleapis.com/token')
    .setIssuedAt(iat)
    .setExpirationTime(iat + 3600)
    .sign(await importPKCS8(sa.private_key, 'RS256'));
  const res = await fetchFn('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion }),
  });
  if (!res.ok) throw new AdminError(`Google token exchange failed (${res.status})`, 502);
  const body = (await res.json()) as { access_token: string; expires_in: number };
  cachedToken = { token: body.access_token, exp: iat + body.expires_in, for: sa.client_email };
  return body.access_token;
}

export function resetTokenCache() {
  cachedToken = null;
}

const IDT = 'https://identitytoolkit.googleapis.com/v1/projects';

async function identityToolkit(
  env: Env,
  path: string,
  body: unknown,
  fetchFn: FetchFn,
): Promise<Record<string, unknown>> {
  const token = await googleAccessToken(env, fetchFn);
  const res = await fetchFn(`${IDT}/${env.FIREBASE_PROJECT_ID}/${path}`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  const json = (await res.json().catch(() => ({}))) as Record<string, unknown> & { error?: { message?: string } };
  if (!res.ok) {
    const code = json.error?.message ?? `HTTP ${res.status}`;
    if (code.startsWith('EMAIL_EXISTS')) {
      throw new AdminError(
        'A Firebase account already uses this email (for example from the mobile app), so the CMS can’t create one. Use a different email.',
        409,
      );
    }
    if (code.startsWith('WEAK_PASSWORD')) throw new AdminError('Firebase rejected that password as too weak', 400);
    if (code.startsWith('INVALID_EMAIL')) throw new AdminError('Enter a valid email address', 400);
    if (code.startsWith('USER_NOT_FOUND')) throw new AdminError('That Firebase account no longer exists', 404);
    throw new AdminError(`Firebase Auth error: ${code}`, 502);
  }
  return json;
}

// --- operations -----------------------------------------------------------

export async function createAdmin(
  env: Env,
  by: string,
  emailRaw: unknown,
  passwordRaw: unknown,
  fetchFn: FetchFn = fetch,
): Promise<Omit<AdminRecord, 'boundAt'>> {
  const email = normaliseEmail(emailRaw);
  const password = checkPassword(passwordRaw);
  if (superadminEmails(env).includes(email)) throw new AdminError('That email is already the superadmin', 409);
  if (await getAdminRecord(env, email)) throw new AdminError('That email is already an admin', 409);

  const created = await identityToolkit(env, 'accounts', { email, password, emailVerified: false, disabled: false }, fetchFn);
  const uid = created.localId;
  if (typeof uid !== 'string') throw new AdminError('Firebase did not return an account id', 502);
  const record: AdminRecord = { email, uid, createdAt: new Date().toISOString(), createdBy: by, boundAt: nowSeconds() };
  await env.ADMINS.put(key(email), JSON.stringify(record));
  const { boundAt: _b, ...pub } = record;
  return pub;
}

/** Sets a new password and ends every session that started before it. */
export async function setAdminPassword(env: Env, emailRaw: unknown, passwordRaw: unknown, fetchFn: FetchFn = fetch) {
  const email = normaliseEmail(emailRaw);
  const password = checkPassword(passwordRaw);
  const record = await getAdminRecord(env, email);
  if (!record) throw new AdminError('That email is not an admin', 404);
  await identityToolkit(env, 'accounts:update', { localId: record.uid, password }, fetchFn);
  await env.ADMINS.put(key(email), JSON.stringify({ ...record, boundAt: nowSeconds() }));
}

/** Revokes access immediately (KV first), then deletes the Firebase account
 * so the email can be added again later. */
export async function removeAdmin(env: Env, emailRaw: unknown, fetchFn: FetchFn = fetch) {
  const email = normaliseEmail(emailRaw);
  const record = await getAdminRecord(env, email);
  if (!record) throw new AdminError('That email is not an admin', 404);
  await env.ADMINS.delete(key(email));
  try {
    await identityToolkit(env, 'accounts:delete', { localId: record.uid }, fetchFn);
  } catch (e) {
    // Access is already gone; a leftover Firebase account only blocks
    // re-adding the same email. Don't fail the removal over it.
    if (!(e instanceof AdminError && e.status === 404)) console.warn('admin account delete failed', e);
  }
}
