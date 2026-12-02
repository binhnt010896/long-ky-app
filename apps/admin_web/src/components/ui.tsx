'use client';

import * as RDialog from '@radix-ui/react-dialog';
import * as RToast from '@radix-ui/react-toast';
import * as RTooltip from '@radix-ui/react-tooltip';
import { X } from '@phosphor-icons/react';
import { useState, type ButtonHTMLAttributes, type ReactNode } from 'react';
import { create } from 'zustand';

// ---------- buttons ----------

type BtnVariant = 'default' | 'primary' | 'danger' | 'ghost';

export function Button({
  variant = 'default',
  size,
  loading,
  children,
  className = '',
  disabled,
  ...rest
}: ButtonHTMLAttributes<HTMLButtonElement> & { variant?: BtnVariant; size?: 'sm'; loading?: boolean }) {
  const cls = ['btn', variant !== 'default' && `btn-${variant}`, size === 'sm' && 'btn-sm', className].filter(Boolean).join(' ');
  return (
    <button
      type="button"
      className={cls}
      disabled={disabled || loading}
      data-state={loading ? 'loading' : undefined}
      aria-busy={loading || undefined}
      {...rest}
    >
      {loading && <span className="spinner" aria-hidden />}
      {children}
    </button>
  );
}

/** Icon-only button: always labelled; the label doubles as its tooltip. */
export function IconButton({
  label,
  tone,
  children,
  ...rest
}: ButtonHTMLAttributes<HTMLButtonElement> & { label: string; tone?: 'danger' }) {
  return (
    <Tip label={label}>
      <button type="button" className="icon-btn" aria-label={label} data-tone={tone} {...rest}>
        {children}
      </button>
    </Tip>
  );
}

export function Tip({ label, children }: { label: string; children: ReactNode }) {
  return (
    <RTooltip.Root delayDuration={700}>
      <RTooltip.Trigger asChild>{children}</RTooltip.Trigger>
      <RTooltip.Portal>
        <RTooltip.Content className="tooltip" sideOffset={6}>
          {label}
        </RTooltip.Content>
      </RTooltip.Portal>
    </RTooltip.Root>
  );
}

export const TooltipProvider = RTooltip.Provider;

export function Spinner({ label = 'Loading' }: { label?: string }) {
  return (
    <span role="status" className="row muted small">
      <span className="spinner" aria-hidden /> {label}…
    </span>
  );
}

export function Chip({ tone, children, title }: { tone?: 'accent' | 'danger' | 'ok' | 'info'; children: ReactNode; title?: string }) {
  return (
    <span className="chip" data-tone={tone} title={title}>
      {children}
    </span>
  );
}

// ---------- dialogs ----------

export function Dialog({
  open,
  onOpenChange,
  title,
  description,
  children,
  footer,
  size,
  variant = 'dialog',
}: {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  title: ReactNode;
  description?: ReactNode;
  children?: ReactNode;
  footer?: ReactNode;
  size?: 'lg';
  variant?: 'dialog' | 'sheet';
}) {
  return (
    <RDialog.Root open={open} onOpenChange={onOpenChange}>
      <RDialog.Portal>
        <RDialog.Overlay className="scrim" />
        <RDialog.Content className={variant} data-size={size} aria-describedby={description ? undefined : undefined}>
          <div className="dialog-head">
            <RDialog.Title asChild>
              <h2>{title}</h2>
            </RDialog.Title>
            <RDialog.Close asChild>
              <button type="button" className="icon-btn" aria-label="Close">
                <X size={18} />
              </button>
            </RDialog.Close>
          </div>
          {description ? (
            <RDialog.Description className="muted small" style={{ padding: '0 var(--space-5) var(--space-3)' }}>
              {description}
            </RDialog.Description>
          ) : (
            <RDialog.Description className="visually-hidden">{typeof title === 'string' ? title : 'Dialog'}</RDialog.Description>
          )}
          <div className="dialog-body">{children}</div>
          {footer && <div className="dialog-foot">{footer}</div>}
        </RDialog.Content>
      </RDialog.Portal>
    </RDialog.Root>
  );
}

/** Confirm a destructive step. With [typeToConfirm], the button stays
 * disabled until the exact text is typed. */
export function ConfirmDialog({
  open,
  onOpenChange,
  title,
  children,
  confirmLabel = 'Delete',
  danger = true,
  typeToConfirm,
  onConfirm,
}: {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  title: string;
  children?: ReactNode;
  confirmLabel?: string;
  danger?: boolean;
  typeToConfirm?: string;
  onConfirm: () => void;
}) {
  const [typed, setTyped] = useState('');
  const ok = typeToConfirm === undefined || typed.trim() === typeToConfirm;
  const close = (o: boolean) => {
    if (!o) setTyped('');
    onOpenChange(o);
  };
  return (
    <Dialog
      open={open}
      onOpenChange={close}
      title={title}
      footer={
        <>
          <Button onClick={() => close(false)}>Cancel</Button>
          <Button
            variant={danger ? 'danger' : 'primary'}
            disabled={!ok}
            onClick={() => {
              onConfirm();
              close(false);
            }}
          >
            {confirmLabel}
          </Button>
        </>
      }
    >
      {children}
      {typeToConfirm !== undefined && (
        <div className="field">
          <label htmlFor="type-to-confirm">
            Type <code>{typeToConfirm}</code> to confirm
          </label>
          <input
            id="type-to-confirm"
            className="input input-mono"
            autoComplete="off"
            placeholder={typeToConfirm}
            value={typed}
            onChange={(e) => setTyped(e.target.value)}
          />
        </div>
      )}
    </Dialog>
  );
}

/** A blocking message with a single OK. */
export function AlertDialog({ open, onOpenChange, title, children }: { open: boolean; onOpenChange: (o: boolean) => void; title: string; children: ReactNode }) {
  return (
    <Dialog open={open} onOpenChange={onOpenChange} title={title} footer={<Button variant="primary" onClick={() => onOpenChange(false)}>OK</Button>}>
      {children}
    </Dialog>
  );
}

// ---------- toasts ----------

interface ToastItem {
  id: number;
  message: string;
  tone?: 'danger';
}

export const useToasts = create<{ items: ToastItem[]; push: (message: string, tone?: 'danger') => void; dismiss: (id: number) => void }>((set, get) => ({
  items: [],
  push(message, tone) {
    set({ items: [...get().items, { id: Date.now() + Math.random(), message, tone }] });
  },
  dismiss(id) {
    set({ items: get().items.filter((t) => t.id !== id) });
  },
}));

export const toast = (message: string) => useToasts.getState().push(message);
export const toastError = (message: string) => useToasts.getState().push(message, 'danger');

export function Toaster() {
  const { items, dismiss } = useToasts();
  return (
    <RToast.Provider swipeDirection="right" duration={5000}>
      {items.map((t) => (
        <RToast.Root key={t.id} className="toast" data-tone={t.tone} onOpenChange={(o) => !o && dismiss(t.id)}>
          <RToast.Description className="wrap-any" style={{ flex: 1 }}>
            {t.message}
          </RToast.Description>
          <RToast.Close className="icon-btn" aria-label="Dismiss" style={{ color: 'inherit', width: 24, height: 24 }}>
            <X size={14} />
          </RToast.Close>
        </RToast.Root>
      ))}
      <RToast.Viewport className="toast-viewport" />
    </RToast.Provider>
  );
}

// ---------- states ----------

export function LoadError({ error, onRetry }: { error: string; onRetry: () => void }) {
  return (
    <div className="empty stack" style={{ alignItems: 'center' }} role="alert">
      <p>
        <strong>The content didn’t load.</strong>
      </p>
      <p className="small wrap-any">{error}</p>
      <Button variant="primary" onClick={onRetry}>
        Retry
      </Button>
    </div>
  );
}

export function Empty({ children }: { children: ReactNode }) {
  return <div className="empty">{children}</div>;
}
