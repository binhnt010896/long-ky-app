'use client';

import { useState } from 'react';

import { authErrorMessage, changeOwnPassword } from '@/lib/auth/auth-service';
import { ACCENTS, useTheme, type ThemeMode } from '@/state/theme';

import { Button, Dialog, toast } from './ui';

export function AppearanceDialog({ open, onOpenChange }: { open: boolean; onOpenChange: (o: boolean) => void }) {
  const { mode, accent, setMode, setAccent } = useTheme();
  return (
    <Dialog open={open} onOpenChange={onOpenChange} title="Appearance" footer={<Button variant="primary" onClick={() => onOpenChange(false)}>Done</Button>}>
      <div className="stack">
        <span className="label">Theme</span>
        <div className="seg" role="radiogroup" aria-label="Theme">
          {(['light', 'dark', 'system'] as ThemeMode[]).map((m) => (
            <button key={m} type="button" role="radio" aria-checked={mode === m} onClick={() => setMode(m)}>
              {m === 'system' ? 'Auto' : m === 'light' ? 'Light' : 'Dark'}
            </button>
          ))}
        </div>
      </div>
      <div className="stack">
        <span className="label">Accent colour</span>
        <div className="row" role="radiogroup" aria-label="Accent colour" style={{ gap: 'var(--space-3)' }}>
          {ACCENTS.map((a) => (
            <button
              key={a.id}
              type="button"
              role="radio"
              aria-checked={accent === a.id}
              className="btn"
              data-accent-swatch={a.id}
              onClick={() => setAccent(a.id)}
              style={accent === a.id ? { borderColor: 'var(--color-ink)', boxShadow: 'inset 0 0 0 1px var(--color-ink)' } : undefined}
            >
              <span className="swatch" style={{ width: 16, height: 16, borderRadius: '50%', background: SWATCH[a.id] }} aria-hidden />
              {a.label}
            </button>
          ))}
        </div>
      </div>
    </Dialog>
  );
}

// Static swatch colours (the live accent is token-driven).
const SWATCH: Record<string, string> = {
  gold: 'oklch(70% 0.12 82)',
  slate: 'oklch(50% 0.04 250)',
  blue: 'oklch(55% 0.19 262)',
  teal: 'oklch(52% 0.09 185)',
  green: 'oklch(50% 0.13 145)',
  oxblood: 'oklch(38% 0.13 25)',
};

/** Password admins change their own password (re-entering the current one). */
export function ChangePasswordDialog({ open, onOpenChange }: { open: boolean; onOpenChange: (o: boolean) => void }) {
  const [current, setCurrent] = useState('');
  const [next, setNext] = useState('');
  const [again, setAgain] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const problem = next.length > 0 && next.length < 8 ? 'At least 8 characters.' : again && next !== again ? 'The two new passwords differ.' : null;
  const close = (o: boolean) => {
    if (!o) {
      setCurrent('');
      setNext('');
      setAgain('');
      setError(null);
    }
    onOpenChange(o);
  };
  const submit = async () => {
    setBusy(true);
    setError(null);
    try {
      await changeOwnPassword(current, next);
      toast('Password changed.');
      close(false);
    } catch (e) {
      setError(authErrorMessage(e));
    } finally {
      setBusy(false);
    }
  };
  return (
    <Dialog
      open={open}
      onOpenChange={close}
      title="Change password"
      footer={
        <>
          <Button onClick={() => close(false)}>Cancel</Button>
          <Button variant="primary" loading={busy} disabled={!current || next.length < 8 || next !== again} onClick={submit}>
            Change password
          </Button>
        </>
      }
    >
      <form
        className="stack"
        onSubmit={(e) => {
          e.preventDefault();
          if (current && next.length >= 8 && next === again) void submit();
        }}
      >
        <div className="field">
          <label htmlFor="pw-current">Current password</label>
          <input id="pw-current" className="input" type="password" autoComplete="current-password" value={current} onChange={(e) => setCurrent(e.target.value)} />
        </div>
        <div className="field">
          <label htmlFor="pw-new">New password</label>
          <input id="pw-new" className="input" type="password" autoComplete="new-password" value={next} onChange={(e) => setNext(e.target.value)} />
        </div>
        <div className="field">
          <label htmlFor="pw-again">New password again</label>
          <input id="pw-again" className="input" type="password" autoComplete="new-password" value={again} onChange={(e) => setAgain(e.target.value)} />
        </div>
        {(problem || error) && (
          <p className="small danger-text" role="alert">
            {error ?? problem}
          </p>
        )}
        <button type="submit" hidden />
      </form>
    </Dialog>
  );
}
