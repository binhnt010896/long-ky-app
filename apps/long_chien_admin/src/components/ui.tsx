'use client';

import * as Dialog from '@radix-ui/react-dialog';
import { WarningCircle, Warning } from '@phosphor-icons/react';
import { create } from 'zustand';
import { useEffect, type ReactNode } from 'react';

import type { Issue } from '@/lib/store';

export function TierBadge({ tier, large = false }: { tier: string; large?: boolean }) {
  return (
    <span className={`tier tier-${tier.toLowerCase()}${large ? ' tier-lg' : ''}`} title={`Bậc ${tier}`}>
      {tier}
    </span>
  );
}

export function IssueList({ issues }: { issues: Issue[] }) {
  const errors = issues.filter((i) => i.error);
  const warns = issues.filter((i) => !i.error);
  return (
    <div className={`issues ${errors.length ? 'has-errors' : 'warn-only'}`} role="status">
      {[...errors, ...warns].map((i, n) => (
        <div key={n} className={`issue ${i.error ? 'is-error' : 'is-warn'}`}>
          {i.error ? <WarningCircle size={18} weight="bold" /> : <Warning size={18} weight="bold" />}
          <span>
            <b>{i.error ? 'Lỗi' : 'Lưu ý'}</b> · {i.where}: {i.message}
          </span>
        </div>
      ))}
    </div>
  );
}

export function Section({ title, help, action, children }: { title: string; help?: string; action?: ReactNode; children: ReactNode }) {
  return (
    <section className="section">
      <header>
        <h3>{title}</h3>
        {action}
      </header>
      {help && <p className="help">{help}</p>}
      {children}
    </section>
  );
}

// ---------------------------------------------------------------- confirm

interface ConfirmRequest {
  title: string;
  body?: string;
  ok: string;
  danger?: boolean;
  resolve: (ok: boolean) => void;
}

const useConfirmState = create<{ req?: ConfirmRequest }>(() => ({}));

/** Asks a yes/no question in a dialog. */
export function confirm(title: string, opts: { body?: string; ok?: string; danger?: boolean } = {}): Promise<boolean> {
  return new Promise((resolve) => useConfirmState.setState({ req: { title, ok: opts.ok ?? 'Đồng ý', ...opts, resolve } }));
}

export function ConfirmHost() {
  const req = useConfirmState((s) => s.req);
  const close = (ok: boolean) => {
    req?.resolve(ok);
    useConfirmState.setState({ req: undefined });
  };
  return (
    <Dialog.Root open={!!req} onOpenChange={(open) => !open && close(false)}>
      <Dialog.Portal>
        <Dialog.Overlay className="dialog-overlay" />
        <Dialog.Content className="dialog">
          <Dialog.Title>{req?.title}</Dialog.Title>
          {req?.body ? <Dialog.Description>{req.body}</Dialog.Description> : <Dialog.Description className="sr-only">{req?.title}</Dialog.Description>}
          <div className="dialog-actions">
            <button className="btn" onClick={() => close(false)}>
              Huỷ
            </button>
            <button className={`btn ${req?.danger ? 'btn-danger' : 'btn-primary'}`} onClick={() => close(true)} autoFocus>
              {req?.ok}
            </button>
          </div>
        </Dialog.Content>
      </Dialog.Portal>
    </Dialog.Root>
  );
}

// ---------------------------------------------------------------- toast

const useToastState = create<{ text?: string; n: number }>(() => ({ n: 0 }));

export function toast(text: string) {
  useToastState.setState((s) => ({ text, n: s.n + 1 }));
}

export function ToastHost() {
  const { text, n } = useToastState();
  useEffect(() => {
    if (!text) return;
    const t = setTimeout(() => useToastState.setState({ text: undefined }), 3500);
    return () => clearTimeout(t);
  }, [text, n]);
  return text ? (
    <div className="toast" role="status" key={n}>
      {text}
    </div>
  ) : null;
}

// ---------------------------------------------------------------- unsaved

/** Whether the open editor has unsaved changes; the nav asks before leaving. */
export const useUnsaved = create<{ dirty: boolean }>(() => ({ dirty: false }));

export async function confirmDiscard(): Promise<boolean> {
  if (!useUnsaved.getState().dirty) return true;
  const ok = await confirm('Bỏ thay đổi chưa lưu?', { ok: 'Bỏ thay đổi', danger: true });
  if (ok) useUnsaved.setState({ dirty: false });
  return ok;
}
