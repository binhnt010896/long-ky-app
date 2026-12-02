'use client';

import { Key, Trash, UserPlus } from '@phosphor-icons/react';
import { useCallback, useEffect, useState } from 'react';

import { Button, ConfirmDialog, Dialog, Empty, IconButton, Spinner, toast } from '@/components/ui';
import { CmsApiError, type AdminAccount } from '@/lib/api/cms-api-client';
import { getApi } from '@/state/services';
import { useSession } from '@/state/session';

export const MIN_PASSWORD = 8;

/** Superadmin only: create password admins, set their password, remove them. */
export function AdminsScreen() {
  const { me } = useSession();
  if (me?.role !== 'superadmin') {
    return <Empty>Only the superadmin can manage admins.</Empty>;
  }
  return <Admins />;
}

const msg = (e: unknown) => (e instanceof CmsApiError ? e.message : e instanceof Error ? e.message : String(e));

function Admins() {
  const [admins, setAdmins] = useState<AdminAccount[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [adding, setAdding] = useState(false);
  const [passwordFor, setPasswordFor] = useState<string | null>(null);
  const [removing, setRemoving] = useState<string | null>(null);

  const load = useCallback(async () => {
    setError(null);
    try {
      setAdmins(await getApi().listAdmins());
    } catch (e) {
      setError(msg(e));
    }
  }, []);
  useEffect(() => void load(), [load]);

  return (
    <>
      <header className="page-head">
        <div>
          <h1>Admins</h1>
          <p className="lede">
            People you add here sign in with their email and the password you set. They can edit and publish content; only you can manage admins.
          </p>
        </div>
        <span className="spacer" />
        <Button variant="primary" onClick={() => setAdding(true)}>
          <UserPlus size={16} /> Add admin
        </Button>
      </header>
      {error && (
        <div className="notice" data-tone="danger" role="alert" style={{ marginBottom: 'var(--space-4)' }}>
          <span style={{ flex: 1 }}>{error}</span>
          <Button size="sm" onClick={() => void load()}>
            Retry
          </Button>
        </div>
      )}
      {admins === null ? (
        !error && <Spinner label="Loading admins" />
      ) : admins.length === 0 ? (
        <Empty>No admins yet. You’re the only one who can sign in.</Empty>
      ) : (
        <table className="table">
          <thead>
            <tr>
              <th>Email</th>
              <th>Added</th>
              <th>By</th>
              <th>
                <span className="visually-hidden">Actions</span>
              </th>
            </tr>
          </thead>
          <tbody>
            {admins.map((a) => (
              <tr key={a.email}>
                <td className="mono">{a.email}</td>
                <td className="num">{new Date(a.createdAt).toLocaleDateString()}</td>
                <td className="small muted">{a.createdBy}</td>
                <td style={{ textAlign: 'right', whiteSpace: 'nowrap' }}>
                  <IconButton label={`Set a new password for ${a.email}`} onClick={() => setPasswordFor(a.email)}>
                    <Key size={16} />
                  </IconButton>
                  <IconButton label={`Remove ${a.email}`} tone="danger" onClick={() => setRemoving(a.email)}>
                    <Trash size={16} />
                  </IconButton>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
      <CredentialsDialog
        open={adding}
        onOpenChange={setAdding}
        title="Add admin"
        submitLabel="Add admin"
        withEmail
        onSubmit={async (email, password) => {
          await getApi().addAdmin(email, password);
          toast(`${email} can now sign in.`);
          await load();
        }}
      />
      <CredentialsDialog
        open={passwordFor !== null}
        onOpenChange={(o) => !o && setPasswordFor(null)}
        title={`New password for ${passwordFor ?? ''}`}
        submitLabel="Set password"
        note="They’re signed out everywhere and need the new password next time."
        onSubmit={async (_email, password) => {
          await getApi().setAdminPassword(passwordFor!, password);
          toast(`New password set for ${passwordFor}.`);
        }}
      />
      <ConfirmDialog
        open={removing !== null}
        onOpenChange={(o) => !o && setRemoving(null)}
        title="Remove admin"
        confirmLabel="Remove"
        onConfirm={async () => {
          const email = removing!;
          try {
            await getApi().removeAdmin(email);
            toast(`${email} can no longer sign in.`);
            await load();
          } catch (e) {
            setError(msg(e));
          }
        }}
      >
        <p>
          <code>{removing}</code> loses access immediately and their sign-in account is deleted. Content they committed stays.
        </p>
      </ConfirmDialog>
    </>
  );
}

function CredentialsDialog({
  open,
  onOpenChange,
  title,
  submitLabel,
  withEmail,
  note,
  onSubmit,
}: {
  open: boolean;
  onOpenChange: (o: boolean) => void;
  title: string;
  submitLabel: string;
  withEmail?: boolean;
  note?: string;
  onSubmit: (email: string, password: string) => Promise<void>;
}) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [show, setShow] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const emailOk = !withEmail || /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim());
  const ok = emailOk && password.length >= MIN_PASSWORD;
  const close = (o: boolean) => {
    if (!o) {
      setEmail('');
      setPassword('');
      setShow(false);
      setError(null);
    }
    onOpenChange(o);
  };
  const submit = async () => {
    if (!ok) return;
    setBusy(true);
    setError(null);
    try {
      await onSubmit(email.trim().toLowerCase(), password);
      close(false);
    } catch (e) {
      setError(msg(e));
    } finally {
      setBusy(false);
    }
  };
  return (
    <Dialog
      open={open}
      onOpenChange={close}
      title={title}
      footer={
        <>
          <Button onClick={() => close(false)}>Cancel</Button>
          <Button variant="primary" disabled={!ok} loading={busy} onClick={submit}>
            {submitLabel}
          </Button>
        </>
      }
    >
      <form
        className="stack"
        onSubmit={(e) => {
          e.preventDefault();
          void submit();
        }}
      >
        {withEmail && (
          <div className="field">
            <label htmlFor="admin-email">Email</label>
            <input id="admin-email" className="input" type="email" autoComplete="off" value={email} onChange={(e) => setEmail(e.target.value)} />
          </div>
        )}
        <div className="field">
          <label htmlFor="admin-password">Password</label>
          <div className="row" style={{ flexWrap: 'nowrap' }}>
            <input
              id="admin-password"
              className="input"
              type={show ? 'text' : 'password'}
              autoComplete="new-password"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              aria-describedby="admin-password-hint"
            />
            <Button size="sm" onClick={() => setShow((s) => !s)} aria-pressed={show}>
              {show ? 'Hide' : 'Show'}
            </Button>
          </div>
          <span id="admin-password-hint" className="hint">
            At least {MIN_PASSWORD} characters. Share it with them privately.
          </span>
        </div>
        {note && <p className="small muted">{note}</p>}
        {error && (
          <p className="small danger-text" role="alert">
            {error}
          </p>
        )}
        <button type="submit" hidden />
      </form>
    </Dialog>
  );
}
