import { create } from 'zustand';

/** Forms with unstaged edits register here; in-app navigation asks first. */
interface UnsavedState {
  dirty: Record<string, boolean>;
  setDirty: (id: string, dirty: boolean) => void;
  anyDirty: () => boolean;
}

export const useUnsaved = create<UnsavedState>((set, get) => ({
  dirty: {},
  setDirty(id, dirty) {
    if (Boolean(get().dirty[id]) === dirty) return;
    const next = { ...get().dirty };
    if (dirty) next[id] = true;
    else delete next[id];
    set({ dirty: next });
  },
  anyDirty: () => Object.keys(get().dirty).length > 0,
}));

export const LEAVE_PROMPT = 'You have edits that aren’t staged yet. Leave and discard them?';

/** Asks before discarding unstaged form edits. True = OK to proceed. */
export function confirmDiscardUnstaged(): boolean {
  if (!useUnsaved.getState().anyDirty()) return true;
  const ok = window.confirm(LEAVE_PROMPT);
  if (ok) useUnsaved.setState({ dirty: {} });
  return ok;
}
