import { describe, expect, it } from 'vitest';

import { realContentFiles } from '../../../test/content';
import * as D from './draft';
import { EVENT_FORM_KEYS, keepShape, locValue, mergeManaged, setOrDelete, yearValue } from './edit';
import { parseJson } from './json';
import type { JsonObject } from './types';

describe('minimal-change form writes (B11)', () => {
  it('locValue keeps the original shape', () => {
    expect(locValue({ vi: 'a' }, { vi: 'b', en: '' })).toEqual({ vi: 'b' });
    expect(locValue({ vi: 'a', en: 'x' }, { vi: 'a', en: '' })).toEqual({ vi: 'a', en: '' });
    expect(locValue(undefined, { vi: 'v', en: 'e' })).toEqual({ vi: 'v', en: 'e' });
    expect(Object.keys(locValue({ en: 'x', vi: 'y' }, { vi: 'y2', en: 'x2' }))).toEqual(['en', 'vi']);
  });

  it('yearValue adds approximate only when true or already present', () => {
    expect(yearValue({ display: { vi: '938' }, value: 938 }, { display: { vi: '938', en: '' }, value: 938, approximate: false })).toEqual({ display: { vi: '938' }, value: 938 });
    expect(yearValue({ display: { vi: '938' }, value: 938, approximate: false }, { display: { vi: '938', en: '' }, value: 938, approximate: false })).toHaveProperty('approximate', false);
    expect(yearValue(undefined, { display: { vi: 'x', en: '' }, value: null, approximate: true })).toEqual({ display: { vi: 'x' }, value: null, approximate: true });
  });

  it('setOrDelete / mergeManaged keep key positions and unknown fields', () => {
    const o: JsonObject = { id: 'x', a: 1, b: 2 };
    setOrDelete(o, 'a', 5);
    setOrDelete(o, 'b', undefined);
    expect(o).toEqual({ id: 'x', a: 5 });
    const merged = mergeManaged({ id: 'e', slug: 'e', kind: 'legend', extra: true, body: { vi: 'b' } }, { kind: 'historical', title: { vi: 't' } }, EVENT_FORM_KEYS);
    expect(merged).toEqual({ id: 'e', slug: 'e', kind: 'historical', extra: true, title: { vi: 't' } });
    expect(Object.keys(merged).slice(0, 3)).toEqual(['id', 'slug', 'kind']);
  });

  it('keepShape keeps the original key order, drops removed keys, appends new ones', () => {
    const orig = { work: 'W', section: { vi: 's', en: 'S' }, author: 'A' };
    const next = { work: 'W2', author: 'A', section: { en: 'S', vi: 's2' }, extra: 1 };
    const out = keepShape(orig, next);
    expect(Object.keys(out)).toEqual(['work', 'section', 'author', 'extra']);
    expect(Object.keys(out.section as object)).toEqual(['vi', 'en']);
    expect(out).toEqual({ work: 'W2', section: { vi: 's2', en: 'S' }, author: 'A', extra: 1 });
    expect(keepShape({ a: 1, b: 2 }, { a: 1 })).toEqual({ a: 1 });
    expect(keepShape(undefined, { a: 1 })).toEqual({ a: 1 });
  });

  it('re-saving a real event unchanged through the form logic changes nothing', () => {
    const d0 = D.draftFromLoad('s', realContentFiles());
    const e = D.events(d0)[0]!;
    // What the event sheet writes for an untouched form:
    const form: JsonObject = {};
    for (const k of EVENT_FORM_KEYS) if (k in e) form[k] = e[k];
    const d = D.updateEvent(d0, e.id as string, (x) => mergeManaged(x, form, EVENT_FORM_KEYS));
    expect(D.pendingChanges(d)).toEqual({});
  });

  it('new registry entries put id and slug first', () => {
    const d = D.addStandaloneEvent(D.draftFromLoad('s', { 'content/events.json': '{"events":[]}' }), 'x', { kind: 'legend', id: 'ignored' });
    const list = (parseJson(d.files['content/events.json']!) as { events: JsonObject[] }).events;
    expect(Object.keys(list[0]!)).toEqual(['id', 'slug', 'kind']);
    expect(list[0]!.id).toBe('x');
  });
});
