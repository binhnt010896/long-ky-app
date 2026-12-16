import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';

const cfg = JSON.parse(readFileSync(join(__dirname, '../firebase.json'), 'utf8')) as {
  hosting: { target: string; public: string; redirects: Array<{ regex: string; destination: string }> };
};

/** Mirrors Firebase Hosting's regex redirect (`:1` = first capture group). */
function redirect(path: string): string | null {
  for (const r of cfg.hosting.redirects) {
    const m = new RegExp(r.regex).exec(path);
    if (m) return r.destination.replace(/:(\d)/g, (_, i: string) => m[Number(i)] ?? '');
  }
  return null;
}

describe('firebase.json', () => {
  it('deploys the static export to the same hosting target (same origin = same Worker CORS)', () => {
    expect(cfg.hosting.target).toBe('long-ky-admin');
    expect(cfg.hosting.public).toBe('out');
  });

  it('old /eras/<slug> links land on the era editor; the list page is untouched', () => {
    expect(redirect('/eras/au-lac')).toBe('/era/?slug=au-lac');
    expect(redirect('/eras/hai-ba-trung/')).toBe('/era/?slug=hai-ba-trung');
    expect(redirect('/eras/')).toBeNull();
    expect(redirect('/eras')).toBeNull();
    expect(redirect('/era/')).toBeNull();
    expect(redirect('/eras/a/b')).toBeNull();
  });

  it("never redirects the export's own files under /eras/ (slugs have no dots)", () => {
    // The router fetches /eras/index.txt (the page's RSC payload) when you
    // open Content; redirecting it sent the app to /era/?slug=index.txt.
    expect(redirect('/eras/index.txt')).toBeNull();
    expect(redirect('/eras/index.html')).toBeNull();
    expect(redirect('/eras/index.txt?_rsc=abc')).toBeNull();
  });
});
