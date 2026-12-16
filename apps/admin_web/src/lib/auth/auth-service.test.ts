import { beforeEach, describe, expect, it, vi } from 'vitest';

const fb = vi.hoisted(() => ({
  currentUser: null as null | Record<string, unknown>,
  onAuthStateChanged: vi.fn(),
  signInWithPopup: vi.fn(async () => ({})),
  signInWithEmailAndPassword: vi.fn(async () => ({})),
  signOut: vi.fn(async () => {}),
  reauthenticateWithCredential: vi.fn(async () => ({})),
  updatePassword: vi.fn(async () => {}),
}));

vi.mock('./firebase', () => ({ firebaseAuth: () => fb }));
vi.mock('firebase/auth', () => ({
  GoogleAuthProvider: class {},
  EmailAuthProvider: { credential: (email: string, pw: string) => ({ email, pw }) },
  onAuthStateChanged: fb.onAuthStateChanged,
  signInWithPopup: fb.signInWithPopup,
  signInWithEmailAndPassword: fb.signInWithEmailAndPassword,
  signOut: fb.signOut,
  reauthenticateWithCredential: fb.reauthenticateWithCredential,
  updatePassword: fb.updatePassword,
}));

// The global test setup mocks this module; here we test the real one.
const real = await vi.importActual<typeof import('./auth-service')>('./auth-service');

beforeEach(() => {
  fb.currentUser = null;
  vi.clearAllMocks();
});

describe('auth-service (Firebase wrapper)', () => {
  it('maps the Firebase user to a SessionUser with its provider', () => {
    const cb = vi.fn();
    fb.onAuthStateChanged.mockImplementation((_a: unknown, f: (u: unknown) => void) => {
      f({ uid: 'u1', email: 'ed@x.com', providerData: [{ providerId: 'password' }] });
      f(null);
      return () => {};
    });
    real.onSessionChange(cb);
    expect(cb).toHaveBeenNthCalledWith(1, { uid: 'u1', email: 'ed@x.com', provider: 'password' });
    expect(cb).toHaveBeenNthCalledWith(2, null);
  });

  it('signs in with Google, with a trimmed email + password, and out', async () => {
    await real.signInWithGoogle();
    expect(fb.signInWithPopup).toHaveBeenCalled();
    await real.signInWithPassword(' ed@x.com ', 'pw');
    expect(fb.signInWithEmailAndPassword).toHaveBeenCalledWith(fb, 'ed@x.com', 'pw');
    await real.signOut();
    expect(fb.signOut).toHaveBeenCalled();
  });

  it('changeOwnPassword re-authenticates first', async () => {
    await expect(real.changeOwnPassword('a', 'b')).rejects.toThrow('Not signed in');
    const user = { email: 'ed@x.com' };
    fb.currentUser = user;
    await real.changeOwnPassword('old', 'new-pass');
    expect(fb.reauthenticateWithCredential).toHaveBeenCalledWith(user, { email: 'ed@x.com', pw: 'old' });
    expect(fb.updatePassword).toHaveBeenCalledWith(user, 'new-pass');
  });

  it('currentIdToken returns a fresh token or throws when signed out', async () => {
    await expect(real.currentIdToken()).rejects.toThrow('Not signed in');
    fb.currentUser = { getIdToken: async () => 'tok' };
    expect(await real.currentIdToken()).toBe('tok');
  });
});
