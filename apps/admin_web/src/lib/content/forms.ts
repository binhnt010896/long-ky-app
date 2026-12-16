/**
 * What each guided form writes, as pure functions over the decoded object
 * (mutating the fresh copy the draft operation hands them). Untouched forms
 * must write nothing — proven over the whole corpus in forms.test.ts.
 */
import { locValue } from './edit';
import { asObject, localized, type JsonObject, type Localized } from './types';

const hasText = (l: Localized) => l.vi !== '' || l.en !== '';

/** Writes a `{vi, en}` field — skipping an empty one the file never had. */
export function setLoc(o: JsonObject, key: string, value: Localized): void {
  if (!hasText(value) && !(key in o)) return;
  o[key] = locValue(o[key], value);
}

/** Like setLoc, but an emptied field is removed (optional fields: epithet, bio). */
export function setOptionalLoc(o: JsonObject, key: string, value: Localized): void {
  if (hasText(value)) o[key] = locValue(o[key], value);
  else delete o[key];
}

export interface PeriodForm {
  title: Localized;
  kicker: Localized;
  subtitle: Localized;
  /** null = the year range wasn't touched (left exactly as it is). */
  yearRange: { display: Localized; startYear: number; endYear: number } | null;
  accent: string;
}

export const periodForm = (p: JsonObject): PeriodForm => ({
  title: localized(p, 'title'),
  kicker: localized(p, 'kicker'),
  subtitle: localized(p, 'subtitle'),
  yearRange: null,
  accent: typeof p.accent === 'string' ? p.accent : '#5f8f74',
});

export function applyPeriodForm(p: JsonObject, f: PeriodForm): JsonObject {
  setLoc(p, 'title', f.title);
  setLoc(p, 'kicker', f.kicker);
  setLoc(p, 'subtitle', f.subtitle);
  if (f.yearRange) {
    const yr = asObject(p.yearRange);
    p.yearRange = { ...yr, display: locValue(yr.display, f.yearRange.display), startYear: f.yearRange.startYear, endYear: f.yearRange.endYear };
  }
  if (f.accent !== p.accent && !(p.accent === undefined && f.accent === '#5f8f74')) p.accent = f.accent;
  return p;
}

export interface EraTextForm {
  draft: boolean;
  title: Localized;
  kicker: Localized;
  subtitle: Localized;
  overview: Localized;
}

export const eraTextForm = (e: JsonObject): EraTextForm => ({
  draft: e.draft === true,
  title: localized(e, 'title'),
  kicker: localized(e, 'kicker'),
  subtitle: localized(e, 'subtitle'),
  overview: localized(e, 'overview'),
});

export function applyEraText(e: JsonObject, f: EraTextForm): JsonObject {
  setLoc(e, 'title', f.title);
  setLoc(e, 'kicker', f.kicker);
  setLoc(e, 'subtitle', f.subtitle);
  setLoc(e, 'overview', f.overview);
  if (f.draft) e.draft = true;
  else delete e.draft;
  return e;
}

export interface PersonForm {
  name: Localized;
  epithet: Localized;
  bio: Localized;
}

export const personForm = (p: JsonObject): PersonForm => ({
  name: localized(p, 'name'),
  epithet: localized(p, 'epithet'),
  bio: localized(p, 'bio'),
});

export function applyPersonForm(p: JsonObject, f: PersonForm): JsonObject {
  setLoc(p, 'name', f.name);
  setOptionalLoc(p, 'epithet', f.epithet);
  setOptionalLoc(p, 'bio', f.bio);
  return p;
}
