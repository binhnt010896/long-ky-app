import type { Json, Obj } from './schema';

export type Path = (string | number)[];

/** The value at [path], or undefined. */
export function getIn(root: Json | undefined, path: Path): Json | undefined {
  let v: Json | undefined = root;
  for (const k of path) {
    if (v === null || typeof v !== 'object') return undefined;
    v = (v as Record<string | number, Json>)[k];
  }
  return v;
}

/**
 * A copy of [root] with [path] set to [value]; `undefined` removes an object
 * key. Only the objects along the path are copied.
 */
export function setIn<T extends Json>(root: T, path: Path, value: Json | undefined): T {
  if (path.length === 0) return value as T;
  const [k, ...rest] = path;
  const node = root as unknown as Record<string | number, Json> | Json[];
  const child = (node as Record<string | number, Json>)[k!] as Json;
  const next = rest.length === 0 ? value : setIn(child ?? (typeof rest[0] === 'number' ? [] : {}), rest, value);
  if (Array.isArray(node)) {
    const copy = [...node];
    copy[k as number] = next as Json;
    return copy as unknown as T;
  }
  const copy: Obj = { ...(node as Obj) };
  if (next === undefined) delete copy[k as string];
  else copy[k as string] = next;
  return copy as unknown as T;
}

export const clone = <T>(v: T): T => structuredClone(v);
