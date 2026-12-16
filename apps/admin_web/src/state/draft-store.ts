import { create } from 'zustand';

import { CommitConflictError } from '@/lib/api/cms-api-client';
import * as D from '@/lib/content/draft';

import { clearSavedDraft, saveDraftSoon } from './draft-persistence';
import { getApi } from './services';

type Status = 'idle' | 'loading' | 'ready' | 'error';

export interface DraftState {
  status: Status;
  draft: D.Draft | null;
  error: string | null;
  /** Firebase uid the draft belongs to (scopes the saved copy). */
  owner: string | null;
  load: (owner: string) => Promise<void>;
  reload: () => Promise<void>;
  /** Applies a pure draft operation. Returns the rule message when a content
   * rule refuses it (nothing changes), or null on success. */
  apply: (op: (d: D.Draft) => D.Draft) => string | null;
  replace: (d: D.Draft) => void;
  commit: (message: string) => Promise<void>;
  reset: () => void;
}

const errorText = (e: unknown) => (e instanceof Error ? e.message : String(e));

export const useDraftStore = create<DraftState>((set, get) => ({
  status: 'idle',
  draft: null,
  error: null,
  owner: null,

  async load(owner) {
    set({ status: 'loading', error: null, owner });
    try {
      const { sha, files } = await getApi().getContent();
      set({ status: 'ready', draft: D.draftFromLoad(sha, files) });
    } catch (e) {
      set({ status: 'error', error: errorText(e) });
    }
  },

  async reload() {
    const owner = get().owner;
    if (owner) {
      await clearSavedDraft(owner);
      await get().load(owner);
    }
  },

  apply(op) {
    const current = get().draft;
    if (!current) return 'The content hasn’t loaded yet.';
    try {
      const next = op(current);
      if (next !== current) {
        set({ draft: next });
        const owner = get().owner;
        if (owner) saveDraftSoon(owner, next);
      }
      return null;
    } catch (e) {
      if (e instanceof D.DraftRuleError || e instanceof SyntaxError) return e.message;
      throw e;
    }
  },

  replace(d) {
    set({ draft: d });
    const owner = get().owner;
    if (owner) saveDraftSoon(owner, d);
  },

  /** One atomic commit of every pending edit; throws CommitConflictError on 409. */
  async commit(message) {
    const current = get().draft;
    if (!current || !D.isDirty(current)) return;
    const sha = await getApi().commit({ baseSha: current.baseSha, files: D.pendingChanges(current), message });
    // Edits made while the request was in flight would be lost by settling
    // the old snapshot; settle the snapshot we sent and re-apply the rest.
    const latest = get().draft!;
    const settledDraft = D.settled(current, sha);
    const after = latest === current ? settledDraft : D.withPendingChanges(settledDraft, diffSince(current, latest));
    set({ draft: after });
    const owner = get().owner;
    if (owner) {
      if (D.isDirty(after)) saveDraftSoon(owner, after);
      else await clearSavedDraft(owner);
    }
  },

  reset() {
    set({ status: 'idle', draft: null, error: null, owner: null });
  },
}));

/** Files that changed between two draft snapshots. */
function diffSince(a: D.Draft, b: D.Draft): Record<string, string | null> {
  const out: Record<string, string | null> = {};
  for (const [p, t] of Object.entries(b.files)) if (a.files[p] !== t) out[p] = t;
  for (const p of Object.keys(a.files)) if (!(p in b.files)) out[p] = null;
  return out;
}

export { CommitConflictError };

/** The loaded draft (throws if called before it loads — pages gate on status). */
export function useDraft(): D.Draft {
  const d = useDraftStore((s) => s.draft);
  if (!d) throw new Error('useDraft() before the draft loaded');
  return d;
}
