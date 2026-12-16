'use client';

import { GoogleLogo } from '@phosphor-icons/react';
import { useState } from 'react';

import { authErrorMessage, signInWithGoogle, signInWithPassword } from '@/lib/auth';

/** The same accounts as the Long Ký CMS: Google for the superadmin, email
 * and password for the admins created there. */
export function SignIn() {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string>();

  const run = async (f: () => Promise<void>) => {
    setBusy(true);
    setError(undefined);
    try {
      await f();
    } catch (e) {
      setError(authErrorMessage(e));
    }
    setBusy(false);
  };

  return (
    <main className="sign-in">
      <div className="card sign-in-card">
        <div className="brand">
          <strong>Long Chiến</strong>
          <span>quản trị nội dung</span>
        </div>
        <button className="btn btn-primary wide" disabled={busy} onClick={() => run(signInWithGoogle)}>
          <GoogleLogo size={18} weight="bold" /> Đăng nhập với Google
        </button>
        <div className="or">hoặc</div>
        <form
          onSubmit={(e) => {
            e.preventDefault();
            void run(() => signInWithPassword(email, password));
          }}
        >
          <div className="labelled">
            <label htmlFor="email">Email</label>
            <input id="email" type="text" inputMode="email" autoComplete="username" value={email} onChange={(e) => setEmail(e.target.value)} />
          </div>
          <div className="labelled">
            <label htmlFor="password">Mật khẩu</label>
            <input id="password" type="password" autoComplete="current-password" value={password} onChange={(e) => setPassword(e.target.value)} />
          </div>
          <button className="btn wide" type="submit" disabled={busy || !email || !password}>
            Đăng nhập
          </button>
        </form>
        {error && <p className="error-text">{error}</p>}
        <p className="help">Dùng tài khoản quản trị của Long Ký CMS. Mỗi lần lưu là một commit lên nhánh main trên GitHub.</p>
      </div>
    </main>
  );
}
