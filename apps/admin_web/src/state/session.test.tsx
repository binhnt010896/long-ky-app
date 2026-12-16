import { render, screen, waitFor } from '@testing-library/react';
import { describe, expect, it, vi } from 'vitest';

import { CmsApiClient } from '@/lib/api/cms-api-client';
import { FakeBackend } from '@/lib/api/fake-backend';
import * as auth from '@/lib/auth/auth-service';

import { screenFiles } from '../../test/fixtures';
import { useDraftStore } from './draft-store';
import { setApi } from './services';
import { SessionProvider, useSession } from './session';

function Probe() {
  const s = useSession();
  return (
    <p>
      {s.status}|{s.me?.role ?? '-'}|{s.error ?? ''}
    </p>
  );
}

function start(backend: FakeBackend, user: auth.SessionUser | null) {
  setApi(new CmsApiClient({ baseUrl: 'https://api.test', idToken: async () => 't', fetch: backend.fetch }));
  let emit: (u: auth.SessionUser | null) => void = () => {};
  vi.mocked(auth.onSessionChange).mockImplementation((cb) => {
    emit = cb;
    cb(user);
    return () => {};
  });
  render(
    <SessionProvider>
      <Probe />
    </SessionProvider>,
  );
  return { emit: (u: auth.SessionUser | null) => emit(u) };
}

describe('SessionProvider', () => {
  it('signed in + allowed → ready with role, and the draft loads', async () => {
    start(new FakeBackend({ files: screenFiles(), role: 'admin' }), { uid: 'u1', email: 'ed@x.com', provider: 'password' });
    expect(await screen.findByText('ready|admin|')).toBeInTheDocument();
    await waitFor(() => expect(useDraftStore.getState().status).toBe('ready'));
    expect(useDraftStore.getState().owner).toBe('u1');
  });

  it('the Worker refusing → forbidden with its message', async () => {
    const b = new FakeBackend({ files: screenFiles() });
    b.failNext['GET /me'] = { status: 403, error: 'friend@gmail.com is not allowed to use the CMS' };
    start(b, { uid: 'u1', email: 'friend@gmail.com', provider: 'google.com' });
    expect(await screen.findByText('forbidden|-|friend@gmail.com is not allowed to use the CMS')).toBeInTheDocument();
  });

  it('a server error → error (retryable)', async () => {
    const b = new FakeBackend({ files: screenFiles() });
    b.failNext['GET /me'] = { status: 500, error: 'boom' };
    start(b, { uid: 'u1', email: 'x', provider: 'google.com' });
    expect(await screen.findByText('error|-|boom')).toBeInTheDocument();
  });

  it('signing out resets the draft', async () => {
    const { emit } = start(new FakeBackend({ files: screenFiles() }), { uid: 'u1', email: 'x', provider: 'google.com' });
    await waitFor(() => expect(useDraftStore.getState().status).toBe('ready'));
    emit(null);
    expect(await screen.findByText('signed-out|-|')).toBeInTheDocument();
    expect(useDraftStore.getState().draft).toBeNull();
  });
});
