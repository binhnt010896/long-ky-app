import { readdirSync, readFileSync } from 'node:fs';
import { join, relative } from 'node:path';

export const CONTENT_ROOT = join(__dirname, '../../../content');

function walk(dir: string): string[] {
  return readdirSync(dir, { withFileTypes: true }).flatMap((e) => {
    const p = join(dir, e.name);
    if (e.isDirectory()) return walk(p);
    return e.isFile() && e.name.endsWith('.json') ? [p] : [];
  });
}

let cache: Record<string, string> | null = null;

/** Every `content/**\/*.json` in the repo, keyed like `GET /content` does. */
export function realContentFiles(): Record<string, string> {
  if (!cache) {
    cache = {};
    for (const f of walk(CONTENT_ROOT)) {
      cache[`content/${relative(CONTENT_ROOT, f)}`] = readFileSync(f, 'utf8');
    }
  }
  return { ...cache };
}

export const readContent = (rel: string) => readFileSync(join(CONTENT_ROOT, rel), 'utf8');
