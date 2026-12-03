import { env } from 'cloudflare:test';
import { beforeAll, beforeEach, describe, expect, it } from 'vitest';

import {
  AdminError,
  checkPassword,
  createAdmin,
  getAdminRecord,
  googleAccessToken,
  listAdmins,
  normaliseEmail,
  removeAdmin,
  resetTokenCache,
  setAdminPassword,
  type FetchFn,
} from '../src/admins';
import type { Env } from '../src/types';

let SA_KEY = '';

beforeAll(async () => {
  const pair = (await crypto.subtle.generateKey(
    { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
    true,
    ['sign', 'verify'],
  )) as CryptoKeyPair;
  const pkcs8 = new Uint8Array((await crypto.subtle.exportKey('pkcs8', pair.privateKey)) as ArrayBuffer);
  const b64 = btoa(String.fromCharCode(...pkcs8)).replace(/(.{64})/g, '$1\n');
  SA_KEY = JSON.stringify({ client_email: 'cms@long-ky-app.iam.gserviceaccount.com', private_key: `-----BEGIN PRIVATE KEY-----\n${b64}\n-----END PRIVATE KEY-----\n` });
});

const testEnv = () => ({ ...(env as unknown as Env), FIREBASE_SA_KEY: SA_KEY });

interface Call { url: string; body: unknown }

/** Fake Google: token endpoint + Identity Toolkit, recording calls. */
function fakeGoogle(overrides: Record<string, () => Response> = {}): { fetch: FetchFn; calls: Call[] } {
  const calls: Call[] = [];
  const fetchFn: FetchFn = async (input, init) => {
    const url = String(input);
    const body = init?.body instanceof URLSearchParams ? Object.fromEntries(init.body) : init?.body ? JSON.parse(String(init.body)) : null;
    calls.push({ url, body });
    for (const [frag, res] of Object.entries(overrides)) if (url.includes(frag)) return res();
    if (url === 'https://oauth2.googleapis.com/token') return Response.json({ access_token: 'g-token', expires_in: 3600 });
    if (url.endsWith('/accounts')) return Response.json({ localId: 'new-uid' });
    return Response.json({});
  };
  return { fetch: fetchFn, calls };
}

beforeEach(async () => {
  resetTokenCache();
  const e = env as unknown as Env;
  for (const k of (await e.ADMINS.list()).keys) await e.ADMINS.delete(k.name);
});

describe('validation', () => {
  it('normalises emails and rejects junk', () => {
    expect(normaliseEmail('  Ed@X.com ')).toBe('ed@x.com');
    expect(() => normaliseEmail('nope')).toThrow(AdminError);
    expect(() => normaliseEmail(5)).toThrow(/valid email/);
  });
  it('requires 8+ character passwords', () => {
    expect(checkPassword('12345678')).toBe('12345678');
    expect(() => checkPassword('short')).toThrow(/at least 8/);
    expect(() => checkPassword(undefined)).toThrow(AdminError);
  });
});

describe('googleAccessToken', () => {
  it('explains the missing secret with a 501', async () => {
    await expect(googleAccessToken({ ...testEnv(), FIREBASE_SA_KEY: undefined })).rejects.toMatchObject({ status: 501 });
    await expect(googleAccessToken({ ...testEnv(), FIREBASE_SA_KEY: '{' })).rejects.toMatchObject({ status: 500 });
  });

  it('signs a JWT assertion, exchanges it once, and caches the token', async () => {
    const g = fakeGoogle();
    expect(await googleAccessToken(testEnv(), g.fetch)).toBe('g-token');
    expect(await googleAccessToken(testEnv(), g.fetch)).toBe('g-token');
    expect(g.calls).toHaveLength(1);
    const body = g.calls[0]!.body as Record<string, string>;
    expect(body.grant_type).toBe('urn:ietf:params:oauth:grant-type:jwt-bearer');
    const claims = JSON.parse(atob(body.assertion!.split('.')[1]!.replace(/-/g, '+').replace(/_/g, '/')));
    expect(claims).toMatchObject({ iss: 'cms@long-ky-app.iam.gserviceaccount.com', aud: 'https://oauth2.googleapis.com/token' });
    expect(claims.scope).toContain('identitytoolkit');
  });

  it('surfaces a failed exchange as 502', async () => {
    const g = fakeGoogle({ 'oauth2.googleapis.com': () => new Response('no', { status: 400 }) });
    await expect(googleAccessToken(testEnv(), g.fetch)).rejects.toMatchObject({ status: 502 });
  });
});

describe('admin lifecycle', () => {
  it('create → list → re-password → remove', async () => {
    const e = testEnv();
    const g = fakeGoogle();
    const created = await createAdmin(e, 'binhnt.010896@gmail.com', 'Ed@X.com', 'secret-123', g.fetch);
    expect(created).toMatchObject({ email: 'ed@x.com', uid: 'new-uid', createdBy: 'binhnt.010896@gmail.com' });
    expect(created).not.toHaveProperty('boundAt');
    const signUp = g.calls.find((c) => c.url.endsWith('/projects/long-ky-app/accounts'))!;
    expect(signUp.body).toEqual({ email: 'ed@x.com', password: 'secret-123', emailVerified: false, disabled: false });

    expect(await listAdmins(e)).toEqual([created]);

    const before = (await getAdminRecord(e, 'ed@x.com'))!.boundAt;
    await new Promise((r) => setTimeout(r, 1100));
    await setAdminPassword(e, 'ed@x.com', 'another-456', g.fetch);
    const update = g.calls.find((c) => c.url.endsWith(':update'))!;
    expect(update.body).toEqual({ localId: 'new-uid', password: 'another-456' });
    expect((await getAdminRecord(e, 'ed@x.com'))!.boundAt).toBeGreaterThan(before);

    await removeAdmin(e, 'ed@x.com', g.fetch);
    expect(await getAdminRecord(e, 'ed@x.com')).toBeNull();
    expect(g.calls.find((c) => c.url.endsWith(':delete'))!.body).toEqual({ localId: 'new-uid' });
  });

  it('refuses the superadmin email, duplicates, and unknown admins', async () => {
    const e = testEnv();
    const g = fakeGoogle();
    await expect(createAdmin(e, 'b', 'BinhNT.010896@gmail.com', 'secret-123', g.fetch)).rejects.toMatchObject({ status: 409 });
    await createAdmin(e, 'b', 'a@x.com', 'secret-123', g.fetch);
    await expect(createAdmin(e, 'b', 'a@x.com', 'secret-123', g.fetch)).rejects.toThrow(/already an admin/);
    await expect(setAdminPassword(e, 'nobody@x.com', 'secret-123', g.fetch)).rejects.toMatchObject({ status: 404 });
    await expect(removeAdmin(e, 'nobody@x.com', g.fetch)).rejects.toMatchObject({ status: 404 });
  });

  it.each([
    ['EMAIL_EXISTS', 409, /already uses this email/],
    ['WEAK_PASSWORD : Password should be at least 6 characters', 400, /too weak/],
    ['INVALID_EMAIL', 400, /valid email/],
    ['SOMETHING_ELSE', 502, /SOMETHING_ELSE/],
  ])('maps Firebase %s', async (code, status, msg) => {
    const g = fakeGoogle({ '/accounts': () => Response.json({ error: { message: code } }, { status: 400 }) });
    const err = await createAdmin(testEnv(), 'b', 'z@x.com', 'secret-123', g.fetch).catch((x) => x);
    expect(err).toMatchObject({ status });
    expect(err.message).toMatch(msg);
    expect(await getAdminRecord(testEnv(), 'z@x.com')).toBeNull();
  });

  it('removal revokes access even if the Firebase delete fails', async () => {
    const e = testEnv();
    await createAdmin(e, 'b', 'r@x.com', 'secret-123', fakeGoogle().fetch);
    const failing = fakeGoogle({ ':delete': () => Response.json({ error: { message: 'USER_NOT_FOUND' } }, { status: 400 }) });
    await removeAdmin(e, 'r@x.com', failing.fetch);
    expect(await getAdminRecord(e, 'r@x.com')).toBeNull();
  });
});
