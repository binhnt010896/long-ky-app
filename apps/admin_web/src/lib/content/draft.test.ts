import { describe, expect, it } from 'vitest';

import * as D from './draft';
import { parseJson } from './json';
import type { JsonObject } from './types';
import { fixtureFiles } from '../../../test/fixtures';

// Ported from apps/admin/test/content_draft_test.dart (all 36 cases) plus the
// edges the port adds.
const start = () => {
  const files = fixtureFiles();
  files['content/streets/hcm.json'] = files['content/streets/hcm.json']!.replace('"zoom":13', '"zoom":13.0');
  return D.draftFromLoad('sha-0', files);
};
const doc = (d: D.Draft, path: string) => parseJson(d.files[path]!) as JsonObject;
const era = (d: D.Draft, slug: string) => doc(d, D.PATHS.era(slug));
const eraRefs = (d: D.Draft, slug: string) =>
  (era(d, slug).events as JsonObject[]).map((i) => i.ref as string);

function ev(id: string, opts: { related?: string[]; figures?: string[] } = {}): JsonObject {
  return {
    kind: 'historical',
    year: { display: { vi: id }, value: 1000 },
    title: { vi: id },
    summary: { vi: 's' },
    citation: { work: 'w' },
    ...(opts.related ? { relatedEventIds: opts.related } : {}),
    ...(opts.figures ? { figureIds: opts.figures } : {}),
  };
}

describe('Draft (pure model)', () => {
  const base = () => D.draftFromLoad('sha', { 'a.json': '{}' });

  it('withFile on an existing path shows up in pendingChanges', () => {
    expect(D.pendingChanges(D.withFile(base(), 'a.json', '{"x":1}'))).toEqual({ 'a.json': '{"x":1}' });
  });

  it('withFile on a brand-new path is a create, not an edit', () => {
    const added = D.withFile(base(), 'b.json', '{"y":2}');
    expect(D.pendingChanges(added)).toEqual({ 'b.json': '{"y":2}' });
    expect(D.changeKind(added, 'b.json')).toBe('added');
  });

  it('deleting a baseline path stages a null; deleting a new path just drops it', () => {
    const withNew = D.withFile(base(), 'b.json', '{}');
    const delA = D.withDeletedFile(withNew, 'a.json');
    expect(D.pendingChanges(delA)).toEqual({ 'a.json': null, 'b.json': '{}' });
    expect(D.changeKind(delA, 'a.json')).toBe('deleted');
    expect(D.pendingChanges(D.withDeletedFile(withNew, 'b.json'))).toEqual({});
  });

  it('re-adding a deleted path un-deletes it', () => {
    const d = D.withFile(D.withDeletedFile(base(), 'a.json'), 'a.json', '{"z":1}');
    expect(D.pendingChanges(d)).toEqual({ 'a.json': '{"z":1}' });
    expect(D.changeKind(d, 'a.json')).toBe('modified');
  });

  it('settled() clears the diff and adopts the new sha as baseline', () => {
    const s = D.settled(D.withFile(D.draftFromLoad('sha-0', { 'a.json': '{}' }), 'a.json', '{"x":1}'), 'sha-1');
    expect(s.baseSha).toBe('sha-1');
    expect(D.isDirty(s)).toBe(false);
    expect(s.baseline['a.json']).toBe('{"x":1}');
  });

  it('re-editing back to the baseline value drops out of pendingChanges', () => {
    const d = D.draftFromLoad('sha', { 'a.json': '{"x":1}' });
    expect(D.isDirty(D.withFile(D.withFile(d, 'a.json', '{"x":2}'), 'a.json', '{"x":1}'))).toBe(false);
  });

  it('withPendingChanges replays edits and deletes', () => {
    const d = D.withPendingChanges(D.draftFromLoad('s', { 'a.json': '{}', 'b.json': '{}' }), {
      'a.json': '{"n":1}',
      'b.json': null,
      'c.json': '{}',
    });
    expect(D.pendingChanges(d)).toEqual({ 'a.json': '{"n":1}', 'b.json': null, 'c.json': '{}' });
  });

  it('editFile reformats canonically and rejects invalid JSON', () => {
    const d = D.editFile(base(), 'a.json', '{"x":1}');
    expect(d.files['a.json']).toBe('{\n  "x": 1\n}\n');
    expect(() => D.editFile(base(), 'a.json', '{')).toThrow(/line 1/);
  });

  it('deleteFile is withDeletedFile', () => {
    expect(D.pendingChanges(D.deleteFile(base(), 'a.json'))).toEqual({ 'a.json': null });
  });
});

describe('read-only views', () => {
  it('eraFiles ignores nested files and invalid JSON eras are skipped everywhere', () => {
    let d = D.withFile(start(), 'content/eras/broken.json', '{ nope');
    d = D.withFile(d, 'content/eras/sub/x.json', '{}');
    expect(Object.keys(D.eraFiles(d)).sort()).toEqual(['broken.json', 'era-a.json', 'era-b.json']);
    expect(D.eras(d).map(([s]) => s).sort()).toEqual(['era-a', 'era-b']);
    expect(D.eventIdsByEra(d)).toEqual({ 'era-a': [], 'era-b': [] });
    expect(D.erasReferencingPerson(d, 'person-1')).toEqual(['era-a']);
    expect(D.erasInPeriod(d, 'period-1')).toEqual(['era-a', 'era-b']);
  });

  it('tolerates a repo with no event registry', () => {
    const files = fixtureFiles();
    delete files['content/events.json'];
    const d = D.draftFromLoad('s', files);
    expect(D.hasEventRegistry(d)).toBe(false);
    expect(D.events(d)).toEqual([]);
    const next = D.addStandaloneEvent(d, 'x', ev('x'));
    expect(doc(next, D.PATHS.events)).toEqual({ schemaVersion: 1, events: [expect.objectContaining({ id: 'x', slug: 'x' })] });
  });

  it('periodsInOrder sorts by order; lookups return null when missing', () => {
    const d = D.reorderPeriod(start(), 'period-2', 0);
    expect(D.periodsInOrder(d).map((p) => p.id)).toEqual(['period-2', 'period-1']);
    expect(D.personById(d, 'nope')).toBeNull();
    expect(D.eventById(d, 'nope')).toBeNull();
    expect(D.eraBySlug(d, 'nope')).toBeNull();
  });

  it('resolvedEraEvents resolves refs, keeps inline events, skips dangling refs', () => {
    let d = D.addEvent(start(), 'era-a', 'e1', ev('e1'));
    d = D.updateEra(d, 'era-a', (e) => {
      e.events = [{ ref: 'e1' }, { id: 'inline', title: { vi: 'i' } }, { ref: 'gone' }, 'junk'];
      return e;
    });
    expect(D.resolvedEraEvents(d, era(d, 'era-a')).map((e) => e.id)).toEqual(['e1', 'inline']);
    expect(D.eventIdsByEra(d)['era-a']).toEqual(['e1', 'inline', 'gone']);
  });
});

describe('people', () => {
  it('addPerson appends without disturbing the rest of the file', () => {
    const d = D.addPerson(start(), { id: 'person-2', name: { vi: 'Người Hai' } });
    expect(D.people(d).map((p) => p.id)).toEqual(['person-1', 'person-2']);
  });

  it('addPerson refuses a duplicate id', () => {
    expect(() => D.addPerson(start(), { id: 'person-1' })).toThrow(D.DraftRuleError);
  });

  it('updatePerson only touches the targeted person', () => {
    const d = D.updatePerson(D.addPerson(start(), { id: 'p2', name: { vi: 'x' } }), 'person-1', (p) => {
      p.name = { vi: 'Đổi tên' };
      return p;
    });
    expect(D.personById(d, 'person-1')!.name).toEqual({ vi: 'Đổi tên' });
    expect(D.personById(d, 'p2')!.name).toEqual({ vi: 'x' });
  });

  it('deletePerson refuses when an era still references them (nothing mutated)', () => {
    const d = start();
    expect(() => D.deletePerson(d, 'person-1')).toThrow(/Referenced by: era-a/);
    expect(D.people(d)).toHaveLength(1);
    expect(D.personDeleteBlockers(d, 'person-1')).toEqual({ eras: ['era-a'], events: [] });
  });

  it('deletePerson succeeds once no era references them', () => {
    const d = D.deletePerson(D.deleteEra(start(), 'era-a'), 'person-1');
    expect(D.people(d)).toEqual([]);
  });

  it('deletePerson refuses while a standalone event features them (bug B3 guard data)', () => {
    let d = D.updateEra(start(), 'era-a', (e) => {
      e.characters = [];
      return e;
    });
    d = D.addStandaloneEvent(d, 'alone-2', ev('alone-2', { figures: ['person-1'] }));
    expect(D.personDeleteBlockers(d, 'person-1')).toEqual({ eras: [], events: ['alone-2'] });
    expect(() => D.deletePerson(d, 'person-1')).toThrow(/alone-2/);
  });
});

describe('periods', () => {
  it('addPeriod appends with order = count and refuses duplicates', () => {
    const d = D.addPeriod(start(), { id: 'period-3', title: { vi: 'Ba' } });
    expect(D.periods(d).at(-1)).toEqual({ id: 'period-3', title: { vi: 'Ba' }, order: 2 });
    expect(() => D.addPeriod(d, { id: 'period-3' })).toThrow(D.DraftRuleError);
  });

  it('updatePeriod only touches the target', () => {
    const d = D.updatePeriod(start(), 'period-2', (p) => ({ ...p, accent: '#abcdef' }));
    expect(D.periods(d).map((p) => p.accent)).toEqual(['#111111', '#abcdef']);
  });

  it('deletePeriod refuses while it still has eras', () => {
    expect(() => D.deletePeriod(start(), 'period-1')).toThrow(/Still has eras: era-a, era-b/);
  });

  it('deletePeriod renumbers the rest', () => {
    const d = D.deletePeriod(D.reorderPeriod(start(), 'period-2', 0), 'period-2');
    expect(D.periods(d)).toEqual([expect.objectContaining({ id: 'period-1', order: 0 })]);
  });

  it('reorderPeriod renumbers order for every period, and clamps', () => {
    const byId = (d: D.Draft) => Object.fromEntries(D.periods(d).map((p) => [p.id, p.order]));
    expect(byId(D.reorderPeriod(start(), 'period-2', 0))).toEqual({ 'period-2': 0, 'period-1': 1 });
    expect(byId(D.reorderPeriod(start(), 'period-1', 99))).toEqual({ 'period-2': 0, 'period-1': 1 });
    expect(byId(D.reorderPeriod(start(), 'period-2', -5))).toEqual({ 'period-2': 0, 'period-1': 1 });
    expect(D.reorderPeriod(start(), 'nope', 0).files).toEqual(D.reorderPeriod(start(), 'nope', 0).files);
  });
});

describe('eras', () => {
  it('addEra creates the file and lists it in index.json, order = max + 1', () => {
    const d = D.addEra(start(), { id: 'era-c', slug: 'era-c', period: 'period-2', title: { vi: 'Era C' }, events: [] });
    expect(Object.keys(D.eraFiles(d))).toContain('era-c.json');
    expect(doc(d, D.PATHS.index).eras).toContain('era-c');
    expect(era(d, 'era-c').order).toBe(2);
    expect(() => D.addEra(d, { slug: 'era-c' })).toThrow(D.DraftRuleError);
  });

  it('addEra moves an inline placeholder event into the registry', () => {
    const d = D.addEra(start(), {
      id: 'era-c',
      slug: 'era-c',
      period: 'period-2',
      title: { vi: 'Era C' },
      events: [
        { id: 'era-c-event-1', order: 0, kind: 'historical', year: { display: { vi: '' } }, title: { vi: 'Sự kiện mới' }, summary: { vi: 'x' }, citation: { work: 'w' } },
      ],
    });
    expect(eraRefs(d, 'era-c')).toEqual(['era-c-event-1']);
    expect(D.eventById(d, 'era-c-event-1')).not.toHaveProperty('order');
    expect(D.eventById(d, 'era-c-event-1')!.slug).toBe('era-c-event-1');
  });

  it('deleteEra removes the file and its index.json entry together', () => {
    const d = D.deleteEra(start(), 'era-b');
    expect(Object.keys(D.eraFiles(d))).not.toContain('era-b.json');
    expect(doc(d, D.PATHS.index).eras).toEqual(['era-a']);
    const pending = D.pendingChanges(d);
    expect('content/eras/era-b.json' in pending).toBe(true);
    expect(pending['content/eras/era-b.json']).toBeNull();
  });

  it("moveEraToPeriod only rewrites that era's own period field", () => {
    const d = D.moveEraToPeriod(start(), 'era-a', 'period-2');
    expect(era(d, 'era-a').period).toBe('period-2');
    expect(Object.keys(D.pendingChanges(d))).toEqual(['content/eras/era-a.json']);
  });

  it('nudgeEraOrder swaps only the two eras involved', () => {
    const d = D.nudgeEraOrder(start(), 'era-b', true);
    expect(era(d, 'era-b').order).toBe(0);
    expect(era(d, 'era-a').order).toBe(1);
    expect(new Set(Object.keys(D.pendingChanges(d)))).toEqual(new Set(['content/eras/era-a.json', 'content/eras/era-b.json']));
  });

  it('nudgeEraOrder is a no-op at the ends and for unknown slugs', () => {
    expect(D.isDirty(D.nudgeEraOrder(start(), 'era-a', true))).toBe(false);
    expect(D.isDirty(D.nudgeEraOrder(start(), 'era-b', false))).toBe(false);
    expect(D.isDirty(D.nudgeEraOrder(start(), 'nope', true))).toBe(false);
  });

  it('nudgeEraOrder swaps with the neighbour in the same period even when orders interleave (B9)', () => {
    let d = D.addEra(start(), { id: 'era-c', slug: 'era-c', period: 'period-2', events: [] }); // order 2
    d = D.moveEraToPeriod(d, 'era-b', 'period-2'); // period-1: a(0); period-2: b(1), c(2)
    d = D.updateEra(d, 'era-c', (e) => ({ ...e, order: 1 }));
    d = D.updateEra(d, 'era-b', (e) => ({ ...e, order: 2 })); // period-2: c(1), b(2)
    d = D.addEra(d, { id: 'era-d', slug: 'era-d', period: 'period-1', events: [] }); // order 3 — interleaves
    const next = D.nudgeEraOrder(d, 'era-d', true); // swaps with era-a, not with era-b
    expect(era(next, 'era-d').order).toBe(0);
    expect(era(next, 'era-a').order).toBe(3);
    expect(era(next, 'era-b').order).toBe(2);
  });

  it('keeps integral doubles in nested era fields through edits', () => {
    const files = fixtureFiles();
    files['content/eras/era-a.json'] = '{\n  "slug": "era-a",\n  "period": "period-1",\n  "order": 0,\n  "scene": {\n    "layers": [\n      {\n        "depth": 1.0\n      }\n    ]\n  }\n}\n';
    const d = D.moveEraToPeriod(D.draftFromLoad('s', files), 'era-a', 'period-2');
    expect(d.files['content/eras/era-a.json']).toContain('"depth": 1.0');
    const n = D.nudgeEraOrder(D.addEra(d, { slug: 'era-z', period: 'period-2', events: [] }), 'era-z', true);
    expect(n.files['content/eras/era-a.json']).toContain('"depth": 1.0');
  });
});

describe('events (registry)', () => {
  it('addEvent puts the event in the registry and lists a ref in the era', () => {
    const d = D.addEvent(start(), 'era-a', 'first-event', { ...ev('first-event'), order: 3 });
    const e = D.eventById(d, 'first-event')!;
    expect(e.slug).toBe('first-event');
    expect(e).not.toHaveProperty('order');
    expect(eraRefs(d, 'era-a')).toEqual(['first-event']);
    expect(D.eraSlugOfEvent(d, 'first-event')).toBe('era-a');
    expect(D.standaloneEvents(d)).toEqual([]);
    expect(() => D.addEvent(d, 'era-b', 'first-event', ev('x'))).toThrow(/already exists/);
  });

  it('addStandaloneEvent is in the registry and in no era', () => {
    const d = D.addStandaloneEvent(start(), 'alone', ev('alone'));
    expect(D.eventById(d, 'alone')).not.toBeNull();
    expect(D.eraSlugOfEvent(d, 'alone')).toBeNull();
    expect(D.standaloneEvents(d).map((e) => e.id)).toEqual(['alone']);
    expect(eraRefs(d, 'era-a')).toEqual([]);
    expect(() => D.addStandaloneEvent(d, 'alone', ev('alone'))).toThrow(D.DraftRuleError);
  });

  it('updateEvent only touches the targeted event, never its id or order', () => {
    let d = D.addEvent(D.addEvent(start(), 'era-a', 'e1', ev('e1')), 'era-a', 'e2', ev('e2'));
    d = D.updateEvent(d, 'e1', (e) => ({ ...e, title: { vi: 'Đổi tên' }, id: 'hijack', order: 9 }));
    expect(D.eventById(d, 'e1')!.title).toEqual({ vi: 'Đổi tên' });
    expect(D.eventById(d, 'hijack')).toBeNull();
    expect(D.eventById(d, 'e1')).not.toHaveProperty('order');
    expect(D.eventById(d, 'e2')!.title).toEqual({ vi: 'e2' });
    expect(D.updateEvent(d, 'missing', (e) => e)).toBe(d);
  });

  it('deleteEvent removes it everywhere: registry, era, related links, streets', () => {
    let d = D.addEvent(start(), 'era-a', 'e1', ev('e1'));
    d = D.addEvent(d, 'era-a', 'e2', ev('e2', { related: ['e1'] }));
    d = D.addStandaloneEvent(d, 'alone', ev('alone', { related: ['e1', 'e2'] }));
    d = D.deleteEvent(d, 'e1');
    expect(D.eventById(d, 'e1')).toBeNull();
    expect(eraRefs(d, 'era-a')).toEqual(['e2']);
    expect(D.eventById(d, 'e2')).not.toHaveProperty('relatedEventIds');
    expect(D.eventById(d, 'alone')!.relatedEventIds).toEqual(['e2']);
    const streets = doc(d, 'content/streets/hcm.json').streets as JsonObject[];
    expect(streets.map((s) => s.id)).toEqual(['e1-and-person']);
    expect((streets[0]!.targets as JsonObject[]).map((t) => t.type)).toEqual(['person']);
    // aliases.json is never a street file.
    expect(D.pendingChanges(d)).not.toHaveProperty(['content/streets/aliases.json']);
    // the street file keeps its integral double
    expect(d.files['content/streets/hcm.json']).toContain('"zoom": 13.0');
  });

  it('referencesTo lists the era, the events relating to it, and the streets', () => {
    let d = D.addEvent(start(), 'era-a', 'e1', ev('e1'));
    d = D.addStandaloneEvent(d, 'alone', ev('alone', { related: ['e1'] }));
    const refs = D.referencesTo(d, 'e1');
    expect(refs.eraSlug).toBe('era-a');
    expect(refs.relatedFrom).toEqual(['alone']);
    expect(refs.streets.map((s) => [s.streetId, s.losesLastTarget])).toEqual([
      ['only-e1', true],
      ['e1-and-person', false],
    ]);
    expect(D.referencesTo(d, 'alone')).toEqual({ eraSlug: null, relatedFrom: [], streets: [] });
  });

  it('reorderEvent reorders the refs in the era (clamped; unknown is a no-op)', () => {
    let d = start();
    for (const id of ['e1', 'e2', 'e3']) d = D.addEvent(d, 'era-a', id, ev(id));
    expect(eraRefs(D.reorderEvent(d, 'era-a', 'e3', 0), 'era-a')).toEqual(['e3', 'e1', 'e2']);
    expect(eraRefs(D.reorderEvent(d, 'era-a', 'e1', 99), 'era-a')).toEqual(['e2', 'e3', 'e1']);
    expect(D.reorderEvent(d, 'era-a', 'nope', 0)).toBe(d);
  });

  it('removeEventFromEra keeps the event, as a standalone one', () => {
    let d = D.addEvent(D.addEvent(start(), 'era-a', 'e1', ev('e1')), 'era-a', 'e2', ev('e2'));
    d = D.removeEventFromEra(d, 'e1');
    expect(eraRefs(d, 'era-a')).toEqual(['e2']);
    expect(D.standaloneEvents(d).map((e) => e.id)).toEqual(['e1']);
    expect(D.removeEventFromEra(d, 'e1')).toBe(d); // already standalone
  });

  it('an era keeps at least one event: removing or moving the last one throws', () => {
    const d = D.addEvent(start(), 'era-a', 'only', ev('only'));
    expect(() => D.removeEventFromEra(d, 'only')).toThrow('An era needs at least one event');
    expect(() => D.moveEventToEra(d, 'only', 'era-b')).toThrow(D.DraftRuleError);
    expect(eraRefs(d, 'era-a')).toEqual(['only']);
  });

  it('moveEventToEra takes a standalone event into an era, and adds its figures to the roster', () => {
    const d = D.moveEventToEra(D.addStandaloneEvent(start(), 'alone', ev('alone', { figures: ['person-1'] })), 'alone', 'era-b');
    expect(eraRefs(d, 'era-b')).toEqual(['alone']);
    expect(D.standaloneEvents(d)).toEqual([]);
    expect((era(d, 'era-b').characters as JsonObject[]).map((c) => c.ref)).toEqual(['person-1']);
  });

  it('moveEventToEra between eras leaves the event in exactly one', () => {
    let d = D.addEvent(D.addEvent(start(), 'era-a', 'e1', ev('e1')), 'era-a', 'e2', ev('e2'));
    d = D.moveEventToEra(d, 'e1', 'era-b');
    expect(eraRefs(d, 'era-a')).toEqual(['e2']);
    expect(eraRefs(d, 'era-b')).toEqual(['e1']);
    expect(D.eraSlugOfEvent(d, 'e1')).toBe('era-b');
  });

  it('moving an event to the era it is already in changes nothing', () => {
    const d = D.addEvent(start(), 'era-a', 'e1', ev('e1'));
    expect(D.moveEventToEra(d, 'e1', 'era-a')).toBe(d);
  });

  it('deleting an era keeps its events, now standalone', () => {
    const d = D.deleteEra(D.addEvent(start(), 'era-b', 'kept', ev('kept')), 'era-b');
    expect(D.standaloneEvents(d).map((e) => e.id)).toEqual(['kept']);
  });

  it('ensureInRoster adds a person only if missing', () => {
    const d = D.ensureInRoster(start(), 'era-a', 'person-1');
    expect(D.isDirty(d)).toBe(false);
    const d2 = D.ensureInRoster(d, 'era-a', 'person-2');
    expect((era(d2, 'era-a').characters as JsonObject[]).map((c) => c.ref)).toEqual(['person-1', 'person-2']);
  });

  it('peopleOnAnyRoster and standaloneEventsFeaturing reflect the draft', () => {
    const d = D.addStandaloneEvent(start(), 'alone', ev('alone', { figures: ['person-1'] }));
    expect(D.peopleOnAnyRoster(d)).toEqual(new Set(['person-1']));
    expect(D.standaloneEventsFeaturing(d, 'person-1')).toEqual(['alone']);
    expect(D.standaloneEventsFeaturing(d, 'person-9')).toEqual([]);
  });

  it('operations on missing files raise a DraftRuleError', () => {
    expect(() => D.updateEra(start(), 'nope', (e) => e)).toThrow(/not in the draft/);
  });
});

describe('types helpers', () => {
  it('num / asArray / objects / titleOf fallbacks', async () => {
    const T = await import('./types');
    expect(T.num({ a: 3 }, 'a')).toBe(3);
    expect(T.num({ a: '3' }, 'a')).toBeUndefined();
    expect(T.asArray('x')).toEqual([]);
    expect(T.objects([1, { a: 1 }, null])).toEqual([{ a: 1 }]);
    expect(T.titleOf({ title: { vi: 'V' } }, 'title', 'f')).toBe('V');
    expect(T.titleOf({}, 'title', 'f')).toBe('f');
    expect(T.sourceOf('x')).toBeUndefined();
  });
});
