/**
 * The CMS's whole working state — the TS port of apps/admin's
 * `ContentDraft` + `ContentDraftController`.
 *
 * One `GET /content` load gives every `content/**\/*.json` at `main`'s head
 * plus its sha. [files] starts equal to [baseline] and diverges as the admin
 * edits; [deletedPaths] tracks removals (a deleted path drops out of
 * [files]). `pendingChanges()` is exactly the body `POST /commit` needs.
 *
 * Everything here is pure: each operation takes a Draft and returns a new
 * one (or throws {@link DraftRuleError} when a content rule forbids it). Every
 * write goes through the canonical formatter, so a one-field edit diffs as
 * one line.
 */
import { formatContent, reformatContent } from './formatter';
import { parseJson, shallowCopy } from './json';
import { slugify } from './slugify';
import { asArray, isObject, objects, str, type JsonObject } from './types';

export interface Draft {
  readonly baseSha: string;
  readonly baseline: Readonly<Record<string, string>>;
  readonly files: Readonly<Record<string, string>>;
  readonly deletedPaths: ReadonlySet<string>;
}

/** A content rule refused the operation (e.g. deleting a referenced person).
 * The message is shown to the admin as-is. */
export class DraftRuleError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'DraftRuleError';
  }
}

export const PATHS = {
  people: 'content/people.json',
  periods: 'content/periods.json',
  index: 'content/index.json',
  events: 'content/events.json',
  eraSchema: 'content/era.schema.json',
  peopleSchema: 'content/people.schema.json',
  periodSchema: 'content/period.schema.json',
  eventSchema: 'content/event.schema.json',
  mediaManifest: 'content/media-manifest.json',
  narrationJobs: 'content/audio/narration-jobs.json',
  era: (slug: string) => `content/eras/${slug}.json`,
} as const;

const EMPTY_REGISTRY = '{"schemaVersion":1,"events":[]}';

// --- construction & diffing ---------------------------------------------

export function draftFromLoad(sha: string, files: Record<string, string>): Draft {
  return { baseSha: sha, baseline: files, files, deletedPaths: new Set() };
}

export function pendingChanges(d: Draft): Record<string, string | null> {
  const out: Record<string, string | null> = {};
  for (const [path, text] of Object.entries(d.files)) {
    if (d.baseline[path] !== text) out[path] = text;
  }
  for (const path of d.deletedPaths) out[path] = null;
  return out;
}

export function isDirty(d: Draft): boolean {
  return Object.keys(pendingChanges(d)).length > 0;
}

export type ChangeKind = 'added' | 'modified' | 'deleted';

export function changeKind(d: Draft, path: string): ChangeKind {
  if (d.deletedPaths.has(path)) return 'deleted';
  return path in d.baseline ? 'modified' : 'added';
}

export function withFile(d: Draft, path: string, text: string): Draft {
  const deleted = new Set(d.deletedPaths);
  deleted.delete(path);
  return { ...d, files: { ...d.files, [path]: text }, deletedPaths: deleted };
}

export function withDeletedFile(d: Draft, path: string): Draft {
  const files = { ...d.files };
  delete files[path];
  const deleted = new Set(d.deletedPaths);
  if (path in d.baseline) deleted.add(path);
  return { ...d, files, deletedPaths: deleted };
}

/** After a successful commit: the draft becomes the new baseline. */
export function settled(d: Draft, newSha: string): Draft {
  return { baseSha: newSha, baseline: d.files, files: d.files, deletedPaths: new Set() };
}

/** Replays saved pending changes onto a freshly loaded draft (draft restore). */
export function withPendingChanges(d: Draft, changes: Record<string, string | null>): Draft {
  let next = d;
  for (const [path, text] of Object.entries(changes)) {
    next = text === null ? withDeletedFile(next, path) : withFile(next, path, text);
  }
  return next;
}

// --- read-only views ------------------------------------------------------

// Parsing events.json (1 MB) on every getter would be slow; cache read-only
// parses by text. Operations below always parse fresh copies to mutate.
const parseCache = new Map<string, unknown>();
function readJson(text: string): unknown {
  const hit = parseCache.get(text);
  if (hit !== undefined) return hit;
  const parsed = parseJson(text);
  if (parseCache.size > 128) parseCache.clear();
  parseCache.set(text, parsed);
  return parsed;
}

function tryRead(text: string | undefined): JsonObject | null {
  if (text === undefined) return null;
  try {
    const v = readJson(text);
    return isObject(v) ? v : null;
  } catch {
    return null;
  }
}

function fresh(text: string): JsonObject {
  const v = parseJson(text);
  if (!isObject(v)) throw new DraftRuleError('Expected a JSON object');
  return v;
}

function freshFile(d: Draft, path: string): JsonObject {
  const text = d.files[path];
  if (text === undefined) throw new DraftRuleError(`${path} is not in the draft`);
  return fresh(text);
}

/** Era filename (`au-lac.json`) → raw text, for every era in the draft. */
export function eraFiles(d: Draft): Record<string, string> {
  const out: Record<string, string> = {};
  for (const [path, text] of Object.entries(d.files)) {
    if (path.startsWith('content/eras/') && path.endsWith('.json')) {
      const name = path.slice('content/eras/'.length);
      if (!name.includes('/')) out[name] = text;
    }
  }
  return out;
}

/** Era slug → decoded era, skipping any whose draft text isn't valid JSON. */
export function eras(d: Draft): Array<[string, JsonObject]> {
  const out: Array<[string, JsonObject]> = [];
  for (const [name, text] of Object.entries(eraFiles(d))) {
    const era = tryRead(text);
    if (era) out.push([name.replace(/\.json$/, ''), era]);
  }
  return out;
}

export function eraBySlug(d: Draft, slug: string): JsonObject | null {
  return tryRead(d.files[PATHS.era(slug)]);
}

export const hasEventRegistry = (d: Draft) => PATHS.events in d.files;

export function events(d: Draft): JsonObject[] {
  return objects(tryRead(d.files[PATHS.events] ?? EMPTY_REGISTRY)?.events);
}

export function eventById(d: Draft, id: string): JsonObject | null {
  return events(d).find((e) => e.id === id) ?? null;
}

export function people(d: Draft): JsonObject[] {
  return objects(tryRead(d.files[PATHS.people])?.people);
}

export function personById(d: Draft, id: string): JsonObject | null {
  return people(d).find((p) => p.id === id) ?? null;
}

export function periods(d: Draft): JsonObject[] {
  return objects(tryRead(d.files[PATHS.periods])?.periods);
}

export function periodsInOrder(d: Draft): JsonObject[] {
  return [...periods(d)].sort((a, b) => orderOf(a) - orderOf(b));
}

const orderOf = (o: JsonObject) => (typeof o.order === 'number' ? o.order : 0);

/** The id an era's `events` item points at: a `{ref}`'s ref or an inline event's id. */
function itemId(item: unknown): string | undefined {
  if (!isObject(item)) return undefined;
  return str(item, 'ref') ?? str(item, 'id');
}

/** Era slug → its event ids in reading order. */
export function eventIdsByEra(d: Draft): Record<string, string[]> {
  const out: Record<string, string[]> = {};
  for (const [slug, era] of eras(d)) {
    out[slug] = asArray(era.events).map(itemId).filter((x): x is string => x !== undefined);
  }
  return out;
}

export function eraSlugOfEvent(d: Draft, eventId: string): string | null {
  for (const [slug, ids] of Object.entries(eventIdsByEra(d))) {
    if (ids.includes(eventId)) return slug;
  }
  return null;
}

/** Registry events no era lists. */
export function standaloneEvents(d: Draft): JsonObject[] {
  const listed = new Set(Object.values(eventIdsByEra(d)).flat());
  return events(d).filter((e) => !listed.has(e.id as string));
}

/** An era's events, resolved: `{ref}` items from the registry, inline ones as-is. */
export function resolvedEraEvents(d: Draft, era: JsonObject): JsonObject[] {
  const out: JsonObject[] = [];
  for (const item of asArray(era.events)) {
    if (!isObject(item)) continue;
    const ref = str(item, 'ref');
    if (ref !== undefined) {
      const e = eventById(d, ref);
      if (e) out.push(e);
    } else {
      out.push(item);
    }
  }
  return out;
}

function rosterRefs(era: JsonObject): string[] {
  return objects(era.characters)
    .map((c) => str(c, 'ref'))
    .filter((x): x is string => x !== undefined);
}

/** People on at least one era's roster — the only people a standalone event may feature. */
export function peopleOnAnyRoster(d: Draft): Set<string> {
  return new Set(eras(d).flatMap(([, era]) => rosterRefs(era)));
}

/** Standalone events naming [personId] in `figureIds`. */
export function standaloneEventsFeaturing(d: Draft, personId: string): string[] {
  return standaloneEvents(d)
    .filter((e) => asArray(e.figureIds).includes(personId))
    .map((e) => e.id as string);
}

export function erasReferencingPerson(d: Draft, personId: string): string[] {
  return eras(d)
    .filter(([, era]) => rosterRefs(era).includes(personId))
    .map(([slug]) => slug)
    .sort();
}

export function erasInPeriod(d: Draft, periodId: string): string[] {
  return eras(d)
    .filter(([, era]) => era.period === periodId)
    .map(([slug]) => slug)
    .sort();
}

export interface StreetReference {
  file: string;
  streetId: string;
  name: string;
  /** Removing the event would leave the street with no targets — so it goes too. */
  losesLastTarget: boolean;
}

export interface EventReferences {
  eraSlug: string | null;
  relatedFrom: string[];
  streets: StreetReference[];
}

const isStreetFile = (path: string) =>
  path.startsWith('content/streets/') && path.endsWith('.json') && !path.includes('aliases');

const targetsEvent = (t: JsonObject, id: string) => t.type === 'event' && t.id === id;

/** Everything that points at [eventId] — what a delete has to clean up. */
export function referencesTo(d: Draft, eventId: string): EventReferences {
  const streets: StreetReference[] = [];
  for (const [path, text] of Object.entries(d.files)) {
    if (!isStreetFile(path)) continue;
    const doc = tryRead(text);
    if (!doc) continue;
    for (const street of objects(doc.streets)) {
      const targets = objects(street.targets);
      const hits = targets.filter((t) => targetsEvent(t, eventId)).length;
      if (hits > 0) {
        streets.push({
          file: path,
          streetId: street.id as string,
          name: str(street, 'name') ?? (street.id as string),
          losesLastTarget: targets.length === hits,
        });
      }
    }
  }
  return {
    eraSlug: eraSlugOfEvent(d, eventId),
    relatedFrom: events(d)
      .filter((e) => e.id !== eventId && asArray(e.relatedEventIds).includes(eventId))
      .map((e) => e.id as string),
    streets,
  };
}

// --- generic edits --------------------------------------------------------

/** Stages [text] for [path] in canonical layout. Throws `JsonParseError`. */
export function editFile(d: Draft, path: string, text: string): Draft {
  return withFile(d, path, reformatContent(text));
}

export function editDecoded(d: Draft, path: string, decoded: unknown): Draft {
  return withFile(d, path, formatContent(decoded));
}

export const deleteFile = withDeletedFile;

export const suggestId = slugify;

// --- people ---------------------------------------------------------------

function editList(
  d: Draft,
  path: string,
  key: string,
  f: (list: JsonObject[]) => unknown[],
): Draft {
  const doc = freshFile(d, path);
  doc[key] = f(objects(doc[key]));
  return editDecoded(d, path, doc);
}

export function addPerson(d: Draft, person: JsonObject): Draft {
  if (personById(d, String(person.id))) {
    throw new DraftRuleError(`A person with id "${String(person.id)}" already exists`);
  }
  return editList(d, PATHS.people, 'people', (list) => [...list, person]);
}

export function updatePerson(d: Draft, id: string, update: (p: JsonObject) => JsonObject): Draft {
  return editList(d, PATHS.people, 'people', (list) =>
    list.map((p) => (p.id === id ? update(shallowCopy(p)) : p)),
  );
}

/** What still blocks deleting a person: era rosters and standalone events. */
export function personDeleteBlockers(d: Draft, id: string): { eras: string[]; events: string[] } {
  return { eras: erasReferencingPerson(d, id), events: standaloneEventsFeaturing(d, id) };
}

export function deletePerson(d: Draft, id: string): Draft {
  const b = personDeleteBlockers(d, id);
  if (b.eras.length || b.events.length) {
    throw new DraftRuleError(`Referenced by: ${[...b.eras, ...b.events].join(', ')}`);
  }
  return editList(d, PATHS.people, 'people', (list) => list.filter((p) => p.id !== id));
}

// --- periods --------------------------------------------------------------

export function addPeriod(d: Draft, period: JsonObject): Draft {
  if (periods(d).some((p) => p.id === period.id)) {
    throw new DraftRuleError(`A period with id "${String(period.id)}" already exists`);
  }
  return editList(d, PATHS.periods, 'periods', (list) => [
    ...list,
    { ...period, order: list.length },
  ]);
}

export function updatePeriod(d: Draft, id: string, update: (p: JsonObject) => JsonObject): Draft {
  return editList(d, PATHS.periods, 'periods', (list) =>
    list.map((p) => (p.id === id ? update(shallowCopy(p)) : p)),
  );
}

export function deletePeriod(d: Draft, id: string): Draft {
  const blocking = erasInPeriod(d, id);
  if (blocking.length) throw new DraftRuleError(`Still has eras: ${blocking.join(', ')}`);
  return editList(d, PATHS.periods, 'periods', (list) => {
    const remaining = list.filter((p) => p.id !== id).sort((a, b) => orderOf(a) - orderOf(b));
    remaining.forEach((p, i) => (p.order = i));
    return remaining;
  });
}

/** Moves [id] to [newIndex] among the periods (clamped), renumbering `order`. */
export function reorderPeriod(d: Draft, id: string, newIndex: number): Draft {
  return editList(d, PATHS.periods, 'periods', (list) => {
    const sorted = [...list].sort((a, b) => orderOf(a) - orderOf(b));
    const from = sorted.findIndex((p) => p.id === id);
    if (from === -1) return list;
    const [moving] = sorted.splice(from, 1);
    sorted.splice(Math.max(0, Math.min(newIndex, sorted.length)), 0, moving!);
    sorted.forEach((p, i) => (p.order = i));
    return sorted;
  });
}

// --- eras -----------------------------------------------------------------

function withEvents(d: Draft, list: JsonObject[]): Draft {
  const text = d.files[PATHS.events];
  const doc = text !== undefined ? fresh(text) : { schemaVersion: 1 };
  doc.events = list;
  return editDecoded(d, PATHS.events, doc);
}

function freshEvents(d: Draft): JsonObject[] {
  return objects(fresh(d.files[PATHS.events] ?? EMPTY_REGISTRY).events);
}

function eraItems(d: Draft, slug: string): unknown[] {
  return [...asArray(freshFile(d, PATHS.era(slug)).events)];
}

function withEraEvents(d: Draft, slug: string, items: unknown[]): Draft {
  const era = freshFile(d, PATHS.era(slug));
  era.events = items;
  return editDecoded(d, PATHS.era(slug), era);
}

const isRefTo = (item: unknown, id: string) => itemId(item) === id;

/** Creates `content/eras/<slug>.json`, lists it in `index.json`, and moves
 * any inline events into the registry as `{ref}` items. Global `order` is
 * appended after the current max. */
export function addEra(d: Draft, input: JsonObject): Draft {
  const slug = String(input.slug);
  if (PATHS.era(slug) in d.files) throw new DraftRuleError(`An era "${slug}" already exists`);
  const maxOrder = eras(d).reduce((m, [, e]) => (typeof e.order === 'number' && e.order > m ? e.order : m), -1);
  const era: JsonObject = { ...input, order: maxOrder + 1 };
  let next = d;
  const inline = objects(era.events).filter((e) => !('ref' in e));
  if (inline.length) {
    const entries = inline.map((e) => {
      const entry: JsonObject = { ...e, slug: e.id };
      delete entry.order;
      return entry;
    });
    next = withEvents(next, [...freshEvents(next), ...entries]);
    era.events = inline.map((e) => ({ ref: e.id }));
  }
  next = editDecoded(next, PATHS.era(slug), era);
  const index = freshFile(next, PATHS.index);
  index.eras = [...asArray(index.eras), slug];
  return editDecoded(next, PATHS.index, index);
}

export function updateEra(d: Draft, slug: string, update: (era: JsonObject) => JsonObject): Draft {
  return editDecoded(d, PATHS.era(slug), update(freshFile(d, PATHS.era(slug))));
}

/** Removes the era file and its index entry. Its events stay in the registry
 * (they become standalone). */
export function deleteEra(d: Draft, slug: string): Draft {
  let next = withDeletedFile(d, PATHS.era(slug));
  const index = freshFile(next, PATHS.index);
  index.eras = asArray(index.eras).filter((s) => s !== slug);
  next = editDecoded(next, PATHS.index, index);
  return next;
}

export function moveEraToPeriod(d: Draft, slug: string, period: string): Draft {
  return updateEra(d, slug, (era) => {
    era.period = period;
    return era;
  });
}

/** Swaps [slug]'s global `order` with the neighbouring era *in the same
 * period* (the list the admin is looking at). Only the two files change.
 *
 * apps/admin swapped with the neighbour in the global listing instead, which
 * moved nothing visible when periods' orders interleave (bug B9). */
export function nudgeEraOrder(d: Draft, slug: string, up: boolean): Draft {
  const era = eraBySlug(d, slug);
  if (!era) return d;
  const siblings = eras(d)
    .filter(([, e]) => e.period === era.period && typeof e.order === 'number')
    .sort(([, a], [, b]) => (a.order as number) - (b.order as number));
  const i = siblings.findIndex(([s]) => s === slug);
  const j = up ? i - 1 : i + 1;
  if (i === -1 || j < 0 || j >= siblings.length) return d;
  const [aSlug, a] = siblings[i]!;
  const [bSlug, b] = siblings[j]!;
  const setOrder = (order: unknown) => (e: JsonObject) => {
    e.order = order;
    return e;
  };
  let next = updateEra(d, aSlug, setOrder(b.order));
  next = updateEra(next, bSlug, setOrder(a.order));
  return next;
}

// --- events ---------------------------------------------------------------

/** id and slug first, like every authored event. */
function registryEntry(id: string, event: JsonObject): JsonObject {
  const entry: JsonObject = { id, slug: id, ...event };
  entry.id = id;
  entry.slug = id;
  delete entry.order;
  return entry;
}

function assertNewEventId(d: Draft, id: string) {
  if (eventById(d, id)) throw new DraftRuleError(`An event with id "${id}" already exists`);
}

/** Creates an event in the registry and lists it at the end of [eraSlug]. */
export function addEvent(d: Draft, eraSlug: string, id: string, event: JsonObject): Draft {
  assertNewEventId(d, id);
  const next = withEvents(d, [...freshEvents(d), registryEntry(id, event)]);
  return withEraEvents(next, eraSlug, [...eraItems(next, eraSlug), { ref: id }]);
}

/** Creates a standalone event — in the registry, listed by no era. */
export function addStandaloneEvent(d: Draft, id: string, event: JsonObject): Draft {
  assertNewEventId(d, id);
  return withEvents(d, [...freshEvents(d), registryEntry(id, event)]);
}

/** Edits one event. Its `id` is permanent and `order` never stored. */
export function updateEvent(d: Draft, eventId: string, update: (e: JsonObject) => JsonObject): Draft {
  const list = freshEvents(d);
  if (!list.some((e) => e.id === eventId)) return d;
  return withEvents(
    d,
    list.map((e) => {
      if (e.id !== eventId) return e;
      const updated: JsonObject = { ...update(shallowCopy(e)), id: eventId };
      delete updated.order;
      return updated;
    }),
  );
}

/** Deletes an event everywhere: registry, its era, other events'
 * `relatedEventIds` (dropping the key when it empties), and street targets
 * (a street left with no targets goes too). */
export function deleteEvent(d: Draft, eventId: string): Draft {
  const refs = referencesTo(d, eventId);
  const list: JsonObject[] = [];
  for (const e of freshEvents(d)) {
    if (e.id === eventId) continue;
    if (Array.isArray(e.relatedEventIds)) {
      const related = e.relatedEventIds.filter((r) => r !== eventId);
      if (related.length === 0) delete e.relatedEventIds;
      else e.relatedEventIds = related;
    }
    list.push(e);
  }
  let next = withEvents(d, list);
  if (refs.eraSlug) {
    next = withEraEvents(
      next,
      refs.eraSlug,
      eraItems(next, refs.eraSlug).filter((item) => !isRefTo(item, eventId)),
    );
  }
  for (const file of new Set(refs.streets.map((s) => s.file))) {
    const doc = freshFile(next, file);
    const streets: unknown[] = [];
    for (const street of objects(doc.streets)) {
      const before = objects(street.targets);
      const targets = before.filter((t) => !targetsEvent(t, eventId));
      if (targets.length === 0 && before.length > 0) continue;
      street.targets = targets;
      streets.push(street);
    }
    doc.streets = streets;
    next = editDecoded(next, file, doc);
  }
  return next;
}

/** Moves [eventId] to [newIndex] (clamped) among [eraSlug]'s events. */
export function reorderEvent(d: Draft, eraSlug: string, eventId: string, newIndex: number): Draft {
  const items = eraItems(d, eraSlug);
  const from = items.findIndex((i) => isRefTo(i, eventId));
  if (from === -1) return d;
  const [moving] = items.splice(from, 1);
  items.splice(Math.max(0, Math.min(newIndex, items.length)), 0, moving);
  return withEraEvents(d, eraSlug, items);
}

const LAST_EVENT = 'An era needs at least one event';

/** Takes the event out of its era (it becomes standalone, never deleted). */
export function removeEventFromEra(d: Draft, eventId: string): Draft {
  const era = eraSlugOfEvent(d, eventId);
  if (!era) return d;
  const items = eraItems(d, era);
  if (items.length <= 1) throw new DraftRuleError(LAST_EVENT);
  return withEraEvents(d, era, items.filter((i) => !isRefTo(i, eventId)));
}

/** Adds [personId] to the era's roster as a plain `{ref}` if missing. */
export function ensureInRoster(d: Draft, eraSlug: string, personId: string): Draft {
  const era = freshFile(d, PATHS.era(eraSlug));
  const roster = objects(era.characters);
  if (roster.some((c) => c.ref === personId)) return d;
  era.characters = [...roster, { ref: personId }];
  return editDecoded(d, PATHS.era(eraSlug), era);
}

/** Lists the event at the end of [eraSlug], taking it out of its current era
 * (or the standalone pool), and puts its figures on [eraSlug]'s roster. */
export function moveEventToEra(d: Draft, eventId: string, eraSlug: string): Draft {
  const from = eraSlugOfEvent(d, eventId);
  if (from === eraSlug) return d;
  if (from && eraItems(d, from).length <= 1) throw new DraftRuleError(LAST_EVENT);
  let next = d;
  if (from) next = withEraEvents(next, from, eraItems(next, from).filter((i) => !isRefTo(i, eventId)));
  next = withEraEvents(next, eraSlug, [...eraItems(next, eraSlug), { ref: eventId }]);
  for (const id of asArray(eventById(d, eventId)?.figureIds)) {
    if (typeof id === 'string') next = ensureInRoster(next, eraSlug, id);
  }
  return next;
}
