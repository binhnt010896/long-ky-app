/** A decoded JSON object. Content is schema-validated separately, so editors
 * read it through the small accessors below rather than trusting types. */
export type JsonObject = Record<string, unknown>;

export function isObject(v: unknown): v is JsonObject {
  return typeof v === 'object' && v !== null && !Array.isArray(v);
}

export function asObject(v: unknown): JsonObject {
  return isObject(v) ? v : {};
}

export function asArray(v: unknown): unknown[] {
  return Array.isArray(v) ? v : [];
}

export function objects(v: unknown): JsonObject[] {
  return asArray(v).filter(isObject);
}

export function str(o: unknown, key: string): string | undefined {
  const v = asObject(o)[key];
  return typeof v === 'string' ? v : undefined;
}

export function num(o: unknown, key: string): number | undefined {
  const v = asObject(o)[key];
  return typeof v === 'number' ? v : undefined;
}

export type Lang = 'vi' | 'en';

export interface Localized {
  vi: string;
  en: string;
}

/** `{vi, en}` field → its text in [lang], or ''. */
export function loc(o: unknown, key: string, lang: Lang): string {
  return str(asObject(o)[key], lang) ?? '';
}

export function localized(o: unknown, key: string): Localized {
  return { vi: loc(o, key, 'vi'), en: loc(o, key, 'en') };
}

/** en → vi → fallback: the label rows show. */
export function titleOf(o: unknown, key: string, fallback: string): string {
  const field = asObject(o)[key];
  return str(field, 'en') ?? str(field, 'vi') ?? fallback;
}

/** vi → fallback. */
export function viTitleOf(o: unknown, key: string, fallback: string): string {
  return str(asObject(o)[key], 'vi') ?? fallback;
}

/** An assetRef's source path: `flagship`, else `reduced`. */
export function sourceOf(assetRef: unknown): string | undefined {
  if (!isObject(assetRef)) return undefined;
  return str(assetRef, 'flagship') ?? str(assetRef, 'reduced');
}
