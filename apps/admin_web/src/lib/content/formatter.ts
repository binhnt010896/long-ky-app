import { parseJson, stringifyJson } from './json';

/**
 * Canonical layout for everything under `content/` — the TS twin of
 * `packages/core_domain/.../content_formatter.dart`: 2-space indent, keys in
 * insertion order, one trailing newline, integral doubles kept as `N.0`.
 * Parity with Dart is enforced by the corpus round-trip test and CI.
 */
export function formatContent(decoded: unknown): string {
  return `${stringifyJson(decoded)}\n`;
}

/** Parses and re-serialises. Throws `JsonParseError` on invalid JSON. */
export function reformatContent(source: string): string {
  return formatContent(parseJson(source));
}

export function isCanonical(source: string): boolean {
  try {
    return source === reformatContent(source);
  } catch {
    return false;
  }
}
