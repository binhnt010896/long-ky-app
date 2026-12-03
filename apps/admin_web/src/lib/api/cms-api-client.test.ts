// @vitest-environment node
import { http, HttpResponse } from 'msw';
import { setupServer } from 'msw/node';
import { afterAll, afterEach, beforeAll, describe, expect, it } from 'vitest';

import { CmsApiClient, CmsApiError, CommitConflictError, isRunning, succeeded } from './cms-api-client';

const BASE = 'https://api.test';
const server = setupServer();
beforeAll(() => server.listen({ onUnhandledRequest: 'error' }));
afterEach(() => server.resetHandlers());
afterAll(() => server.close());

let tokens = 0;
const client = new CmsApiClient({ baseUrl: `${BASE}/`, idToken: async () => `tok-${++tokens}` });

describe('CmsApiClient', () => {
  it('sends a fresh bearer token on every request and decodes UTF-8 without a charset', async () => {
    const seen: string[] = [];
    server.use(
      http.get(`${BASE}/content`, ({ request }) => {
        seen.push(request.headers.get('authorization')!);
        const bytes = new TextEncoder().encode(JSON.stringify({ sha: 's1', files: { 'a.json': 'Hồng Bàng' } }));
        return new HttpResponse(bytes, { headers: { 'content-type': 'application/json' } });
      }),
    );
    expect(await client.getContent()).toEqual({ sha: 's1', files: { 'a.json': 'Hồng Bàng' } });
    await client.getContent();
    expect(seen[0]).toMatch(/^Bearer tok-\d+$/);
    expect(seen[0]).not.toBe(seen[1]);
  });

  it('commit posts the diff and returns the new sha', async () => {
    let body: unknown;
    server.use(
      http.post(`${BASE}/commit`, async ({ request }) => {
        body = await request.json();
        expect(request.headers.get('content-type')).toBe('application/json');
        return HttpResponse.json({ sha: 'new' });
      }),
    );
    const sha = await client.commit({ baseSha: 'old', files: { 'a.json': 'x', 'b.json': null }, message: 'm' });
    expect(sha).toBe('new');
    expect(body).toEqual({ baseSha: 'old', files: { 'a.json': 'x', 'b.json': null }, message: 'm' });
  });

  it('commit maps 409 to CommitConflictError (with or without a JSON body)', async () => {
    server.use(http.post(`${BASE}/commit`, () => HttpResponse.json({ error: 'main moved since…' }, { status: 409 })));
    await expect(client.commit({ baseSha: 'a', files: {}, message: '' })).rejects.toEqual(new CommitConflictError('main moved since…'));
    server.use(http.post(`${BASE}/commit`, () => new HttpResponse('nope', { status: 409 })));
    await expect(client.commit({ baseSha: 'a', files: {}, message: '' })).rejects.toThrow('main moved');
  });

  it('extracts {error} from JSON errors and falls back to raw text / status text', async () => {
    server.use(http.get(`${BASE}/content`, () => HttpResponse.json({ error: 'not allowed' }, { status: 403 })));
    await expect(client.getContent()).rejects.toMatchObject({ status: 403, message: 'not allowed' });
    server.use(http.get(`${BASE}/content`, () => new HttpResponse('boom', { status: 500 })));
    await expect(client.getContent()).rejects.toMatchObject({ status: 500, message: 'boom' });
    server.use(http.get(`${BASE}/content`, () => new HttpResponse(null, { status: 502, statusText: 'Bad Gateway' })));
    await expect(client.getContent()).rejects.toBeInstanceOf(CmsApiError);
    server.use(http.get(`${BASE}/content`, () => HttpResponse.json({ other: 1 }, { status: 400 })));
    await expect(client.getContent()).rejects.toMatchObject({ message: '{"other":1}' });
  });

  it('putMedia / getMedia encode the path and carry bytes', async () => {
    server.use(
      http.put(`${BASE}/media`, async ({ request }) => {
        const url = new URL(request.url);
        expect(url.searchParams.get('path')).toBe('eras/a b/x&y.png');
        expect(request.headers.get('content-type')).toBe('image/png');
        expect(new Uint8Array(await request.arrayBuffer())).toEqual(new Uint8Array([1, 2, 3]));
        return HttpResponse.json({ ok: true });
      }),
      http.get(`${BASE}/media`, () => new HttpResponse(new Uint8Array([9, 8]))),
    );
    await client.putMedia('eras/a b/x&y.png', new Uint8Array([1, 2, 3]), 'image/png');
    expect(await client.getMedia('x.png')).toEqual(new Uint8Array([9, 8]));
  });

  it('publish sends mode + expectedSha only when given', async () => {
    const bodies: unknown[] = [];
    server.use(http.post(`${BASE}/publish`, async ({ request }) => (bodies.push(await request.json()), HttpResponse.json({ ok: true }))));
    await client.publish({ dryRun: true });
    await client.publish({ dryRun: false, expectedSha: 'abc' });
    expect(bodies).toEqual([{ dryRun: true, mode: 'incremental' }, { dryRun: false, mode: 'incremental', expectedSha: 'abc' }]);
  });

  it('publishStatus handles null and a run; dryRunOk passes the sha', async () => {
    server.use(http.get(`${BASE}/publish/status`, () => HttpResponse.json(null)));
    expect(await client.publishStatus()).toBeNull();
    const run = { status: 'completed', conclusion: 'success', htmlUrl: 'u', createdAt: 't' };
    server.use(
      http.get(`${BASE}/publish/status`, () => HttpResponse.json(run)),
      http.get(`${BASE}/publish/dry-run-ok`, ({ request }) => HttpResponse.json({ ok: new URL(request.url).searchParams.get('sha') === 'good' })),
    );
    const r = (await client.publishStatus())!;
    expect(succeeded(r)).toBe(true);
    expect(isRunning(r)).toBe(false);
    expect(isRunning({ ...r, status: 'in_progress' })).toBe(true);
    expect(succeeded({ ...r, conclusion: 'failure' })).toBe(false);
    expect(await client.dryRunOk('good')).toBe(true);
    expect(await client.dryRunOk('bad')).toBe(false);
  });

  it('account endpoints', async () => {
    const calls: string[] = [];
    server.use(
      http.get(`${BASE}/me`, () => HttpResponse.json({ email: 'a@b.c', role: 'superadmin' })),
      http.get(`${BASE}/admins`, () => HttpResponse.json({ admins: [{ email: 'x@y.z', uid: 'u', createdAt: 't', createdBy: 'a@b.c' }] })),
      http.post(`${BASE}/admins`, async ({ request }) => (calls.push(JSON.stringify(await request.json())), HttpResponse.json({ email: 'n@y.z', uid: 'u2', createdAt: 't', createdBy: 'a@b.c' }))),
      http.post(`${BASE}/admins/password`, async ({ request }) => (calls.push(JSON.stringify(await request.json())), HttpResponse.json({ ok: true }))),
      http.delete(`${BASE}/admins`, ({ request }) => (calls.push(new URL(request.url).searchParams.get('email')!), HttpResponse.json({ ok: true }))),
    );
    expect(await client.me()).toEqual({ email: 'a@b.c', role: 'superadmin' });
    expect(await client.listAdmins()).toHaveLength(1);
    expect((await client.addAdmin('n@y.z', 'secret123')).uid).toBe('u2');
    await client.setAdminPassword('n@y.z', 'secret456');
    await client.removeAdmin('n@y.z');
    expect(calls).toEqual(['{"email":"n@y.z","password":"secret123"}', '{"email":"n@y.z","password":"secret456"}', 'n@y.z']);
  });

  it('uses an injected fetch when given', async () => {
    const c = new CmsApiClient({ baseUrl: BASE, idToken: async () => 't', fetch: async () => new Response('{"sha":"z","files":{}}') });
    expect((await c.getContent()).sha).toBe('z');
  });
});
