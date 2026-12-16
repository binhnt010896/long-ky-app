'use client';

import { create } from 'zustand';

import type { Ctx, Json, Meta } from './schema';

/** A content problem, as the engine's checks report it. */
export interface Issue {
  /** `collection/id`, e.g. `stages/tran-nguyen-05`. */
  where: string;
  message: string;
  error: boolean;
}

export const isAbout = (i: Issue, file: string, id?: Json) => i.where === file || (id != null && i.where === `${file}/${id}`);

export interface SimResult {
  runs: number;
  wins: number;
  winRate: number;
  outOfRoundsRate: number;
  roundsPerWin: number;
}

interface State extends Ctx {
  issues: Issue[];
  loaded: boolean;
  loadError?: string;
  load: () => Promise<void>;
  /** Issues if unsaved [drafts] (file name → JSON) replaced the saved files. */
  check: (drafts: Record<string, Json>) => Promise<Issue[]>;
  /** Replaces file [name]; saves nothing if the result has errors. */
  save: (name: string, json: Json) => Promise<{ ok: boolean; issues: Issue[] }>;
  simulate: (stage: string, drafts: Record<string, Json>, gearLevel?: number) => Promise<SimResult>;
}

async function call<T>(path: string, init?: RequestInit): Promise<{ status: number; body: T }> {
  const r = await fetch(`/api/${path}`, { ...init, headers: { 'content-type': 'application/json' }, cache: 'no-store' });
  return { status: r.status, body: (await r.json()) as T };
}

export const useStore = create<State>((set) => ({
  files: {},
  meta: { tiers: [], classes: [], binhChung: [], gearSlots: [], damageTypes: [], statuses: [], stagesPerChapter: 20 },
  issues: [],
  loaded: false,

  load: async () => {
    try {
      const r = await call<{ files: Record<string, Json>; issues: Issue[]; meta: Meta; error?: string }>('content');
      if (r.status !== 200) throw new Error(r.body.error ?? `HTTP ${r.status}`);
      set({ files: r.body.files, issues: r.body.issues, meta: r.body.meta, loaded: true, loadError: undefined });
    } catch (e) {
      set({ loadError: String(e instanceof Error ? e.message : e), loaded: true });
    }
  },

  check: async (drafts) => (await call<{ issues: Issue[] }>('check', { method: 'POST', body: JSON.stringify(drafts) })).body.issues ?? [],

  save: async (name, json) => {
    const r = await call<{ file?: Json; issues?: Issue[]; error?: string }>(`content/${name}`, { method: 'PUT', body: JSON.stringify(json) });
    const issues = r.body.issues ?? (r.body.error ? [{ where: name, message: r.body.error, error: true }] : []);
    if (r.status !== 200) return { ok: false, issues };
    set((s) => ({ files: { ...s.files, [name]: r.body.file! }, issues }));
    return { ok: true, issues };
  },

  simulate: async (stage, drafts, gearLevel) => {
    const r = await call<SimResult & { issues?: Issue[]; error?: string }>('simulate', {
      method: 'POST',
      body: JSON.stringify({ stage, runs: 300, gearLevel, files: drafts }),
    });
    if (r.status !== 200) {
      const errors = (r.body.issues ?? []).filter((i) => i.error).map((i) => i.message);
      throw new Error(errors.length ? errors.join('; ') : (r.body.error ?? `HTTP ${r.status}`));
    }
    return r.body;
  },
}));
