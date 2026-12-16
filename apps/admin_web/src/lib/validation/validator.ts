/**
 * TS twin of `packages/core_domain/.../content_validator.dart` — schema +
 * referential-integrity validation of a whole draft, before anything is
 * committed. CI still runs the Dart validator on every commit; the parity
 * script (`scripts/parity.mjs`) proves both agree on the real corpus and a
 * set of mutation fixtures.
 *
 * Rule messages ([kind] 'rule') are word-for-word the Dart ones. Schema
 * messages ([kind] 'schema') come from Ajv, so their wording differs from
 * Dart's `json_schema` — parity for those is "the same files fail".
 */
import Ajv2020, { type ValidateFunction } from 'ajv/dist/2020';

import { isDoubleAt, parseJson } from '../content/json';
import { asArray, isObject, type JsonObject } from '../content/types';

export interface ContentIssue {
  /** `people.json`, `periods.json`, `events.json`, `index.json`, or an era filename. */
  file: string;
  message: string;
  kind: 'schema' | 'rule';
  /** JSON pointer for schema issues. */
  path?: string;
}

export interface ValidationResult {
  issues: ContentIssue[];
  peopleCount: number;
  periodCount: number;
  eraCount: number;
  eventCount: number;
  standaloneEventCount: number;
  isValid: boolean;
}

export interface ValidationInput {
  eraSchemaJson: string;
  peopleSchemaJson: string;
  periodSchemaJson: string;
  /** Era filename (`au-lac.json`) → raw JSON text. */
  eraFiles: Record<string, string>;
  peopleJson: string;
  periodsJson: string;
  indexJson?: string | null;
  eventSchemaJson?: string | null;
  eventsJson?: string | null;
}

class FormatError extends Error {}

// --- schema compilation (cached per schema text) ----------------------------

const compiled = new Map<string, ValidateFunction>();

function schemaValidator(schemaText: string): ValidateFunction {
  const hit = compiled.get(schemaText);
  if (hit) return hit;
  // One Ajv per schema: every schema has its own $id, and recompiling a
  // changed schema under the same $id would otherwise throw.
  const ajv = new Ajv2020({ allErrors: true, strict: false });
  ajv.addFormat('uri', (s: string) => /^[a-zA-Z][a-zA-Z0-9+.-]*:[^\s]*$/.test(s));
  const fn = ajv.compile(JSON.parse(schemaText) as object);
  if (compiled.size > 16) compiled.clear();
  compiled.set(schemaText, fn);
  return fn;
}

function schemaIssues(file: string, schemaText: string, data: unknown): ContentIssue[] {
  const validate = schemaValidator(schemaText);
  if (validate(data)) return [];
  return (validate.errors ?? []).map((e) => ({
    file,
    kind: 'schema' as const,
    path: e.instancePath || '/',
    message: `${e.instancePath || '/'}: ${e.message ?? 'invalid'}${
      e.keyword === 'additionalProperties' && e.params && 'additionalProperty' in e.params
        ? ` (${String(e.params.additionalProperty)})`
        : e.keyword === 'enum' && e.params && 'allowedValues' in e.params
          ? ` (${(e.params.allowedValues as unknown[]).join(', ')})`
          : ''
    }`,
  }));
}

// --- event registry helpers (event_inlining.dart) ---------------------------

export function isEventRef(item: unknown): boolean {
  return isObject(item) && 'ref' in item;
}

function eventJsonById(eventsJson: JsonObject): Map<string, JsonObject> {
  const list = eventsJson.events;
  if (!Array.isArray(list)) throw new FormatError('missing required list `events`');
  const out = new Map<string, JsonObject>();
  list.forEach((e) => {
    if (!isObject(e)) throw new FormatError('element is not an object');
    const id = e.id;
    if (typeof id !== 'string' || id === '') throw new FormatError('missing event `id`');
    if (out.has(id)) throw new FormatError(`duplicate event id \`${id}\``);
    out.set(id, e);
  });
  return out;
}

/** A copy of [event] with `order` placed right before `kind`. */
export function withOrderKey(event: JsonObject, order: number): JsonObject {
  const out: JsonObject = {};
  let placed = false;
  for (const [k, v] of Object.entries(event)) {
    if (k === 'order') continue;
    if (k === 'kind' && !placed) {
      out.order = order;
      placed = true;
    }
    out[k] = v;
  }
  if (!placed) out.order = order;
  return out;
}

/** [era] with every `{ref}` replaced by the registry event + `order` = its position. */
export function inlineEraEvents(era: JsonObject, byId: Map<string, JsonObject>): JsonObject {
  const list = era.events;
  if (!Array.isArray(list) || !list.some(isEventRef)) return era;
  const inlined = list.map((item, i) => {
    if (!isEventRef(item)) return item;
    const id = (item as JsonObject).ref;
    const event = typeof id === 'string' ? byId.get(id) : undefined;
    if (!event) throw new FormatError(`unknown event ref \`${String(id)}\` (not in content/events.json)`);
    return withOrderKey(event, i);
  });
  return { ...era, events: inlined };
}

// --- anniversary.dart -----------------------------------------------------

const isDartInt = (o: JsonObject, k: string) => Number.isInteger(o[k]) && !isDoubleAt(o, k);

function solarDaysIn(month: number): number {
  if (month === 2) return 29;
  return [4, 6, 9, 11].includes(month) ? 30 : 31;
}

/** Throws FormatError for an unusable anniversary (same checks as the app's parser). */
export function parseAnniversary(json: JsonObject): { month: number; day: number; calendar: 'solar' | 'lunar' } {
  for (const key of ['month', 'day'] as const) {
    if (!isDartInt(json, key)) {
      throw new FormatError(json[key] == null ? `missing required int \`${key}\`` : `\`${key}\` is not an int`);
    }
  }
  const cal = json.calendar;
  if (typeof cal !== 'string' || cal === '') {
    throw new FormatError(cal == null ? 'missing required string `calendar`' : '`calendar` is not a string');
  }
  if (cal !== 'solar' && cal !== 'lunar') throw new FormatError(`unknown anniversary calendar \`${cal}\``);
  const month = json.month as number;
  const day = json.day as number;
  if (month < 1 || month > 12) throw new FormatError(`month ${month} is not 1–12`);
  const maxDay = cal === 'lunar' ? 30 : solarDaysIn(month);
  if (day < 1 || day > maxDay) throw new FormatError(`day ${day} is not 1–${maxDay} for a ${cal} month ${month}`);
  return { month, day, calendar: cal };
}

function anniversaryProblem(event: JsonObject): string | null {
  const raw = event.anniversary;
  if (raw == null) return null;
  if (!isObject(raw)) return 'anniversary is not an object';
  try {
    parseAnniversary(raw);
    return null;
  } catch (e) {
    return `anniversary: ${(e as Error).message}`;
  }
}

// --- the validator --------------------------------------------------------

const decode = (text: string): unknown => parseJson(text);

/** Decodes, turning a parse failure into an issue rather than an exception
 * (the Dart CLI would crash; the CMS must keep working while a file is mid-edit). */
function decodeOr(file: string, text: string, issues: ContentIssue[]): unknown | typeof BAD {
  try {
    return decode(text);
  } catch (e) {
    issues.push({ file, kind: 'rule', message: `invalid JSON: ${(e as Error).message}` });
    return BAD;
  }
}
const BAD = Symbol('bad');

export function validateAll(input: ValidationInput): ValidationResult {
  const issues: ContentIssue[] = [];
  const rule = (file: string, message: string) => issues.push({ file, message, kind: 'rule' });

  // People registry.
  const peopleIds = new Set<string>();
  const peopleData = decodeOr('people.json', input.peopleJson, issues);
  const peopleSchemaIssues = peopleData === BAD ? [] : schemaIssues('people.json', input.peopleSchemaJson, peopleData);
  const peopleValid = peopleData !== BAD && peopleSchemaIssues.length === 0;
  issues.push(...peopleSchemaIssues);
  if (peopleValid) {
    for (const p of asArray((peopleData as JsonObject).people)) peopleIds.add((p as JsonObject).id as string);
  }

  // Period registry.
  const periodIds = new Set<string>();
  const periodsData = decodeOr('periods.json', input.periodsJson, issues);
  const periodSchemaIssues = periodsData === BAD ? [] : schemaIssues('periods.json', input.periodSchemaJson, periodsData);
  issues.push(...periodSchemaIssues);
  if (periodsData !== BAD && periodSchemaIssues.length === 0) {
    for (const p of asArray((periodsData as JsonObject).periods)) periodIds.add((p as JsonObject).id as string);
  }

  // Event registry (optional).
  let eventsById: Map<string, JsonObject> | null = null;
  if (input.eventsJson != null && input.eventSchemaJson != null) {
    const eventsData = decodeOr('events.json', input.eventsJson, issues);
    if (eventsData !== BAD) {
      const evIssues = schemaIssues('events.json', input.eventSchemaJson, eventsData);
      issues.push(...evIssues);
      if (evIssues.length === 0) {
        try {
          eventsById = eventJsonById(eventsData as JsonObject);
        } catch (e) {
          if (!(e instanceof FormatError)) throw e;
          rule('events.json', e.message);
        }
      }
    }
  }

  // Every event id anywhere (registry + inline in eras).
  const decodedEras = new Map<string, unknown>();
  const allEventIds = new Set<string>(eventsById?.keys() ?? []);
  const inlineEventIds = new Set<string>();
  for (const [name, text] of Object.entries(input.eraFiles)) {
    const data = decodeOr(name, text, issues);
    decodedEras.set(name, data);
    if (!isObject(data)) continue;
    for (const e of asArray(data.events)) {
      if (isObject(e) && typeof e.id === 'string') {
        allEventIds.add(e.id);
        inlineEventIds.add(e.id);
      }
    }
  }

  const listedEventIds = new Set<string>();
  const rosterPeople = new Set<string>();
  const refOwner = new Map<string, string>();
  const slugsOnDisk = new Set<string>();
  const eventIdOwner = new Map<string, string>();

  for (const name of Object.keys(input.eraFiles).sort()) {
    const data = decodedEras.get(name);
    if (data === BAD) continue;
    const eraSchemaIssues = schemaIssues(name, input.eraSchemaJson, data);
    if (eraSchemaIssues.length) {
      issues.push(...eraSchemaIssues);
      continue;
    }
    const eraMap = data as JsonObject;
    const slug = eraMap.slug;
    const expected = name.replace(/\.json$/, '');
    if (slug !== expected) {
      rule(name, `slug "${String(slug)}" != filename "${expected}"`);
      continue;
    }

    let eraForEvents = eraMap;
    const rawEvents = asArray(eraMap.events);
    for (const item of rawEvents) {
      if (!isObject(item)) continue;
      const id = isEventRef(item) ? item.ref : item.id; // item is an object here
      if (typeof id === 'string') listedEventIds.add(id);
    }
    if (rawEvents.some(isEventRef)) {
      const refIds = rawEvents.filter(isEventRef).map((i) => (i as JsonObject).ref as string);
      const dup = [...new Set(refIds.filter((id) => refIds.filter((x) => x === id).length > 1))];
      if (!eventsById) {
        rule(name, 'lists event refs but events.json is missing or invalid');
        continue;
      }
      const taken = refIds
        .filter((id) => refOwner.has(id) && refOwner.get(id) !== name)
        .map((id) => `event id "${id}" also used in ${refOwner.get(id)}`);
      if (taken.length) {
        taken.forEach((m) => rule(name, m));
        continue;
      }
      for (const id of refIds) if (!refOwner.has(id)) refOwner.set(id, name);
      if (dup.length) {
        rule(name, `lists event(s) more than once: ${dup.join(', ')}`);
        continue;
      }
      try {
        eraForEvents = inlineEraEvents(eraMap, eventsById);
      } catch (e) {
        if (!(e instanceof FormatError)) throw e;
        rule(name, e.message);
        continue;
      }
    }

    // References: roster people exist; figures on the roster; period exists.
    const refs = new Set(asArray(eraMap.characters).map((c) => (c as JsonObject).ref as string));
    refs.forEach((r) => rosterPeople.add(r));
    const badRefs = [...refs].filter((r) => !peopleIds.has(r));
    const badFigures = new Set<string>();
    for (const e of asArray(eraForEvents.events)) {
      for (const fid of asArray((e as JsonObject).figureIds)) {
        if (!refs.has(fid as string)) badFigures.add(fid as string);
      }
    }
    const period = eraMap.period;
    const badPeriod = typeof period === 'string' && !periodIds.has(period);
    if (badRefs.length || badFigures.size || badPeriod) {
      if (badRefs.length) rule(name, `unknown person ref(s): ${badRefs.join(', ')}`);
      if (badFigures.size) rule(name, `figureId(s) not in roster: ${[...badFigures].join(', ')}`);
      if (badPeriod) rule(name, `unknown period: ${period}`);
      continue;
    }

    // Event integrity.
    const events = asArray(eraForEvents.events) as JsonObject[];
    const eventErrors: string[] = [];
    const orders: number[] = [];
    for (const e of events) {
      const id = e.id as string;
      const eSlug = e.slug;
      if (typeof eSlug === 'string' && eSlug !== id) eventErrors.push(`event "${id}": slug "${eSlug}" != id "${id}"`);
      if (
        eventsById?.has(id) &&
        inlineEventIds.has(id) &&
        !rawEvents.some((i) => isEventRef(i) && (i as JsonObject).ref === id)
      ) {
        eventErrors.push(`event "${id}" is inlined here and also defined in events.json`);
      }
      listedEventIds.add(id);
      const owner = eventIdOwner.get(id);
      if (owner !== undefined && owner !== name) eventErrors.push(`event id "${id}" also used in ${owner}`);
      else eventIdOwner.set(id, name);
      const bad = anniversaryProblem(e);
      if (bad) eventErrors.push(`event "${id}": ${bad}`);
      orders.push(typeof e.order === 'number' ? e.order : NaN);
      for (const rel of asArray(e.relatedEventIds)) {
        if (rel === id) eventErrors.push(`event "${id}": relatedEventIds references itself`);
        else if (!allEventIds.has(rel as string)) eventErrors.push(`event "${id}": relatedEventIds has unknown event "${String(rel)}"`);
      }
    }
    const sortedOrders = [...orders].sort((a, b) => a - b);
    if (sortedOrders.some((v, i) => v !== i)) {
      eventErrors.push(`events' order is not a contiguous 0..${events.length - 1} run: [${sortedOrders.join(', ')}]`);
    }
    if (eventErrors.length) {
      eventErrors.forEach((m) => rule(name, m));
      continue;
    }
    slugsOnDisk.add(slug as string);
  }

  // Standalone events.
  let standaloneCount = 0;
  if (eventsById) {
    for (const [id, e] of eventsById) {
      if (listedEventIds.has(id)) continue;
      standaloneCount++;
      const problems: string[] = [];
      if (typeof e.slug === 'string' && e.slug !== id) problems.push(`slug "${e.slug}" != id "${id}"`);
      const year = e.year;
      if (!isObject(year) || !isDartInt(year, 'value')) problems.push('needs a dated year (year.value)');
      if (e.hero == null) problems.push('needs a hero image');
      const bad = anniversaryProblem(e);
      if (bad) problems.push(bad);
      const unknownFigures = [...new Set(asArray(e.figureIds).filter((f) => !peopleIds.has(f as string)))];
      if (unknownFigures.length) problems.push(`figureId(s) not in people.json: ${unknownFigures.join(', ')}`);
      for (const rel of asArray(e.relatedEventIds)) {
        if (rel === id) problems.push('relatedEventIds references itself');
        else if (!allEventIds.has(rel as string)) problems.push(`relatedEventIds has unknown event "${String(rel)}"`);
      }
      problems.forEach((m) => rule('events.json', `event "${id}": ${m}`));
    }
  }

  // Standalone people need both images.
  if (peopleValid) {
    for (const p of asArray((peopleData as JsonObject).people)) {
      const person = p as JsonObject;
      const id = person.id as string;
      if (rosterPeople.has(id)) continue;
      const missing = [person.avatar == null && 'avatar', person.fullBody == null && 'fullBody'].filter(Boolean);
      if (missing.length) rule('people.json', `standalone person "${id}" needs ${missing.join(' and ')} (real or held)`);
    }
  }

  // index.json lists exactly the valid eras on disk.
  if (input.indexJson != null) {
    const index = decodeOr('index.json', input.indexJson, issues);
    if (index !== BAD) {
      const listed = new Set(asArray((index as JsonObject).eras) as string[]);
      const missing = [...slugsOnDisk].filter((s) => !listed.has(s));
      const extra = [...listed].filter((s) => !slugsOnDisk.has(s));
      if (missing.length) rule('index.json', `not listed: ${missing.join(', ')}`);
      if (extra.length) rule('index.json', `listed but absent: ${extra.join(', ')}`);
    }
  }

  return {
    issues,
    isValid: issues.length === 0,
    peopleCount: peopleIds.size,
    periodCount: periodIds.size,
    eraCount: slugsOnDisk.size,
    eventCount: eventsById?.size ?? 0,
    standaloneEventCount: standaloneCount,
  };
}
