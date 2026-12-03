import { create } from 'zustand';

/** Originals uploaded this session, keyed by source path — shown instead of
 * the (stale until the next publish) CDN copy wherever that path appears. */
interface Replaced {
  bytes: Uint8Array;
  url: string;
}

interface MediaSessionState {
  replaced: Record<string, Replaced>;
  markReplaced: (path: string, bytes: Uint8Array, type: string) => void;
  clear: () => void;
}

export const useMediaSession = create<MediaSessionState>((set, get) => ({
  replaced: {},
  markReplaced(path, bytes, type) {
    const old = get().replaced[path];
    if (old) URL.revokeObjectURL(old.url);
    const url = URL.createObjectURL(new Blob([bytes as BlobPart], { type }));
    set({ replaced: { ...get().replaced, [path]: { bytes, url } } });
  },
  clear() {
    for (const r of Object.values(get().replaced)) URL.revokeObjectURL(r.url);
    set({ replaced: {} });
  },
}));
