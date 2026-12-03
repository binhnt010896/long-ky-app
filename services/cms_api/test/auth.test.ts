import { env } from 'cloudflare:test';
import { describe, expect, it } from 'vitest';

import { AuthError, requireUser } from '../src/auth';
import type { Env } from '../src/types';

const testEnv = env as unknown as Env;

function request(headers: Record<string, string> = {}): Request {
  return new Request('https://cms-api.example/content', { headers });
}

describe('requireUser', () => {
  it('refuses a request with no Authorization header', async () => {
    await expect(requireUser(request(), testEnv)).rejects.toThrow(AuthError);
  });

  it('refuses a non-Bearer Authorization header', async () => {
    await expect(
      requireUser(request({ Authorization: 'Basic dXNlcjpwYXNz' }), testEnv),
    ).rejects.toThrow(AuthError);
  });

  it('refuses a token a foreign/garbled signature check rejects', async () => {
    const verify = async () => {
      throw new Error('signature verification failed');
    };
    await expect(
      requireUser(request({ Authorization: 'Bearer garbage' }), testEnv, verify),
    ).rejects.toThrow(/invalid or expired/i);
  });

  it('refuses a verified token with no email claim', async () => {
    const verify = async () => ({});
    await expect(
      requireUser(request({ Authorization: 'Bearer x' }), testEnv, verify),
    ).rejects.toThrow(/no verified email/i);
  });

  it('refuses a verified token whose email is not marked verified', async () => {
    const verify = async () => ({ email: 'binhnt.010896@gmail.com', email_verified: false, sub: 'u' });
    await expect(
      requireUser(request({ Authorization: 'Bearer x' }), testEnv, verify),
    ).rejects.toThrow(/no verified email/i);
  });

  it('refuses a verified, verified-email token not on the allowlist', async () => {
    const verify = async () => ({ email: 'someone-else@gmail.com', email_verified: true, sub: 'u' });
    const err = await requireUser(request({ Authorization: 'Bearer x' }), testEnv, verify).catch(
      (e) => e,
    );
    expect(err).toBeInstanceOf(AuthError);
    expect((err as AuthError).status).toBe(403);
  });

  it('accepts a verified token for an allowlisted email (case-insensitive)', async () => {
    const verify = async () => ({
      email: 'BinhNT.010896@gmail.com',
      email_verified: true,
      sub: 'uid-super',
      firebase: { sign_in_provider: 'google.com' },
    });
    const user = await requireUser(request({ Authorization: 'Bearer x' }), testEnv, verify);
    expect(user).toEqual({ email: 'BinhNT.010896@gmail.com', uid: 'uid-super', role: 'superadmin' });
  });
});

describe('requireUser — roles', () => {
  const bearer = () => request({ Authorization: 'Bearer x' });
  const put = (email: string, rec: object) => testEnv.ADMINS.put(`admin:${email}`, JSON.stringify(rec));

  it('a Google sign-in for a non-superadmin email is refused (403)', async () => {
    const verify = async () => ({ email: 'friend@gmail.com', email_verified: true, sub: 'u1', firebase: { sign_in_provider: 'google.com' } });
    await expect(requireUser(bearer(), testEnv, verify)).rejects.toMatchObject({ status: 403 });
  });

  it('the superadmin email signing in any way but Google is refused', async () => {
    const verify = async () => ({ email: 'binhnt.010896@gmail.com', email_verified: true, sub: 'u', firebase: { sign_in_provider: 'anonymous' } });
    await expect(requireUser(bearer(), testEnv, verify)).rejects.toThrow(/must sign in with Google/);
    const viaPassword = async () => ({ email: 'binhnt.010896@gmail.com', sub: 'u', firebase: { sign_in_provider: 'password' } });
    await expect(requireUser(bearer(), testEnv, viaPassword)).rejects.toMatchObject({ status: 403 });
  });

  it('honours the older ALLOWED_EMAILS name', async () => {
    const env = { ...testEnv, SUPERADMIN_EMAILS: '', ALLOWED_EMAILS: 'old@x.com' } as Env;
    const verify = async () => ({ email: 'old@x.com', email_verified: true, sub: 'u', firebase: { sign_in_provider: 'google.com' } });
    expect((await requireUser(bearer(), env, verify)).role).toBe('superadmin');
  });

  it('a password admin the superadmin created is an admin (no verified email needed)', async () => {
    await put('editor@x.com', { email: 'editor@x.com', uid: 'uid-ed', createdAt: 't', createdBy: 'b', boundAt: 1000 });
    const verify = async () => ({ email: 'Editor@x.com', email_verified: false, sub: 'uid-ed', auth_time: 2000, firebase: { sign_in_provider: 'password' } });
    expect(await requireUser(bearer(), testEnv, verify)).toEqual({ email: 'Editor@x.com', uid: 'uid-ed', role: 'admin' });
  });

  it('refuses a password account whose uid is not the one the Worker created', async () => {
    await put('editor2@x.com', { email: 'editor2@x.com', uid: 'uid-real', createdAt: 't', createdBy: 'b', boundAt: 1000 });
    const verify = async () => ({ email: 'editor2@x.com', sub: 'uid-squatter', auth_time: 2000, firebase: { sign_in_provider: 'password' } });
    await expect(requireUser(bearer(), testEnv, verify)).rejects.toMatchObject({ status: 403 });
  });

  it('refuses a session that started before the last password reset', async () => {
    await put('editor3@x.com', { email: 'editor3@x.com', uid: 'u3', createdAt: 't', createdBy: 'b', boundAt: 5000 });
    const verify = async () => ({ email: 'editor3@x.com', sub: 'u3', auth_time: 4999, firebase: { sign_in_provider: 'password' } });
    await expect(requireUser(bearer(), testEnv, verify)).rejects.toMatchObject({ status: 403 });
  });

  it('refuses a password account nobody added', async () => {
    const verify = async () => ({ email: 'stranger@x.com', sub: 'u9', auth_time: 9, firebase: { sign_in_provider: 'password' } });
    await expect(requireUser(bearer(), testEnv, verify)).rejects.toMatchObject({ status: 403 });
  });

  it('refuses a token with no uid', async () => {
    const verify = async () => ({ email: 'binhnt.010896@gmail.com', email_verified: true });
    await expect(requireUser(bearer(), testEnv, verify)).rejects.toMatchObject({ status: 401 });
  });
});
