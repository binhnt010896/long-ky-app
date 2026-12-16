'use client';

import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';

import { CmsApiError, type Me } from '@/lib/api/cms-api-client';
import * as auth from '@/lib/auth/auth-service';

import { useDraftStore } from './draft-store';
import { clearSavedDraft, flushDraftSave } from './draft-persistence';
import { useMediaSession } from './media-session';
import { getApi } from './services';

export type SessionStatus = 'checking' | 'signed-out' | 'authorising' | 'ready' | 'forbidden' | 'error';

interface SessionValue {
  status: SessionStatus;
  user: auth.SessionUser | null;
  me: Me | null;
  error: string | null;
  signOut: () => Promise<void>;
  retry: () => void;
}

const SessionContext = createContext<SessionValue | null>(null);

export function SessionProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<auth.SessionUser | null>(null);
  const [status, setStatus] = useState<SessionStatus>('checking');
  const [me, setMe] = useState<Me | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [attempt, setAttempt] = useState(0);

  useEffect(() => auth.onSessionChange((u) => {
    setUser(u);
    setMe(null);
    setError(null);
    setStatus(u ? 'authorising' : 'signed-out');
    if (!u) {
      useDraftStore.getState().reset();
      useMediaSession.getState().clear();
    }
  }), []);

  // Ask the Worker who we are; it alone decides access.
  useEffect(() => {
    if (!user) return;
    let cancelled = false;
    setStatus('authorising');
    getApi()
      .me()
      .then((m) => {
        if (cancelled) return;
        setMe(m);
        setStatus('ready');
        void useDraftStore.getState().load(user.uid);
      })
      .catch((e) => {
        if (cancelled) return;
        if (e instanceof CmsApiError && (e.status === 403 || e.status === 401)) {
          setStatus('forbidden');
          setError(e.message);
        } else {
          setStatus('error');
          setError(e instanceof Error ? e.message : String(e));
        }
      });
    return () => {
      cancelled = true;
    };
  }, [user, attempt]);

  const signOut = useCallback(async () => {
    await flushDraftSave();
    if (user) await clearSavedDraft(user.uid);
    useMediaSession.getState().clear();
    await auth.signOut();
  }, [user]);

  const value = useMemo(() => ({ status, user, me, error, signOut, retry: () => setAttempt((n) => n + 1) }), [status, user, me, error, signOut]);
  return <SessionContext.Provider value={value}>{children}</SessionContext.Provider>;
}

export function useSession(): SessionValue {
  const v = useContext(SessionContext);
  if (!v) throw new Error('useSession outside SessionProvider');
  return v;
}

/** For tests and stories: a fixed session. */
export function StaticSession({ value, children }: { value: Partial<SessionValue>; children: ReactNode }) {
  const v: SessionValue = {
    status: 'ready',
    user: { uid: 'test-uid', email: 'binhnt.010896@gmail.com', provider: 'google.com' },
    me: { email: 'binhnt.010896@gmail.com', role: 'superadmin' },
    error: null,
    signOut: async () => {},
    retry: () => {},
    ...value,
  };
  return <SessionContext.Provider value={v}>{children}</SessionContext.Provider>;
}
