'use client';

import { useRouter } from 'next/navigation';
import { useEffect, type ReactNode } from 'react';

import { Shell } from '@/components/shell';
import { Button, LoadError, Spinner } from '@/components/ui';
import { useDraftStore } from '@/state/draft-store';
import { useSession } from '@/state/session';

/** Signed out → /sign-in; the Worker says no → explain; otherwise the shell. */
export function AuthGate({ children }: { children: ReactNode }) {
  const { status, error, signOut, retry } = useSession();
  const router = useRouter();

  useEffect(() => {
    if (status === 'signed-out') router.replace('/sign-in/');
  }, [status, router]);

  if (status === 'checking' || status === 'signed-out' || status === 'authorising') {
    return (
      <div className="signin">
        <Spinner label={status === 'authorising' ? 'Checking access' : 'Loading'} />
      </div>
    );
  }
  if (status === 'forbidden' || status === 'error') {
    return (
      <div className="signin">
        <div className="signin-card" role="alert">
          <h1>{status === 'forbidden' ? 'No access' : 'Can’t reach the CMS'}</h1>
          <p className="muted wrap-any">{error}</p>
          {status === 'forbidden' ? (
            <p className="small">Only the superadmin’s Google account and admins the superadmin created can use the CMS.</p>
          ) : null}
          <div className="row">
            {status === 'error' && (
              <Button variant="primary" onClick={retry}>
                Try again
              </Button>
            )}
            <Button onClick={() => void signOut()}>Sign out</Button>
          </div>
        </div>
      </div>
    );
  }
  return <Shell>{children}</Shell>;
}

/** Content pages: wait for the draft, offer Retry if it fails. */
export function DraftGate({ children }: { children: ReactNode }) {
  const status = useDraftStore((s) => s.status);
  const error = useDraftStore((s) => s.error);
  const reload = useDraftStore((s) => s.reload);
  if (status === 'error') return <LoadError error={error ?? 'Unknown error'} onRetry={() => void reload()} />;
  if (status !== 'ready') return <Spinner label="Loading content from main" />;
  return <>{children}</>;
}
