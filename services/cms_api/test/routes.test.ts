import { env } from 'cloudflare:test';
import { afterEach, describe, expect, it } from 'vitest';

import app, { allowedOrigin, appDeps } from '../src/index';
import { verifyFirebaseIdToken } from '../src/auth';
import type { Env } from '../src/types';

const testEnv = env as unknown as Env;
const superadmin = async () => ({ email: 'binhnt.010896@gmail.com', email_verified: true, sub: 's', firebase: { sign_in_provider: 'google.com' } });

afterEach(() => {
  appDeps.verify = verifyFirebaseIdToken;
});

const get = async (path: string, init: RequestInit = {}): Promise<Response> =>
  app.request(path, { ...init, headers: { Authorization: 'Bearer t', ...(init.headers ?? {}) } }, testEnv);

describe('routes', () => {
  it('/me reports the role', async () => {
    appDeps.verify = superadmin;
    const res = await get('/me');
    expect(await res.json()).toEqual({ email: 'binhnt.010896@gmail.com', role: 'superadmin' });
  });

  it('/admins is superadmin-only', async () => {
    await testEnv.ADMINS.put('admin:ed@x.com', JSON.stringify({ email: 'ed@x.com', uid: 'u', createdAt: 't', createdBy: 'b', boundAt: 0 }));
    appDeps.verify = async () => ({ email: 'ed@x.com', sub: 'u', auth_time: 10, firebase: { sign_in_provider: 'password' } });
    expect((await get('/me').then((r) => r.json())) as object).toEqual({ email: 'ed@x.com', role: 'admin' });
    expect((await get('/admins')).status).toBe(403);
    expect((await get('/admins/password', { method: 'POST', body: '{}' })).status).toBe(403);
    expect((await get('/admins?email=ed@x.com', { method: 'DELETE' })).status).toBe(403);

    appDeps.verify = superadmin;
    const list = await get('/admins');
    expect(list.status).toBe(200);
    expect(await list.json()).toEqual({ admins: [{ email: 'ed@x.com', uid: 'u', createdAt: 't', createdBy: 'b' }] });
  });

  it('admin errors come back as JSON with their status', async () => {
    appDeps.verify = superadmin;
    const res = await get('/admins', { method: 'POST', body: JSON.stringify({ email: 'bad', password: 'x' }), headers: { 'Content-Type': 'application/json' } });
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: 'Enter a valid email address' });
    const res2 = await get('/admins', { method: 'POST', body: JSON.stringify({ email: 'new@x.com', password: 'longenough' }), headers: { 'Content-Type': 'application/json' } });
    expect(res2.status).toBe(501); // no FIREBASE_SA_KEY in the test env
  });

  it('refuses unauthenticated calls', async () => {
    const res = await app.request('/me', {}, testEnv);
    expect(res.status).toBe(401);
  });

  it('allows CORS only from the listed admins and localhost', async () => {
    const listed = 'https://long-ky-admin.web.app, https://long-chien-admin.web.app';
    expect(allowedOrigin('https://long-ky-admin.web.app', listed)).toBe(true);
    expect(allowedOrigin('https://long-chien-admin.web.app', listed)).toBe(true);
    expect(allowedOrigin('http://localhost:3050', listed)).toBe(true);
    expect(allowedOrigin('https://evil.web.app', listed)).toBe(false);
    expect(allowedOrigin('https://long-chien-admin.web.app.evil.com', listed)).toBe(false);

    const preflight = await app.request(
      '/content',
      { method: 'OPTIONS', headers: { Origin: 'https://long-chien-admin.web.app', 'Access-Control-Request-Method': 'GET' } },
      testEnv,
    );
    expect(preflight.headers.get('Access-Control-Allow-Origin')).toBe('https://long-chien-admin.web.app');
  });
});
