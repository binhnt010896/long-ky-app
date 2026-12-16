import { describe, expect, it } from 'vitest';

import { getIn, setIn } from './json';
import type { Obj } from './schema';

describe('setIn', () => {
  const root: Obj = { a: { b: [1, { c: 2 }] }, keep: { x: 1 } };

  it('sets a nested value and copies only the path', () => {
    const next = setIn(root, ['a', 'b', 1, 'c'], 3);
    expect(getIn(next, ['a', 'b', 1, 'c'])).toBe(3);
    expect(getIn(root, ['a', 'b', 1, 'c'])).toBe(2);
    expect(next.keep).toBe(root.keep);
  });

  it('removes a key when the value is undefined', () => {
    const next = setIn(root, ['keep', 'x'], undefined);
    expect(next.keep).toEqual({});
  });

  it('creates missing objects on the way', () => {
    expect(setIn({} as Obj, ['skill', 'name'], 'Chiêu')).toEqual({ skill: { name: 'Chiêu' } });
  });
});
