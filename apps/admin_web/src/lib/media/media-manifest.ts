import { CDN_MEDIA_BASE } from '../config';
import { asObject, isObject, str } from '../content/types';

/** Sources are PNG/JPG or `.mp4` — the extension alone tells a video slot. */
export const isVideoPath = (path: string) => path.toLowerCase().endsWith('.mp4');

/** `content/media-manifest.json` (v2): source path → `{key, v}` of the
 * published WebP. A path with no entry has never been published. */
export class MediaManifest {
  private constructor(private readonly files: Record<string, unknown>) {}

  static fromJson(json: string | undefined): MediaManifest {
    if (!json) return new MediaManifest({});
    try {
      return new MediaManifest(asObject(asObject(JSON.parse(json)).files));
    } catch {
      return new MediaManifest({});
    }
  }

  isPublished(path: string): boolean {
    return isObject(this.files[path]);
  }

  /** CDN URL for [path] (cache-busted by `v`), or null if never published. */
  urlFor(path: string): string | null {
    const entry = this.files[path];
    const key = str(entry, 'key');
    const v = str(entry, 'v');
    if (!key || !v) return null;
    return `${CDN_MEDIA_BASE}/${key}?v=${v}`;
  }
}
