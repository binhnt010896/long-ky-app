import { Hono } from 'hono';
import { cors } from 'hono/cors';

import { AdminError, createAdmin, listAdmins, removeAdmin, setAdminPassword } from './admins';
import { AuthError, requireUser, verifyFirebaseIdToken, type CmsUser, type IdTokenVerifier } from './auth';
import {
  ConflictError,
  commitFiles,
  getContentAtHead,
  getLatestPublishRun,
  hasSuccessfulDryRunFor,
  triggerPublish,
} from './github';
import { MediaError, getMedia, putMedia } from './media';
import type { Env } from './types';

/** Swappable in route tests (the real one fetches Google's JWKS). */
export const appDeps: { verify: IdTokenVerifier } = { verify: verifyFirebaseIdToken };

const app = new Hono<{ Bindings: Env; Variables: { user: CmsUser } }>();

/** Whether a browser on [origin] may call this Worker: one of the deployed
 * admins listed in CMS_ORIGIN (comma-separated: the Long Ký CMS and the Long
 * Chiến admin), or any localhost port so local dev can talk to the live
 * Worker without redeploying it every time. */
export function allowedOrigin(origin: string, cmsOrigins: string): boolean {
  const listed = cmsOrigins.split(',').map((o) => o.trim()).filter(Boolean);
  return listed.includes(origin) || /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin);
}

app.use('*', async (c, next) =>
  cors({ origin: (origin) => (allowedOrigin(origin, c.env.CMS_ORIGIN) ? origin : null) })(c, next),
);

// Every route below needs a signed-in, allowlisted caller. The CMS's own
// sign-in page (not this Worker) is what's actually reachable without a
// token — every API call is refused without one.
app.use('*', async (c, next) => {
  try {
    c.set('user', await requireUser(c.req.raw, c.env, appDeps.verify));
  } catch (e) {
    if (e instanceof AuthError) return c.json({ error: e.message }, e.status as 401 | 403);
    throw e;
  }
  await next();
});

app.onError((e, c) => {
  if (e instanceof AdminError) return c.json({ error: e.message }, e.status);
  throw e;
});

/** Who the caller is — the CMS shows the Admins page to the superadmin only. */
app.get('/me', (c) => {
  const { email, role } = c.get('user');
  return c.json({ email, role });
});

// --- admin accounts (superadmin only) --------------------------------------

app.use('/admins/*', async (c, next) => {
  if (c.get('user').role !== 'superadmin') return c.json({ error: 'Only the superadmin can manage admins' }, 403);
  await next();
});
app.use('/admins', async (c, next) => {
  if (c.get('user').role !== 'superadmin') return c.json({ error: 'Only the superadmin can manage admins' }, 403);
  await next();
});

app.get('/admins', async (c) => c.json({ admins: await listAdmins(c.env) }));

app.post('/admins', async (c) => {
  const body = (await c.req.json().catch(() => ({}))) as { email?: unknown; password?: unknown };
  const admin = await createAdmin(c.env, c.get('user').email, body.email, body.password);
  return c.json(admin, 201);
});

app.post('/admins/password', async (c) => {
  const body = (await c.req.json().catch(() => ({}))) as { email?: unknown; password?: unknown };
  await setAdminPassword(c.env, body.email, body.password);
  return c.json({ ok: true });
});

app.delete('/admins', async (c) => {
  await removeAdmin(c.env, c.req.query('email'));
  return c.json({ ok: true });
});

app.get('/content', async (c) => {
  const result = await getContentAtHead(c.env);
  return c.json(result);
});

app.post('/commit', async (c) => {
  const body = await c.req.json();
  try {
    const result = await commitFiles(c.env, body);
    return c.json(result);
  } catch (e) {
    if (e instanceof ConflictError) {
      return c.json({ error: 'main moved since this draft was loaded — reload and retry' }, 409);
    }
    throw e;
  }
});

app.put('/media', async (c) => {
  const path = c.req.query('path');
  if (!path) return c.json({ error: 'path is required' }, 400);
  const body = c.req.raw.body;
  if (!body) return c.json({ error: 'request body is required' }, 400);

  const contentType = c.req.header('Content-Type') ?? '';
  const contentLengthHeader = c.req.header('Content-Length');
  const contentLength = contentLengthHeader ? Number(contentLengthHeader) : null;

  try {
    await putMedia(c.env, path, body, contentType, contentLength);
    return c.json({ ok: true });
  } catch (e) {
    if (e instanceof MediaError) return c.json({ error: e.message }, e.status as 413 | 415);
    throw e;
  }
});

app.get('/media', async (c) => {
  const path = c.req.query('path');
  if (!path) return c.json({ error: 'path is required' }, 400);
  try {
    const obj = await getMedia(c.env, path);
    return new Response(obj.body, {
      headers: { 'Content-Type': obj.httpMetadata?.contentType ?? 'application/octet-stream' },
    });
  } catch (e) {
    if (e instanceof MediaError) return c.json({ error: e.message }, e.status as 404);
    throw e;
  }
});

app.post('/publish', async (c) => {
  const body = (await c.req.json().catch(() => ({}))) as {
    dryRun?: boolean;
    mode?: 'incremental' | 'full';
    expectedSha?: string;
  };
  await triggerPublish(
    c.env,
    Boolean(body.dryRun),
    fetch,
    body.mode ?? 'incremental',
    body.expectedSha,
  );
  return c.json({ ok: true });
});

app.get('/publish/status', async (c) => {
  const status = await getLatestPublishRun(c.env);
  return c.json(status);
});

/** Whether [sha] (?sha=) already has a successful dry run behind it — the
 * CMS's Publish gate (decision K3). */
app.get('/publish/dry-run-ok', async (c) => {
  const sha = c.req.query('sha');
  if (!sha) return c.json({ error: 'sha is required' }, 400);
  const ok = await hasSuccessfulDryRunFor(c.env, sha);
  return c.json({ ok });
});

export default app;
