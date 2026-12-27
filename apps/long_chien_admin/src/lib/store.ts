'use client';

import { create } from 'zustand';

import { cms, CmsError } from './cms';
import { CONTENT_DIR, CONTENT_FILES } from './config';
import { engine, type Issue, type SimResult } from './engine';
import type { Ctx, Json, Meta } from './schema';

export type { Issue, SimResult };

export const isAbout = (i: Issue, file: string, id?: Json) => i.where === file || (id != null && i.where === `${file}/${id}`);

const pathOf = (name: string) => `${CONTENT_DIR}/${name}.json`;

interface State extends Ctx {
  issues: Issue[];
  /** main's head when the content was loaded: the base of the next commit. */
  baseSha?: string;
  /** Signed-in email; undefined while Firebase is still checking. */
  user?: string | null;
  loaded: boolean;
  loadError?: string;
  load: () => Promise<void>;
  /** Issues if unsaved [drafts] (file name → JSON) replaced the saved files. */
  check: (drafts: Record<string, Json>) => Promise<Issue[]>;
  /**
   * Checks [json] as file [name] and commits it to main in the canonical
   * layout. Commits nothing if it has errors, or if main moved since the
   * content was loaded (`stale`: reload, then redo the change).
   */
  save: (name: string, json: Json, message: string) => Promise<{ ok: boolean; issues: Issue[]; stale?: boolean }>;
  simulate: (stage: string, drafts: Record<string, Json>, gearLevel?: number) => Promise<SimResult>;
}

const emptyMeta: Meta = { tiers: [], classes: [], binhChung: [], gearSlots: [], damageTypes: [], fields: [], statuses: [], stagesPerChapter: 20 };

export const useStore = create<State>((set, get) => ({
  files: {},
  meta: emptyMeta,
  issues: [],
  loaded: false,

  load: async () => {
    set({ loaded: false, loadError: undefined });
    try {
      const head = await cms.content();
      const files: Record<string, Json> = {};
      for (const name of CONTENT_FILES) {
        const text = head.files[pathOf(name)];
        if (text != null) files[name] = JSON.parse(text) as Json;
      }
      const r = await engine.load(files);
      if (r.status !== 200) throw new Error(r.body.error ?? `engine ${r.status}`);
      set({ files, issues: r.body.issues, meta: r.body.meta, baseSha: head.sha, loaded: true });
    } catch (e) {
      set({ loadError: e instanceof Error ? e.message : String(e), loaded: true });
    }
  },

  check: async (drafts) => (await engine.check(get().files, drafts)).body.issues ?? [],

  save: async (name, json, message) => {
    const { files, baseSha, user } = get();
    const r = await engine.save(files, name, json);
    if (r.status !== 200) {
      return { ok: false, issues: r.body.issues ?? [{ where: name, message: r.body.error ?? `HTTP ${r.status}`, error: true }] };
    }
    // Nothing changed once written canonically: no empty commit.
    if (JSON.stringify(r.body.file) === JSON.stringify(files[name])) return { ok: true, issues: r.body.issues };
    try {
      const { sha } = await cms.commit(baseSha!, { [pathOf(name)]: r.body.text }, `${message}\n\nSaved in the Long Chiến admin by ${user ?? 'unknown'}.`);
      set((s) => ({ files: { ...s.files, [name]: r.body.file }, issues: r.body.issues, baseSha: sha }));
      return { ok: true, issues: r.body.issues };
    } catch (e) {
      const stale = e instanceof CmsError && e.status === 409;
      const text = stale ? 'Nội dung trên GitHub vừa thay đổi. Tải lại trang rồi làm lại thay đổi này.' : `Không lưu được lên GitHub: ${e instanceof Error ? e.message : e}`;
      return { ok: false, stale, issues: [{ where: name, message: text, error: true }] };
    }
  },

  simulate: async (stage, drafts, gearLevel) => {
    const r = await engine.simulate(get().files, { stage, runs: 300, gearLevel, files: drafts });
    if (r.status !== 200) {
      const errors = (r.body.issues ?? []).filter((i) => i.error).map((i) => i.message);
      throw new Error(errors.length ? errors.join('; ') : (r.body.error ?? `HTTP ${r.status}`));
    }
    return r.body;
  },
}));
