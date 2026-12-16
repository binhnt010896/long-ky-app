'use client';

import { GoogleLogo } from '@phosphor-icons/react';
import { useRouter } from 'next/navigation';
import { useEffect, useState } from 'react';

import { Button } from '@/components/ui';
import { authErrorMessage, signInWithGoogle, signInWithPassword } from '@/lib/auth/auth-service';
import { useSession } from '@/state/session';

export function SignInScreen() {
  const { status } = useSession();
  const router = useRouter();
  const [busy, setBusy] = useState<'google' | 'password' | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');

  useEffect(() => {
    if (status !== 'checking' && status !== 'signed-out') router.replace('/');
  }, [status, router]);

  const run = async (kind: 'google' | 'password', f: () => Promise<void>) => {
    setBusy(kind);
    setError(null);
    try {
      await f();
    } catch (e) {
      setError(authErrorMessage(e));
    } finally {
      setBusy(null);
    }
  };

  return (
    <main className="signin">
      <div className="signin-card">
        <div className="row" style={{ gap: 'var(--space-3)' }}>
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src="/long-ky-logo.png" alt="" width={44} height={44} style={{ borderRadius: 'var(--radius-md)' }} />
          <div>
            <h1>Long Ký CMS</h1>
            <p className="muted small">The content desk for the chronicle.</p>
          </div>
        </div>

        <Button variant="primary" loading={busy === 'google'} disabled={busy !== null} onClick={() => run('google', signInWithGoogle)}>
          <GoogleLogo size={18} weight="bold" /> Sign in with Google
        </Button>
        <p className="hint" style={{ marginTop: 'calc(-1 * var(--space-3))' }}>
          For the superadmin account.
        </p>

        <div className="divider">or with an admin account</div>

        <form
          className="stack"
          onSubmit={(e) => {
            e.preventDefault();
            void run('password', () => signInWithPassword(email, password));
          }}
        >
          <div className="field">
            <label htmlFor="signin-email">Email</label>
            <input id="signin-email" className="input" type="email" autoComplete="username" required value={email} onChange={(e) => setEmail(e.target.value)} />
          </div>
          <div className="field">
            <label htmlFor="signin-password">Password</label>
            <input id="signin-password" className="input" type="password" autoComplete="current-password" required value={password} onChange={(e) => setPassword(e.target.value)} />
          </div>
          <Button type="submit" loading={busy === 'password'} disabled={busy !== null || !email || !password}>
            Sign in
          </Button>
        </form>

        {error && (
          <p className="notice" data-tone="danger" role="alert">
            {error}
          </p>
        )}
        <p className="hint">
          Admin accounts are created by the superadmin. Forgot your password? Ask them to set a new one.
        </p>
      </div>
    </main>
  );
}
