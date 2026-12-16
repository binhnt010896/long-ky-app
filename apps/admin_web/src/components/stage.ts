import type { Draft } from '@/lib/content/draft';
import { useDraftStore } from '@/state/draft-store';

import { toast, toastError } from './ui';

export const STAGED = 'Staged. Commit it from Publish when you’re ready.';

/** Applies a draft operation; toasts the refusal (if any). True on success. */
export function stage(op: (d: Draft) => Draft, success: string | null = STAGED): boolean {
  const refused = useDraftStore.getState().apply(op);
  if (refused) {
    toastError(refused);
    return false;
  }
  if (success) toast(success);
  return true;
}
