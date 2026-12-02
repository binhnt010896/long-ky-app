import * as D from '../content/draft';
import { asArray, isObject, sourceOf, str, titleOf, type JsonObject } from '../content/types';

/** One place a media path is used from. */
export interface MediaUsage {
  group: string;
  label: string;
}

export const usageLabel = (u: MediaUsage) => `${u.group} · ${u.label}`;

/** path → every place in the draft that references it: period covers; era
 * covers, scene layers (+ loop videos) and event heroes; standalone events'
 * heroes; people's portrait / avatar / full body. The Media library's index. */
export function collectMediaRefs(d: D.Draft): Map<string, MediaUsage[]> {
  const refs = new Map<string, MediaUsage[]>();
  const add = (path: string | undefined, group: string, label: string) => {
    if (!path) return;
    const list = refs.get(path) ?? [];
    list.push({ group, label });
    refs.set(path, list);
  };
  const eventTitle = (e: JsonObject) => titleOf(e, 'title', str(e, 'id') ?? '');

  for (const p of D.periods(d)) add(sourceOf(p.cover), 'Period', titleOf(p, 'title', String(p.id)));

  for (const [slug, era] of D.eras(d)) {
    const group = `Era: ${titleOf(era, 'title', slug)}`;
    add(sourceOf(era.cover), group, 'Cover');
    const layers = isObject(era.scene) ? asArray(era.scene.layers) : [];
    layers.forEach((layer, i) => {
      add(sourceOf(layer), group, `Scene layer ${i + 1}`);
      if (isObject(layer)) add(str(layer, 'video'), group, `Scene layer ${i + 1} — video`);
    });
    for (const e of D.resolvedEraEvents(d, era)) add(sourceOf(e.hero), group, `Event hero: ${eventTitle(e)}`);
  }

  for (const e of D.standaloneEvents(d)) add(sourceOf(e.hero), 'Standalone events', `Event hero: ${eventTitle(e)}`);

  for (const p of D.people(d)) {
    const group = `Person: ${titleOf(p, 'name', String(p.id))}`;
    add(sourceOf(p.portrait), group, 'Portrait');
    add(sourceOf(p.avatar), group, 'Avatar');
    add(sourceOf(p.fullBody), group, 'Full body');
  }
  return refs;
}

/** The conventional path for a new avatar / full-body image: under the first
 * era that references the person, else a top-level `people/` folder. */
export function personAssetPath(id: string, usedIn: string[], suffix: 'avatar' | 'full'): string {
  const folder = usedIn.length ? `eras/${usedIn[0]}/characters` : 'people';
  return `${folder}/${id}-${suffix}.png`;
}

/** Default hero path for a new event (in-era vs standalone convention). */
export function defaultHeroPath(id: string, eraSlug: string | null): string {
  const safe = id.trim() || 'su-kien-moi';
  return eraSlug ? `eras/${eraSlug}/events/${safe}.png` : `events/${safe}/hero.png`;
}

/** The asset ref "Hero image" creates. */
export function heroRef(id: string, path: string): JsonObject {
  return {
    id: `${id}-hero`,
    type: 'image',
    role: 'hero',
    flagship: path,
    reduced: path,
    caption: { vi: 'Minh họa · phong cách sơn mài', en: 'Illustration · lacquer style' },
  };
}
