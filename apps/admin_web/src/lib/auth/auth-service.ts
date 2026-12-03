/**
 * Everything the CMS does with Firebase Auth, behind one module so tests can
 * replace it (`vi.mock('@/lib/auth/auth-service')`).
 *
 * Two ways in: the superadmin signs in with Google; admins the superadmin
 * created sign in with email + password. Who may do what is decided by the
 * Worker (`GET /me`), never here.
 */
import {
  EmailAuthProvider,
  GoogleAuthProvider,
  onAuthStateChanged,
  reauthenticateWithCredential,
  signInWithEmailAndPassword,
  signInWithPopup,
  signOut as fbSignOut,
  updatePassword,
} from 'firebase/auth';

import { DEMO } from '../demo';
import { firebaseAuth } from './firebase';

export interface SessionUser {
  uid: string;
  email: string | null;
  /** 'google.com' | 'password' | … */
  provider: string | null;
}

// Demo mode: a fake session, no Firebase (see lib/demo.ts).
const demoListeners = new Set<(u: SessionUser | null) => void>();
let demoUser: SessionUser | null = null;
if (DEMO && typeof sessionStorage !== 'undefined') {
  try {
    demoUser = JSON.parse(sessionStorage.getItem('cms.demoUser') ?? 'null') as SessionUser | null;
  } catch {
    demoUser = null;
  }
}
function setDemoUser(u: SessionUser | null) {
  demoUser = u;
  try {
    sessionStorage.setItem('cms.demoUser', JSON.stringify(u));
  } catch {
    // ignore
  }
  demoListeners.forEach((l) => l(u));
}

export function onSessionChange(cb: (user: SessionUser | null) => void): () => void {
  if (DEMO) {
    demoListeners.add(cb);
    cb(demoUser);
    return () => demoListeners.delete(cb);
  }
  return onAuthStateChanged(firebaseAuth(), (u) =>
    cb(u ? { uid: u.uid, email: u.email, provider: u.providerData[0]?.providerId ?? null } : null),
  );
}

export async function signInWithGoogle(): Promise<void> {
  if (DEMO) return setDemoUser({ uid: 'demo', email: 'binhnt.010896@gmail.com', provider: 'google.com' });
  await signInWithPopup(firebaseAuth(), new GoogleAuthProvider());
}

export async function signInWithPassword(email: string, password: string): Promise<void> {
  if (DEMO) return setDemoUser({ uid: 'demo-admin', email: email.trim(), provider: 'password' });
  await signInWithEmailAndPassword(firebaseAuth(), email.trim(), password);
}

export async function signOut(): Promise<void> {
  if (DEMO) return setDemoUser(null);
  await fbSignOut(firebaseAuth());
}

/** For password admins: re-authenticates with the current password first
 * (Firebase requires a recent sign-in), then sets the new one. */
export async function changeOwnPassword(current: string, next: string): Promise<void> {
  if (DEMO) return;
  const user = firebaseAuth().currentUser;
  if (!user?.email) throw new Error('Not signed in with a password account');
  await reauthenticateWithCredential(user, EmailAuthProvider.credential(user.email, current));
  await updatePassword(user, next);
}

/** A fresh ID token for every Worker call (they expire hourly). */
export async function currentIdToken(): Promise<string> {
  if (DEMO) return 'demo-token';
  const user = firebaseAuth().currentUser;
  if (!user) throw new Error('Not signed in');
  return user.getIdToken();
}

/** Turns Firebase's error codes into sentences. */
export function authErrorMessage(e: unknown): string {
  const code = (e as { code?: string })?.code ?? '';
  switch (code) {
    case 'auth/invalid-credential':
    case 'auth/wrong-password':
    case 'auth/user-not-found':
    case 'auth/invalid-login-credentials':
      return 'That email and password don’t match an admin account.';
    case 'auth/too-many-requests':
      return 'Too many attempts. Wait a few minutes, then try again.';
    case 'auth/popup-closed-by-user':
    case 'auth/cancelled-popup-request':
      return 'The Google window was closed before signing in finished.';
    case 'auth/popup-blocked':
      return 'The browser blocked the Google window. Allow pop-ups for this site and try again.';
    case 'auth/network-request-failed':
      return 'No connection to Google. Check the network and try again.';
    case 'auth/weak-password':
      return 'Choose a longer password (at least 8 characters).';
    case 'auth/requires-recent-login':
      return 'Sign in again, then change the password.';
    case 'auth/user-disabled':
      return 'This account has been turned off.';
    default:
      return (e as { message?: string })?.message || 'Sign-in failed.';
  }
}
