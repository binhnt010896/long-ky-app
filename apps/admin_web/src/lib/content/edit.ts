/**
 * Minimal-change writes for forms: a save should diff as exactly the fields
 * the admin touched. apps/admin rebuilt objects from the form, which
 * reordered keys, added empty `en` / `approximate: false` fields, and on
 * events dropped `slug` entirely (bug B11).
 */
import { shallowCopy } from './json';
import { asObject, isObject, type JsonObject, type Localized } from './types';

/** A `{vi, en}` value that keeps the original's shape: `en` is written only
 * when it has text or the original already had the key. */
export function locValue(original: unknown, v: Localized): JsonObject {
  const o = asObject(original);
  const out: JsonObject = isObject(original) ? shallowCopy(o) : {};
  out.vi = v.vi;
  if (v.en !== '' || 'en' in o) out.en = v.en;
  else delete out.en;
  return out;
}

/** Sets [key] when [value] is defined, deletes it otherwise — in place, so
 * existing keys keep their position. */
export function setOrDelete(obj: JsonObject, key: string, value: unknown): void {
  if (value === undefined) delete obj[key];
  else obj[key] = value;
}

export const EVENT_FORM_KEYS = [
  'kind',
  'year',
  'anniversary',
  'title',
  'summary',
  'body',
  'details',
  'citation',
  'pullQuote',
  'figureIds',
  'relatedEventIds',
  'hero',
] as const;

/** Writes the form-managed keys of [form] onto [existing] (a copy): present
 * keys are set in place, absent ones removed; everything else (id, slug, any
 * field the form doesn't know) is left exactly as it was. */
export function mergeManaged(existing: JsonObject, form: JsonObject, keys: readonly string[]): JsonObject {
  const out = shallowCopy(existing);
  for (const k of keys) setOrDelete(out, k, form[k]);
  return out;
}

/** An event `year` that keeps `approximate` out of the file unless true or already there. */
export function yearValue(original: unknown, y: { display: Localized; value: number | null; approximate: boolean }): JsonObject {
  const o = asObject(original);
  const out: JsonObject = isObject(original) ? shallowCopy(o) : {};
  out.display = locValue(o.display, y.display);
  out.value = y.value;
  if (y.approximate || 'approximate' in o) out.approximate = y.approximate;
  return out;
}

/** [next] written in [original]'s key order: keys that exist keep their
 * position, new keys go last, keys absent from [next] are dropped. Nested
 * plain objects are reshaped the same way. */
export function keepShape(original: unknown, next: JsonObject): JsonObject {
  if (!isObject(original)) return next;
  const out = shallowCopy(original);
  for (const k of Object.keys(out)) if (!(k in next)) delete out[k];
  for (const [k, v] of Object.entries(next)) {
    out[k] = isObject(v) && isObject(original[k]) ? keepShape(original[k], v) : v;
  }
  return out;
}

/** A citation edit that keeps every field the form doesn't show (`url`,
 * `note`, …) — apps/admin's form rebuilt it from work/author/section only and
 * silently deleted the rest on every event save (bug B12). */
export function citationValue(original: unknown, c: { work: string; author: string; section: Localized }): JsonObject {
  const o = asObject(original);
  const out: JsonObject = isObject(original) ? shallowCopy(o) : {};
  out.work = c.work;
  setOrDelete(out, 'author', c.author ? c.author : undefined);
  setOrDelete(out, 'section', c.section.vi !== '' || c.section.en !== '' ? locValue(o.section, c.section) : undefined);
  return out;
}
