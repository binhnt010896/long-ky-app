'use client';

/**
 * Firebase sign-in, the same accounts as the Long Ký CMS: the superadmin with
 * Google, and admins the superadmin created there with email + password. Who
 * may read and save is decided by services/cms_api, never here.
 */
import { getApps, initializeApp } from 'firebase/app';
import {
  GoogleAuthProvider,
  browserLocalPersistence,
  getAuth,
  onAuthStateChanged,
  setPersistence,
  signInWithEmailAndPassword,
  signInWithPopup,
  signOut as fbSignOut,
  type Auth,
} from 'firebase/auth';

import { firebaseConfig } from './config';

let auth: Auth | null = null;

/** Lazily initialised so nothing touches Firebase during the static build. */
function firebaseAuth(): Auth {
  if (!auth) {
    auth = getAuth(getApps()[0] ?? initializeApp(firebaseConfig));
    void setPersistence(auth, browserLocalPersistence);
  }
  return auth;
}

export function onSessionChange(cb: (email: string | null) => void): () => void {
  return onAuthStateChanged(firebaseAuth(), (u) => cb(u ? (u.email ?? u.uid) : null));
}

export const signInWithGoogle = () => signInWithPopup(firebaseAuth(), new GoogleAuthProvider()).then(() => undefined);
export const signInWithPassword = (email: string, password: string) =>
  signInWithEmailAndPassword(firebaseAuth(), email.trim(), password).then(() => undefined);
export const signOut = () => fbSignOut(firebaseAuth());

/** A fresh ID token for every Worker call (they expire hourly). */
export async function idToken(): Promise<string> {
  const user = firebaseAuth().currentUser;
  if (!user) throw new Error('Chưa đăng nhập');
  return user.getIdToken();
}

/** Firebase's error codes as Vietnamese sentences. */
export function authErrorMessage(e: unknown): string {
  switch ((e as { code?: string })?.code ?? '') {
    case 'auth/invalid-credential':
    case 'auth/wrong-password':
    case 'auth/user-not-found':
    case 'auth/invalid-login-credentials':
      return 'Email và mật khẩu không khớp với tài khoản quản trị nào.';
    case 'auth/too-many-requests':
      return 'Thử quá nhiều lần. Đợi vài phút rồi thử lại.';
    case 'auth/popup-closed-by-user':
    case 'auth/cancelled-popup-request':
      return 'Cửa sổ Google đã đóng trước khi đăng nhập xong.';
    case 'auth/popup-blocked':
      return 'Trình duyệt chặn cửa sổ Google. Cho phép pop-up cho trang này rồi thử lại.';
    case 'auth/unauthorized-domain':
      return 'Tên miền này chưa được phép đăng nhập Google (Firebase Authentication → Settings → Authorized domains).';
    case 'auth/network-request-failed':
      return 'Không kết nối được tới Google. Kiểm tra mạng rồi thử lại.';
    default:
      return (e as { message?: string })?.message || 'Đăng nhập thất bại.';
  }
}
