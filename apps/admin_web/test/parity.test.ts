/**
 * Dart ↔ TypeScript validator parity. Runs only with PARITY=1 (needs the Dart
 * SDK): `npm run parity`. For the real corpus and each mutation below, both
 * validators must agree on:
 *   1. valid / invalid,
 *   2. which files have issues,
 *   3. every *rule* message (our own text, identical in both), and
 *   4. counts (people, periods, eras, events, standalone events).
 * Schema messages differ in wording (Ajv vs json_schema), so for those only
 * (2) applies.
 */
import { execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';

import { validateAll } from '../src/lib/validation/validator';
import { CONTENT_ROOT } from './content';

const REPO = join(CONTENT_ROOT, '..');
const enabled = process.env.PARITY === '1';

type Json = Record<string, any>; // eslint-disable-line @typescript-eslint/no-explicit-any
type Mutate = (c: Tree) => void;

/** A copy of the content files the validator reads, editable by a mutation. */
class Tree {
  files = new Map<string, string>();
  get(rel: string): Json {
    return JSON.parse(this.files.get(rel)!);
  }
  set(rel: string, v: unknown, raw = false) {
    this.files.set(rel, raw ? (v as string) : JSON.stringify(v, null, 2));
  }
  edit(rel: string, f: (j: Json) => void) {
    const j = this.get(rel);
    f(j);
    this.set(rel, j);
  }
  eraNames() {
    return [...this.files.keys()].filter((k) => k.startsWith('eras/')).sort();
  }
}

function loadTree(): Tree {
  const t = new Tree();
  for (const n of ['era.schema.json', 'people.schema.json', 'period.schema.json', 'event.schema.json', 'people.json', 'periods.json', 'events.json', 'index.json']) {
    t.files.set(n, readFileSync(join(CONTENT_ROOT, n), 'utf8'));
  }
  for (const e of readdirSync(join(CONTENT_ROOT, 'eras'), { withFileTypes: true })) {
    if (e.isFile() && e.name.endsWith('.json')) t.files.set(`eras/${e.name}`, readFileSync(join(CONTENT_ROOT, 'eras', e.name), 'utf8'));
  }
  return t;
}

const firstEvent = (t: Tree) => ({ ...t.get('events.json').events[0] });
const standalone = (t: Tree, extra: Json = {}, drop: string[] = []) => {
  const e: Json = { ...firstEvent(t), id: 'su-kien-rieng', slug: 'su-kien-rieng', relatedEventIds: [], ...extra };
  delete e.order;
  for (const k of drop) delete e[k];
  return e;
};
const addEvent = (t: Tree, e: Json) => t.edit('events.json', (j) => j.events.push(e));
const firstEra = (t: Tree) => t.eraNames()[0]!;
const secondEra = (t: Tree) => t.eraNames()[1]!;

const MUTATIONS: Array<[string, Mutate]> = [
  ['the real corpus', () => {}],
  ['era missing a required field', (t) => t.edit(firstEra(t), (e) => delete e.title)],
  ['era with an unknown person ref', (t) => t.edit(firstEra(t), (e) => e.characters.push({ ref: 'no-such-person-xyz' }))],
  ['era with an unknown period', (t) => t.edit(firstEra(t), (e) => (e.period = 'no-such-period'))],
  ['era slug != filename', (t) => t.edit(firstEra(t), (e) => (e.slug = 'something-else'))],
  ['era ref to an unknown event', (t) => t.edit(firstEra(t), (e) => e.events.push({ ref: 'no-such-event-xyz' }))],
  ['event listed by two eras', (t) => {
    const ref = t.get(firstEra(t)).events[0];
    t.edit(secondEra(t), (e) => e.events.push(ref));
  }],
  ['event listed twice in one era', (t) => t.edit(firstEra(t), (e) => e.events.push(e.events[0]))],
  ['index.json missing an era', (t) => t.edit('index.json', (j) => j.eras.pop())],
  ['index.json listing a ghost era', (t) => t.edit('index.json', (j) => j.eras.push('ghost-era'))],
  ['era file deleted, index still lists it', (t) => t.files.delete(firstEra(t))],
  ['duplicate id in events.json', (t) => t.edit('events.json', (j) => j.events.push({ ...j.events[0] }))],
  ['registry event failing the schema', (t) => t.edit('events.json', (j) => delete j.events[0].title)],
  ['in-era event figure off the roster', (t) => t.edit('events.json', (j) => (j.events[0].figureIds = ['khong-co-ai-ca-xyz']))],
  ['in-era event slug != id', (t) => t.edit('events.json', (j) => (j.events[0].slug = 'wrong-slug'))],
  ['in-era event relating to itself', (t) => t.edit('events.json', (j) => (j.events[0].relatedEventIds = [j.events[0].id]))],
  ['in-era event relating to an unknown event', (t) => t.edit('events.json', (j) => (j.events[0].relatedEventIds = ['ghost-event']))],
  ['in-era anniversary on 30 February', (t) => t.edit('events.json', (j) => (j.events[0].anniversary = { month: 2, day: 30, calendar: 'solar' }))],
  ['a valid standalone event', (t) => addEvent(t, standalone(t))],
  ['standalone event without a dated year', (t) => addEvent(t, standalone(t, { year: { display: { vi: 'Không rõ' } } }))],
  ['standalone event with year.value written 1500.0', (t) => {
    addEvent(t, standalone(t, { year: { display: { vi: '1500' }, value: 1500 } }));
    t.set('events.json', t.files.get('events.json')!.replace(/"value": 1500\n/g, '"value": 1500.0\n'), true);
  }],
  ['standalone event without a hero', (t) => addEvent(t, standalone(t, {}, ['hero']))],
  ['standalone event with an unknown figure', (t) => addEvent(t, standalone(t, { figureIds: ['khong-co-ai-ca-xyz'] }))],
  ['standalone event with a lunar day 31 (schema)', (t) => addEvent(t, standalone(t, { anniversary: { month: 3, day: 31, calendar: 'lunar' } }))],
  ['standalone event with an April 31 anniversary', (t) => addEvent(t, standalone(t, { anniversary: { month: 4, day: 31, calendar: 'solar' } }))],
  ['person missing a name (schema)', (t) => t.edit('people.json', (j) => delete j.people[0].name)],
  ['standalone person with only a portrait', (t) => t.edit('people.json', (j) => j.people.push({
    id: 'nguoi-moi-xyz', name: { vi: 'Mới' }, portrait: { id: 'p', type: 'image', flagship: 'people/x.png', reduced: 'people/x.png' },
  }))],
  ['person removed while on rosters', (t) => {
    const ref = t.get(firstEra(t)).characters[0].ref;
    t.edit('people.json', (j) => (j.people = j.people.filter((p: Json) => p.id !== ref)));
  }],
  ['period missing a required field (schema)', (t) => t.edit('periods.json', (j) => delete j.periods[0].title)],
  ['inline event also defined in events.json', (t) => {
    const reg = t.get('events.json');
    const name = firstEra(t);
    const era = t.get(name);
    const firstRef = era.events[0].ref;
    const ev = reg.events.find((e: Json) => e.id === firstRef);
    era.events[0] = { ...ev, order: 0 };
    t.set(name, era);
  }],
  ['inline events with a non-contiguous order', (t) => {
    const reg = t.get('events.json');
    const name = firstEra(t);
    const era = t.get(name);
    era.events = era.events.map((i: Json, n: number) => ({ ...reg.events.find((e: Json) => e.id === i.ref), order: n * 2 }));
    t.set(name, era);
    t.edit('events.json', (j) => (j.events = j.events.filter((e: Json) => !era.events.some((x: Json) => x.id === e.id))));
  }],
  ['era listing refs while events.json is broken', (t) => t.edit('events.json', (j) => delete j.events)],
];

let dartExe = '';
let work = '';

function runDart(tree: Tree): { valid: boolean; issues: { file: string; message: string }[]; counts: Json } {
  const root = mkdtempSync(join(work, 'case-'));
  mkdirSync(join(root, 'content', 'eras'), { recursive: true });
  for (const [rel, text] of tree.files) writeFileSync(join(root, 'content', rel), text);
  try {
    return JSON.parse(execFileSync(dartExe, ['--json', '--root', root], { encoding: 'utf8' }));
  } catch (e) {
    const out = (e as { stdout?: string }).stdout;
    if (out) return JSON.parse(out);
    throw e;
  }
}

function runTs(tree: Tree) {
  const eraFiles: Record<string, string> = {};
  for (const n of tree.eraNames()) eraFiles[n.slice('eras/'.length)] = tree.files.get(n)!;
  return validateAll({
    eraSchemaJson: tree.files.get('era.schema.json')!,
    peopleSchemaJson: tree.files.get('people.schema.json')!,
    periodSchemaJson: tree.files.get('period.schema.json')!,
    eraFiles,
    peopleJson: tree.files.get('people.json')!,
    periodsJson: tree.files.get('periods.json')!,
    indexJson: tree.files.get('index.json')!,
    eventSchemaJson: tree.files.get('event.schema.json')!,
    eventsJson: tree.files.get('events.json')!,
  });
}

describe.runIf(enabled)('validator parity with tool/validate_content.dart', () => {
  beforeAll(() => {
    work = mkdtempSync(join(tmpdir(), 'longky-parity-'));
    dartExe = join(work, 'validate_content');
    execFileSync('dart', ['compile', 'exe', 'tool/validate_content.dart', '-o', dartExe], { cwd: REPO, stdio: 'pipe' });
  }, 300_000);

  afterAll(() => {
    if (work) rmSync(work, { recursive: true, force: true });
  });

  it.each(MUTATIONS)('%s', (_name, mutate) => {
    const tree = loadTree();
    mutate(tree);
    const dart = runDart(tree);
    const ts = runTs(tree);

    expect(ts.isValid, 'valid/invalid').toBe(dart.valid);
    const files = (issues: { file: string }[]) => [...new Set(issues.map((i) => i.file))].sort();
    expect(files(ts.issues), 'files with issues').toEqual(files(dart.issues));

    const dartMessages = dart.issues.map((i) => `${i.file}|${i.message}`);
    for (const i of ts.issues.filter((x) => x.kind === 'rule')) {
      expect(dartMessages, 'rule message present in Dart output').toContain(`${i.file}|${i.message}`);
    }
    const tsRule = new Set(ts.issues.filter((x) => x.kind === 'rule').map((i) => `${i.file}|${i.message}`));
    const schemaFiles = new Set(ts.issues.filter((x) => x.kind === 'schema').map((i) => i.file));
    for (const m of dartMessages) {
      if (tsRule.has(m)) continue;
      // Anything Dart says that TS has no identical rule message for must be a
      // schema message on a file TS also flagged via the schema.
      expect(schemaFiles, `Dart-only message: ${m}`).toContain(m.split('|')[0]);
    }

    expect({
      people: ts.peopleCount,
      periods: ts.periodCount,
      eras: ts.eraCount,
      events: ts.eventCount,
      standaloneEvents: ts.standaloneEventCount,
    }).toEqual(dart.counts);
  });
});

describe.skipIf(enabled)('validator parity (skipped)', () => {
  it('runs with PARITY=1 — see npm run parity', () => {
    expect(MUTATIONS.length).toBeGreaterThan(25);
  });
});
