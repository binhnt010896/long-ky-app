'use client';

/**
 * The battle_engine content calls, compiled to JavaScript
 * (packages/battle_engine/web/long_chien_engine.dart → public/engine). Every
 * rule, the canonical file layout and the simulator come from there.
 */
import type { Json, Meta } from './schema';

export interface Issue {
  /** `collection/id`, e.g. `stages/tran-nguyen-05`. */
  where: string;
  message: string;
  error: boolean;
}

export interface SimResult {
  runs: number;
  wins: number;
  winRate: number;
  outOfRoundsRate: number;
  roundsPerWin: number;
}

type Files = Record<string, Json>;
type Answer<T> = { status: number; body: T & { error?: string; issues?: Issue[] } };

interface RawEngine {
  load(files: string): string;
  check(files: string, drafts: string): string;
  save(files: string, name: string, file: string): string;
  simulate(files: string, request: string): string;
}

declare global {
  // Set by long-chien-engine.js.
  var longChienEngine: RawEngine | undefined;
}

let loading: Promise<RawEngine> | null = null;

function raw(): Promise<RawEngine> {
  loading ??= new Promise((resolve, reject) => {
    if (globalThis.longChienEngine) return resolve(globalThis.longChienEngine);
    const s = document.createElement('script');
    s.src = '/engine/long-chien-engine.js';
    s.onload = () => (globalThis.longChienEngine ? resolve(globalThis.longChienEngine) : reject(new Error('engine did not start')));
    s.onerror = () => {
      loading = null;
      reject(new Error('could not load /engine/long-chien-engine.js'));
    };
    document.head.appendChild(s);
  });
  return loading;
}

const call = <T>(json: string) => JSON.parse(json) as Answer<T>;
const str = JSON.stringify;

export const engine = {
  async load(files: Files) {
    return call<{ files: Files; issues: Issue[]; meta: Meta }>((await raw()).load(str(files)));
  },
  async check(files: Files, drafts: Files) {
    return call<{ issues: Issue[] }>((await raw()).check(str(files), str(drafts)));
  },
  /** 200 with the canonical JSON and its file text, or 422 with the issues. */
  async save(files: Files, name: string, file: Json) {
    return call<{ file: Json; text: string; issues: Issue[] }>((await raw()).save(str(files), name, str(file)));
  },
  async simulate(files: Files, request: { stage: string; runs?: number; gearLevel?: number; files?: Files }) {
    // Yield first so the "running" state paints before the battles block.
    await new Promise((r) => setTimeout(r, 0));
    return call<SimResult>((await raw()).simulate(str(files), str(request)));
  },
};
