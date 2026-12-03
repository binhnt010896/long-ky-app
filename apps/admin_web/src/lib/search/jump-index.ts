import * as D from '../content/draft';
import { searchKey } from '../content/slugify';
import { str, titleOf, viTitleOf } from '../content/types';
import { collectMediaRefs } from '../media/media-refs';

export interface JumpEntry {
  key: string;
  group: 'Screens' | 'Actions' | 'Eras' | 'Periods' | 'People' | 'Events' | 'Media';
  label: string;
  sub?: string;
  href: string;
  action?: 'reload';
  /** Lower-cased, diacritic-free text matched against the query. */
  haystack: string;
}

const enc = encodeURIComponent;

export function buildJumpIndex(d: D.Draft | null, opts: { isSuperadmin: boolean }): JumpEntry[] {
  const out: JumpEntry[] = [];
  const add = (e: Omit<JumpEntry, 'haystack'>) => out.push({ ...e, haystack: searchKey(`${e.label} ${e.sub ?? ''}`) });

  const screens: Array<[string, string]> = [
    ['Overview', '/'],
    ['Content (periods & eras)', '/eras/'],
    ['Events', '/events/'],
    ['People', '/people/'],
    ['Media', '/media/'],
    ['Publish', '/publish/'],
  ];
  if (opts.isSuperadmin) screens.push(['Admins', '/admins/']);
  for (const [label, href] of screens) add({ key: `screen:${href}`, group: 'Screens', label, href });
  add({ key: 'action:publish', group: 'Actions', label: 'Review & publish', href: '/publish/' });
  add({ key: 'action:reload', group: 'Actions', label: 'Reload draft from main', href: '', action: 'reload' });
  if (!d) return out;

  for (const [slug, era] of D.eras(d)) {
    add({ key: `era:${slug}`, group: 'Eras', label: `${viTitleOf(era, 'title', slug)} · ${titleOf(era, 'title', slug)}`, sub: slug, href: `/era/?slug=${enc(slug)}` });
  }
  for (const p of D.periods(d)) {
    const id = String(p.id);
    add({ key: `period:${id}`, group: 'Periods', label: `${viTitleOf(p, 'title', id)} · ${titleOf(p, 'title', id)}`, sub: id, href: `/eras/?period=${enc(id)}` });
  }
  for (const p of D.people(d)) {
    const id = String(p.id);
    add({ key: `person:${id}`, group: 'People', label: `${viTitleOf(p, 'name', id)} · ${titleOf(p, 'name', id)}`, sub: id, href: `/people/?id=${enc(id)}` });
  }
  for (const e of D.events(d)) {
    const id = String(e.id);
    const year = str((e.year as Record<string, unknown> | undefined)?.display, 'vi') ?? '';
    add({ key: `event:${id}`, group: 'Events', label: `${viTitleOf(e, 'title', id)}${year ? ` · ${year}` : ''}`, sub: id, href: `/events/?id=${enc(id)}` });
  }
  for (const path of collectMediaRefs(d).keys()) {
    add({ key: `media:${path}`, group: 'Media', label: path.split('/').pop() ?? path, sub: path, href: `/media/?focus=${enc(path)}` });
  }
  return out;
}

/** Every query word must appear (diacritics and case ignored). Empty query →
 * screens and actions only. */
export function matchJump(index: JumpEntry[], query: string, limit = 50): JumpEntry[] {
  const words = searchKey(query).split(/\s+/).filter(Boolean);
  if (!words.length) return index.filter((e) => e.group === 'Screens' || e.group === 'Actions');
  const hits = index.filter((e) => words.every((w) => e.haystack.includes(w)));
  // Screens first, then content (prefix matches ahead), media paths last.
  const rank = (e: JumpEntry) => (e.group === 'Screens' ? 0 : (e.haystack.startsWith(words[0]!) ? 1 : 2) + (e.group === 'Media' ? 2 : 0));
  return hits.sort((a, b) => rank(a) - rank(b)).slice(0, limit);
}
