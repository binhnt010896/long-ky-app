import { del, get, set } from 'idb-keyval';

import { pendingChanges, type Draft } from '@/lib/content/draft';

/** A staged-but-uncommitted draft, saved so an accidental reload loses nothing. */
export interface SavedDraft {
  uid: string;
  baseSha: string;
  pendingChanges: Record<string, string | null>;
  savedAt: number;
}

const key = (uid: string) => `cms.draft.${uid}`;
let timer: ReturnType<typeof setTimeout> | null = null;
let pending: { uid: string; draft: Draft } | null = null;

export const SAVE_DEBOUNCE_MS = 500;

/** Debounced save; an empty diff clears the saved copy instead. */
export function saveDraftSoon(uid: string, draft: Draft): void {
  pending = { uid, draft };
  if (timer) clearTimeout(timer);
  timer = setTimeout(() => void flushDraftSave(), SAVE_DEBOUNCE_MS);
}

export async function flushDraftSave(): Promise<void> {
  if (timer) clearTimeout(timer);
  timer = null;
  const p = pending;
  pending = null;
  if (!p) return;
  const changes = pendingChanges(p.draft);
  try {
    if (Object.keys(changes).length === 0) await del(key(p.uid));
    else await set(key(p.uid), { uid: p.uid, baseSha: p.draft.baseSha, pendingChanges: changes, savedAt: Date.now() } satisfies SavedDraft);
  } catch {
    // Private windows / blocked storage: the beforeunload prompt still guards.
  }
}

export async function loadSavedDraft(uid: string): Promise<SavedDraft | null> {
  try {
    const saved = (await get<SavedDraft>(key(uid))) ?? null;
    return saved && saved.uid === uid ? saved : null;
  } catch {
    return null;
  }
}

export async function clearSavedDraft(uid: string): Promise<void> {
  if (pending?.uid === uid) {
    pending = null;
    if (timer) clearTimeout(timer);
    timer = null;
  }
  try {
    await del(key(uid));
  } catch {
    // ignore
  }
}

/** The pending files as a downloadable JSON blob (when main moved). */
export function savedDraftBlob(saved: SavedDraft): Blob {
  return new Blob([JSON.stringify(saved, null, 2)], { type: 'application/json' });
}
