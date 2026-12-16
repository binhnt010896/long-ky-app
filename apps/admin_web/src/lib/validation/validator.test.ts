import { describe, expect, it } from 'vitest';

import { readContent, realContentFiles } from '../../../test/content';
import * as D from '../content/draft';
import type { JsonObject } from '../content/types';
import { issueHref, issuesByFile, validateDraft } from './validate-draft';
import { inlineEraEvents, parseAnniversary, validateAll, withOrderKey, type ValidationInput } from './validator';

// Ported from packages/core_domain/test/content_validation_test.dart, plus
// cases for what the CMS adds (JSON mid-edit must not crash the validator).

const read = readContent;

function refEraTexts(): Record<string, string> {
  return D.eraFiles(D.draftFromLoad('s', realContentFiles()));
}

function registry(): JsonObject {
  return JSON.parse(read('events.json')) as JsonObject;
}

function byId(): Map<string, JsonObject> {
  return new Map((registry().events as JsonObject[]).map((e) => [e.id as string, e]));
}

function inlineEraTexts(): Record<string, string> {
  const m = byId();
  return Object.fromEntries(
    Object.entries(refEraTexts()).map(([n, t]) => [n, JSON.stringify(inlineEraEvents(JSON.parse(t) as JsonObject, m))]),
  );
}

const base = (eraFiles: Record<string, string>, extra: Partial<ValidationInput> = {}): ValidationInput => ({
  eraSchemaJson: read('era.schema.json'),
  peopleSchemaJson: read('people.schema.json'),
  periodSchemaJson: read('period.schema.json'),
  eraFiles,
  peopleJson: read('people.json'),
  periodsJson: read('periods.json'),
  ...extra,
});

const has = (r: { issues: { message: string; file: string }[] }, text: string, file?: string) =>
  r.issues.some((i) => i.message.includes(text) && (file === undefined || i.file === file));

describe('ContentValidator — the real corpus', () => {
  it('validates clean, with the expected counts', () => {
    const eraFiles = refEraTexts();
    const r = validateAll(
      base(eraFiles, { indexJson: read('index.json'), eventSchemaJson: read('event.schema.json'), eventsJson: read('events.json') }),
    );
    expect(r.issues).toEqual([]);
    expect(r.isValid).toBe(true);
    expect(r.eraCount).toBe(Object.keys(eraFiles).length);
    expect(r.eventCount - r.standaloneEventCount).toBe(237);
    expect(r.peopleCount).toBeGreaterThan(0);
    expect(r.periodCount).toBeGreaterThan(0);
  });

  it('validates clean through the draft', () => {
    expect(validateDraft(D.draftFromLoad('s', realContentFiles())).issues).toEqual([]);
  });

  it('flags a schema violation with a structured issue', () => {
    const eras = inlineEraTexts();
    const name = Object.keys(eras)[0]!;
    const data = JSON.parse(eras[name]!) as JsonObject;
    delete data.title;
    eras[name] = JSON.stringify(data);
    const r = validateAll(base(eras));
    expect(r.isValid).toBe(false);
    expect(r.issues.some((i) => i.file === name && i.kind === 'schema')).toBe(true);
  });

  it('flags an unknown person ref', () => {
    const eras = inlineEraTexts();
    const name = Object.keys(eras)[0]!;
    const data = JSON.parse(eras[name]!) as JsonObject;
    data.characters = [...((data.characters as unknown[]) ?? []), { ref: 'no-such-person-xyz' }];
    eras[name] = JSON.stringify(data);
    expect(has(validateAll(base(eras)), 'no-such-person-xyz', name)).toBe(true);
  });

  it('index.json cross-check is skipped when indexJson is omitted', () => {
    const r = validateAll(base(inlineEraTexts()));
    expect(r.isValid).toBe(true);
  });

  it('flags index.json drift both ways', () => {
    const r = validateAll(base(inlineEraTexts(), { indexJson: JSON.stringify({ eras: ['ghost'] }) }));
    expect(has(r, 'not listed:', 'index.json')).toBe(true);
    expect(has(r, 'listed but absent: ghost', 'index.json')).toBe(true);
  });
});

describe('ContentValidator — event integrity (inline eras)', () => {
  function firstEventEdited(edit: (e: JsonObject) => void): Record<string, string> {
    const eras = inlineEraTexts();
    const name = Object.keys(eras)[0]!;
    const data = JSON.parse(eras[name]!) as JsonObject;
    edit((data.events as JsonObject[])[0]!);
    eras[name] = JSON.stringify(data);
    return eras;
  }

  it('flags an event whose slug disagrees with its id', () => {
    expect(has(validateAll(base(firstEventEdited((e) => (e.slug = 'wrong-slug')))), '!= id')).toBe(true);
  });

  it('flags a duplicate event id across two different eras', () => {
    const eras = inlineEraTexts();
    const names = Object.keys(eras).sort();
    const first = JSON.parse(eras[names[0]!]!) as JsonObject;
    const firstId = (first.events as JsonObject[])[0]!.id;
    const second = JSON.parse(eras[names[1]!]!) as JsonObject;
    const ev = (second.events as JsonObject[])[0]!;
    ev.id = firstId;
    delete ev.slug;
    eras[names[1]!] = JSON.stringify(second);
    expect(has(validateAll(base(eras)), `also used in ${names[0]}`)).toBe(true);
  });

  it('flags a non-contiguous event order', () => {
    expect(has(validateAll(base(firstEventEdited((e) => (e.order = 99)))), 'contiguous')).toBe(true);
  });

  it('flags a relatedEventIds entry pointing at an unknown event', () => {
    expect(has(validateAll(base(firstEventEdited((e) => (e.relatedEventIds = ['no-such-event-xyz'])))), 'unknown event')).toBe(true);
  });

  it('flags an event that relates to itself', () => {
    expect(has(validateAll(base(firstEventEdited((e) => (e.relatedEventIds = [e.id])))), 'references itself')).toBe(true);
  });

  it('flags a figure not on the roster and an unknown period', () => {
    const eras = firstEventEdited((e) => (e.figureIds = ['nobody-xyz']));
    const name = Object.keys(eras)[0]!;
    const data = JSON.parse(eras[name]!) as JsonObject;
    data.period = 'no-such-period';
    eras[name] = JSON.stringify(data);
    const r = validateAll(base(eras));
    expect(has(r, 'figureId(s) not in roster: nobody-xyz', name)).toBe(true);
    expect(has(r, 'unknown period: no-such-period', name)).toBe(true);
  });

  it('flags a slug that disagrees with the filename', () => {
    const eras = inlineEraTexts();
    const name = Object.keys(eras)[0]!;
    const data = JSON.parse(eras[name]!) as JsonObject;
    data.slug = 'other';
    eras[name] = JSON.stringify(data);
    expect(has(validateAll(base(eras)), `slug "other" != filename`)).toBe(true);
  });
});

describe('ContentValidator — event registry', () => {
  const validate = (eras: Record<string, string>, events: JsonObject) =>
    validateAll(base(eras, { eventSchemaJson: read('event.schema.json'), eventsJson: JSON.stringify(events) }));

  const firstEvent = () => ({ ...((registry().events as JsonObject[])[0] as JsonObject) });
  const standalone = (t: JsonObject, id = 'su-kien-rieng'): JsonObject => {
    const out: JsonObject = { ...t, id, slug: id, relatedEventIds: [] };
    delete out.order;
    return out;
  };
  const withEvent = (e: JsonObject) => {
    const r = registry();
    (r.events as JsonObject[]).push(e);
    return r;
  };

  it('an event no era lists is standalone, and a valid one passes', () => {
    const before = validate(refEraTexts(), registry());
    const r = validate(refEraTexts(), withEvent(standalone(firstEvent())));
    expect(r.issues).toEqual([]);
    expect(r.eventCount).toBe(before.eventCount + 1);
    expect(r.standaloneEventCount).toBe(before.standaloneEventCount + 1);
  });

  it('a standalone event needs a dated year (an integral double is not an int)', () => {
    expect(has(validate(refEraTexts(), withEvent({ ...standalone(firstEvent()), year: { display: { vi: 'Không rõ' } } })), 'dated year')).toBe(true);
    const eras = refEraTexts();
    const ev = { ...standalone(firstEvent()), year: { display: { vi: 'x' }, value: 1500 } };
    const text = JSON.stringify(withEvent(ev)).replace('"value":1500}', '"value":1500.0}');
    const r = validateAll(base(eras, { eventSchemaJson: read('event.schema.json'), eventsJson: text }));
    expect(has(r, 'dated year')).toBe(true);
  });

  it.each([
    { month: 4, day: 30, calendar: 'solar' },
    { month: 3, day: 10, calendar: 'lunar' },
    { month: 2, day: 29, calendar: 'solar' },
  ])('an event may carry an anniversary %j', (a) => {
    expect(validate(refEraTexts(), withEvent({ ...standalone(firstEvent()), anniversary: a })).issues).toEqual([]);
  });

  it.each([
    { month: 13, day: 1, calendar: 'solar' },
    { month: 3, day: 31, calendar: 'lunar' },
    { month: 3, day: 1, calendar: 'julian' },
    { month: 3, day: 1 },
    { month: 3, day: 1, calendar: 'solar', extra: true },
  ])('an anniversary the schema forbids is rejected %j', (a) => {
    expect(validate(refEraTexts(), withEvent({ ...standalone(firstEvent()), anniversary: a })).isValid).toBe(false);
  });

  it.each([
    { month: 2, day: 30, calendar: 'solar' },
    { month: 4, day: 31, calendar: 'solar' },
  ])('an anniversary on a day the month lacks is rejected %j', (a) => {
    const r = validate(refEraTexts(), withEvent({ ...standalone(firstEvent()), anniversary: a }));
    expect(has(r, 'anniversary')).toBe(true);
  });

  it('an anniversary on an event an era lists is checked too', () => {
    const r = registry();
    (r.events as JsonObject[])[0]!.anniversary = { month: 2, day: 30, calendar: 'solar' };
    expect(has(validate(refEraTexts(), r), 'anniversary')).toBe(true);
  });

  it('a standalone event needs a hero', () => {
    const e = standalone(firstEvent());
    delete e.hero;
    expect(has(validate(refEraTexts(), withEvent(e)), 'needs a hero image')).toBe(true);
  });

  it("a standalone event's figures must be in the people registry", () => {
    expect(has(validate(refEraTexts(), withEvent({ ...standalone(firstEvent()), figureIds: ['khong-co-ai-ca-xyz'] })), 'not in people.json')).toBe(true);
  });

  it("a standalone event's related ids are checked", () => {
    const r = validate(refEraTexts(), withEvent({ ...standalone(firstEvent()), relatedEventIds: ['su-kien-rieng', 'ghost'], slug: 'x' }));
    expect(has(r, 'relatedEventIds references itself')).toBe(true);
    expect(has(r, 'relatedEventIds has unknown event "ghost"')).toBe(true);
    expect(has(r, 'slug "x" != id "su-kien-rieng"')).toBe(true);
  });

  it("an in-era event's figures must still be on that era's roster", () => {
    const r = registry();
    (r.events as JsonObject[])[0]!.figureIds = ['khong-co-ai-ca-xyz'];
    expect(has(validate(refEraTexts(), r), 'not in roster')).toBe(true);
  });

  it('a ref to an event the registry does not have is flagged', () => {
    const texts = refEraTexts();
    const name = Object.keys(texts)[0]!;
    const data = JSON.parse(texts[name]!) as JsonObject;
    (data.events as unknown[]).push({ ref: 'no-such-event-xyz' });
    texts[name] = JSON.stringify(data);
    expect(has(validate(texts, registry()), 'no-such-event-xyz', name)).toBe(true);
  });

  it('an event listed by two eras is flagged (at most one era)', () => {
    const texts = refEraTexts();
    const names = Object.keys(texts).sort();
    const a = JSON.parse(texts[names[0]!]!) as JsonObject;
    const b = JSON.parse(texts[names[1]!]!) as JsonObject;
    (b.events as unknown[]).push((a.events as unknown[])[0]);
    texts[names[1]!] = JSON.stringify(b);
    expect(has(validate(texts, registry()), 'also used in')).toBe(true);
  });

  it('an event listed twice in one era is flagged', () => {
    const texts = refEraTexts();
    const name = Object.keys(texts)[0]!;
    const data = JSON.parse(texts[name]!) as JsonObject;
    (data.events as unknown[]).push((data.events as unknown[])[0]);
    texts[name] = JSON.stringify(data);
    expect(has(validate(texts, registry()), 'more than once')).toBe(true);
  });

  it('a duplicate id inside events.json is flagged', () => {
    const r = registry();
    (r.events as JsonObject[]).push({ ...(r.events as JsonObject[])[0]! });
    expect(has(validate(refEraTexts(), r), 'duplicate event id', 'events.json')).toBe(true);
  });

  it('era refs with no usable registry are flagged', () => {
    const r = validateAll(base(refEraTexts(), { eventSchemaJson: read('event.schema.json'), eventsJson: '{"schemaVersion":1}' }));
    expect(r.issues.some((i) => i.file === 'events.json')).toBe(true);
    expect(has(r, 'lists event refs but events.json is missing or invalid')).toBe(true);
  });

  it("an era event may relate to a standalone event, and to another era's", () => {
    const r = withEvent(standalone(firstEvent()));
    const list = r.events as JsonObject[];
    list[0]!.relatedEventIds = ['su-kien-rieng'];
    list[1]!.relatedEventIds = [list.at(-1)!.id];
    expect(validate(refEraTexts(), r).issues).toEqual([]);
  });

  it('an event may not be both inlined in an era and defined in events.json', () => {
    const texts = inlineEraTexts();
    const name = Object.keys(texts).sort()[0]!;
    const data = JSON.parse(texts[name]!) as JsonObject;
    const inlineFirst = { ...((data.events as JsonObject[])[0] as JsonObject) };
    delete inlineFirst.order;
    expect(has(validate(texts, { schemaVersion: 1, events: [inlineFirst] }), 'also defined in events.json')).toBe(true);
  });

  it('a standalone person needs avatar and fullBody', () => {
    const people = JSON.parse(read('people.json')) as JsonObject;
    // The schema needs some art (portrait, or avatar + fullBody); a portrait-only
    // person passes it, and then the standalone rule asks for the pair.
    (people.people as JsonObject[]).push({
      id: 'nguoi-moi-xyz',
      name: { vi: 'Mới' },
      portrait: { id: 'nguoi-moi-xyz-portrait', type: 'image', flagship: 'people/x.png', reduced: 'people/x.png' },
    });
    const r = validateAll({ ...base(refEraTexts(), { eventSchemaJson: read('event.schema.json'), eventsJson: read('events.json') }), peopleJson: JSON.stringify(people) });
    expect(has(r, 'standalone person "nguoi-moi-xyz" needs avatar and fullBody (real or held)', 'people.json')).toBe(true);
  });
});

describe('validator robustness (CMS-only)', () => {
  it('reports invalid JSON as an issue instead of throwing', () => {
    const eras = { ...refEraTexts(), 'broken.json': '{ nope' };
    const r = validateAll(base(eras, { peopleJson: '{', periodsJson: '[', indexJson: '{' , eventSchemaJson: read('event.schema.json'), eventsJson: '{'}));
    expect(r.issues.filter((i) => i.message.startsWith('invalid JSON')).map((i) => i.file).sort()).toEqual(
      ['broken.json', 'events.json', 'index.json', 'people.json', 'periods.json'],
    );
  });

  it('issuesByFile counts per file', () => {
    expect(issuesByFile({ issues: [{ file: 'a', message: '', kind: 'rule' }, { file: 'a', message: '', kind: 'rule' }, { file: 'b', message: '', kind: 'rule' }] } as never)).toEqual({ a: 2, b: 1 });
  });

  it('withOrderKey puts order before kind, or last', () => {
    expect(Object.keys(withOrderKey({ id: 'x', order: 9, kind: 'k', t: 1 }, 2))).toEqual(['id', 'order', 'kind', 't']);
    expect(withOrderKey({ id: 'x' }, 3)).toEqual({ id: 'x', order: 3 });
  });

  it('parseAnniversary messages match Dart', () => {
    expect(() => parseAnniversary({ day: 1, calendar: 'solar' })).toThrow('missing required int `month`');
    expect(() => parseAnniversary({ month: 'x', day: 1, calendar: 'solar' })).toThrow('`month` is not an int');
    expect(() => parseAnniversary({ month: 1, day: 1 })).toThrow('missing required string `calendar`');
    expect(() => parseAnniversary({ month: 1, day: 1, calendar: 5 })).toThrow('`calendar` is not a string');
    expect(() => parseAnniversary({ month: 0, day: 1, calendar: 'solar' })).toThrow('month 0 is not 1–12');
    expect(() => parseAnniversary({ month: 6, day: 31, calendar: 'solar' })).toThrow('day 31 is not 1–30 for a solar month 6');
    expect(parseAnniversary({ month: 3, day: 30, calendar: 'lunar' })).toEqual({ month: 3, day: 30, calendar: 'lunar' });
  });

  it('a non-object anniversary is rejected', () => {
    const r = registry();
    (r.events as JsonObject[])[0]!.anniversary = 'soon';
    const out = validateAll(base(refEraTexts(), { eventSchemaJson: read('event.schema.json'), eventsJson: JSON.stringify(r) }));
    expect(out.isValid).toBe(false);
  });
});

// The draft operations, over the REAL content, checked by the REAL validator
// after every step (ported from the Dart "events over the real content" group).
describe('draft operations over the real content stay valid', () => {
  const real = () => D.draftFromLoad('s', realContentFiles());
  const expectValid = (d: D.Draft, step: string) => {
    const r = validateDraft(d);
    expect(r.issues, step).toEqual([]);
  };
  const standaloneEvent = (figures: string[] = []): JsonObject => ({
    kind: 'historical',
    year: { display: { vi: '1500' }, value: 1500 },
    title: { vi: 'Sự kiện riêng' },
    summary: { vi: 'Tóm tắt' },
    citation: { work: 'Đại Việt sử ký toàn thư' },
    hero: { id: 'rieng-hero', type: 'image', role: 'hero', flagship: 'events/rieng/hero.png', reduced: 'events/rieng/hero.png' },
    ...(figures.length ? { figureIds: figures } : {}),
  });

  it('the real draft has every registry event, and the right standalone set', () => {
    const d = real();
    const reg = registry().events as JsonObject[];
    expect(D.events(d)).toHaveLength(reg.length);
    const inEras = new Set(Object.values(D.eventIdsByEra(d)).flat());
    expect(new Set(D.standaloneEvents(d).map((e) => e.id))).toEqual(new Set(reg.filter((e) => !inEras.has(e.id as string)).map((e) => e.id)));
  });

  it('create standalone → into an era → out again → delete', () => {
    let d = real();
    const person = [...D.peopleOnAnyRoster(d)][0]!;
    const count = D.events(d).length;
    d = D.addStandaloneEvent(d, 'rieng', standaloneEvent([person]));
    expectValid(d, 'create standalone');
    d = D.moveEventToEra(d, 'rieng', 'nha-trieu');
    expectValid(d, 'move into nha-trieu');
    expect(D.eraSlugOfEvent(d, 'rieng')).toBe('nha-trieu');
    d = D.removeEventFromEra(d, 'rieng');
    expectValid(d, 'remove from era');
    d = D.deleteEvent(d, 'rieng');
    expectValid(d, 'delete');
    expect(D.events(d)).toHaveLength(count);
  });

  it('add to an era, delete it, delete a real event with streets and related links', () => {
    let d = D.addEvent(real(), 'nha-trieu', 'moi-trong-nha-trieu', standaloneEvent());
    expectValid(d, 'add');
    d = D.deleteEvent(d, 'moi-trong-nha-trieu');
    expectValid(d, 'delete again');
    d = D.deleteEvent(d, 'chien-thang-bach-dang');
    expectValid(d, 'delete a real event');
  });

  it('moving an existing event to another era keeps everything valid', () => {
    const d0 = real();
    const id = D.eventIdsByEra(d0)['nha-trieu']![0]!;
    const d = D.moveEventToEra(d0, id, 'au-lac');
    expectValid(d, 'move');
    expect(D.eraSlugOfEvent(d, id)).toBe('au-lac');
  });

  it('every untouched file stays byte-identical after an edit', () => {
    const d0 = real();
    const d = D.moveEraToPeriod(d0, 'au-lac', (D.eraBySlug(d0, 'au-lac')!.period as string));
    expect(D.pendingChanges(d)).toEqual({});
  });
});

describe('issueHref', () => {
  it.each([
    [{ file: 'au-lac.json', message: 'x' }, '/era/?slug=au-lac'],
    [{ file: 'people.json', message: 'standalone person "ngo-quyen" needs avatar' }, '/people/?id=ngo-quyen'],
    [{ file: 'people.json', message: '/people/3: bad' }, '/people/'],
    [{ file: 'events.json', message: 'event "tran-a": needs a hero image' }, '/events/?id=tran-a'],
    [{ file: 'events.json', message: 'duplicate event id' }, '/events/'],
    [{ file: 'periods.json', message: 'x' }, '/eras/'],
    [{ file: 'index.json', message: 'x' }, '/eras/'],
  ])('%j → %s', (issue, href) => {
    expect(issueHref(issue)).toBe(href);
  });
});

describe('validateDraft input defaults', () => {
  it('tolerates a draft missing registries and schemas', async () => {
    const { validationInput } = await import('./validate-draft');
    const input = validationInput(D.draftFromLoad('s', {}));
    expect(input).toMatchObject({ eraSchemaJson: '{}', peopleJson: '{"people":[]}', periodsJson: '{"periods":[]}', indexJson: null, eventSchemaJson: null, eventsJson: null });
    const withRegistryNoSchema = validationInput(D.draftFromLoad('s', { 'content/events.json': '{"events":[]}' }));
    expect(withRegistryNoSchema.eventsJson).toBeNull();
  });
});
