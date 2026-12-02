import { CDN_AUDIO_BASE } from '../config';
import { asArray, isObject } from '../content/types';

/** One job from `content/audio/narration-jobs.json`. */
export interface NarrationClip {
  kind: string;
  slug: string;
  text: string;
  chars: number;
  hash: string;
  status: string;
  durationSecs: number | null;
}

export const isReady = (c: NarrationClip) => c.status === 'done';
export const clipUrl = (c: NarrationClip) => `${CDN_AUDIO_BASE}/${c.kind}/${c.slug}.mp3?v=${c.hash}`;

export class NarrationIndex {
  private constructor(private readonly byKey: Map<string, NarrationClip>) {}

  static readonly empty = new NarrationIndex(new Map());

  /** Tolerant: a missing or malformed file yields an empty index. */
  static fromJson(json: string | undefined | null): NarrationIndex {
    if (!json || !json.trim()) return NarrationIndex.empty;
    try {
      const jobs = asArray((JSON.parse(json) as Record<string, unknown>).jobs);
      const map = new Map<string, NarrationClip>();
      for (const j of jobs) {
        if (!isObject(j) || typeof j.id !== 'string') throw new Error('bad job');
        const slash = j.id.indexOf('/');
        const clip: NarrationClip = {
          kind: j.id.slice(0, slash),
          slug: j.id.slice(slash + 1),
          text: typeof j.text === 'string' ? j.text : '',
          chars: typeof j.chars === 'number' ? Math.trunc(j.chars) : 0,
          hash: typeof j.hash === 'string' ? j.hash : '',
          status: typeof j.status === 'string' ? j.status : 'pending',
          durationSecs: typeof j.durationSecs === 'number' ? j.durationSecs : null,
        };
        map.set(`${clip.kind}/${clip.slug}`, clip);
      }
      return new NarrationIndex(map);
    } catch {
      return NarrationIndex.empty;
    }
  }

  get size() {
    return this.byKey.size;
  }

  clipFor(kind: string, slug: string): NarrationClip | null {
    return this.byKey.get(`${kind}/${slug}`) ?? null;
  }

  readyClipFor(kind: string, slug: string): NarrationClip | null {
    const c = this.clipFor(kind, slug);
    return c && isReady(c) ? c : null;
  }
}

/** `m:ss`. */
export function formatClock(totalSeconds: number): string {
  const s = Math.max(0, Math.floor(totalSeconds));
  return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
}
