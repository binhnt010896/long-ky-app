'use client';

import { useMemo, useState } from 'react';

import * as D from '@/lib/content/draft';
import { EVENT_FORM_KEYS, citationValue, keepShape, locValue, mergeManaged, yearValue } from '@/lib/content/edit';
import { asObject, localized, objects, sourceOf, str, viTitleOf, type JsonObject, type Localized } from '@/lib/content/types';
import { MediaManifest } from '@/lib/media/media-manifest';
import { defaultHeroPath, heroRef } from '@/lib/media/media-refs';
import { NarrationIndex } from '@/lib/media/narration';
import { useDraft } from '@/state/draft-store';

import {
  AnniversaryField,
  CitationField,
  EventYearField,
  LocalizedField,
  MultiPicker,
  citationFromJson,
  emptyLocalized,
  hasText,
  type Anniversary,
  type CitationValue,
  type EventYear,
} from './fields';
import { MediaSlot } from './media';
import { NarrationPanel } from './narration';
import { stage } from './stage';
import { Button, ConfirmDialog, Dialog } from './ui';

const KINDS = [
  { id: 'historical', label: 'Historical — recorded as fact' },
  { id: 'semi-historical', label: 'Semi-historical — recorded but disputed or embellished' },
  { id: 'legend', label: 'Legend — folk account' },
];

function yearFrom(o: unknown): EventYear {
  const y = asObject(o);
  return {
    display: localized(y, 'display'),
    value: typeof y.value === 'number' ? y.value : null,
    approximate: y.approximate === true,
  };
}

function anniversaryFrom(o: unknown): Anniversary | null {
  const a = asObject(o);
  if (typeof a.month !== 'number') return null;
  return { month: a.month, day: typeof a.day === 'number' ? a.day : 0, calendar: a.calendar === 'lunar' ? 'lunar' : 'solar' };
}

export interface EventForm {
  title: Localized;
  summary: Localized;
  body: Localized;
  details: Localized;
  kind: string;
  year: EventYear;
  anniversary: Anniversary | null;
  citation: CitationValue;
  hasQuote: boolean;
  quote: Localized;
  attribution: Localized;
  figures: string[];
  related: string[];
}

/** The form's starting state for an event (or a blank one). */
export function eventFormFromJson(init: JsonObject): EventForm {
  const pq = asObject(init.pullQuote);
  return {
    title: localized(init, 'title'),
    summary: localized(init, 'summary'),
    body: localized(init, 'body'),
    details: localized(init, 'details'),
    kind: str(init, 'kind') ?? 'historical',
    year: yearFrom(init.year),
    anniversary: anniversaryFrom(init.anniversary),
    citation: citationFromJson(init.citation),
    hasQuote: init.pullQuote != null,
    quote: localized(pq, 'text'),
    attribution: localized(pq, 'attribution'),
    figures: Array.isArray(init.figureIds) ? (init.figureIds as string[]) : [],
    related: Array.isArray(init.relatedEventIds) ? (init.relatedEventIds as string[]) : [],
  };
}

/** An id list: untouched → exactly as it was (even an empty `[]`); edited to
 * empty → removed; otherwise the new list. */
function listField(key: string, original: unknown, next: string[]): JsonObject {
  const same = Array.isArray(original) && original.length === next.length && original.every((v, i) => v === next[i]);
  if (same) return { [key]: original };
  return next.length ? { [key]: next } : {};
}

/** The form-managed fields to write, shaped like [init] so an untouched
 * save diffs as nothing (merged with mergeManaged / EVENT_FORM_KEYS). */
export function eventFieldsFromForm(init: JsonObject, f: EventForm, hero: JsonObject | null): JsonObject {
  const pq = asObject(init.pullQuote);
  return {
    kind: f.kind,
    year: yearValue(init.year, f.year),
    ...(f.anniversary ? { anniversary: keepShape(init.anniversary, { ...f.anniversary }) } : {}),
    title: locValue(init.title, f.title),
    summary: locValue(init.summary, f.summary),
    ...(hasText(f.body) ? { body: locValue(init.body, f.body) } : {}),
    ...(hasText(f.details) ? { details: locValue(init.details, f.details) } : {}),
    citation: citationValue(init.citation, f.citation),
    ...(f.hasQuote
      ? {
          pullQuote: keepShape(init.pullQuote, {
            text: locValue(pq.text, f.quote),
            ...(hasText(f.attribution) ? { attribution: locValue(pq.attribution, f.attribution) } : {}),
          }),
        }
      : {}),
    ...listField('figureIds', init.figureIds, f.figures),
    ...listField('relatedEventIds', init.relatedEventIds, f.related),
    ...(hero ? { hero } : {}),
  };
}

/**
 * Add or edit one event — in an era, or standalone (eraSlug null). The id
 * comes from the vi title and is locked as soon as the event exists (it's
 * public: app links, the quiz, analytics). In an era, choosing someone off
 * the roster adds them; a standalone event may only feature people on some
 * era's roster, and needs a dated year and a hero image.
 */
export function EventSheet({
  open,
  onOpenChange,
  eraSlug,
  eventId,
  initial,
}: {
  open: boolean;
  onOpenChange: (o: boolean) => void;
  eraSlug: string | null;
  eventId?: string;
  initial?: JsonObject;
}) {
  if (!open) return null;
  return <EventSheetBody onOpenChange={onOpenChange} eraSlug={eraSlug} eventId={eventId} initial={initial} />;
}

function EventSheetBody({
  onOpenChange,
  eraSlug,
  eventId,
  initial,
}: {
  onOpenChange: (o: boolean) => void;
  eraSlug: string | null;
  eventId?: string;
  initial?: JsonObject;
}) {
  const draft = useDraft();
  const isNew = eventId === undefined;
  const standalone = eraSlug === null;
  const init = initial ?? {};

  const [id, setId] = useState(eventId ?? '');
  const [idEdited, setIdEdited] = useState(false);
  const [title, setTitle] = useState(localized(init, 'title'));
  const [summary, setSummary] = useState(localized(init, 'summary'));
  const [body, setBody] = useState(localized(init, 'body'));
  const [details, setDetails] = useState(localized(init, 'details'));
  const [kind, setKind] = useState(str(init, 'kind') ?? 'historical');
  const [year, setYear] = useState<EventYear>(() => yearFrom(init.year));
  const [anniversary, setAnniversary] = useState<Anniversary | null>(() => anniversaryFrom(init.anniversary));
  const [citation, setCitation] = useState(() => citationFromJson(init.citation));
  const pq = asObject(init.pullQuote);
  const [hasQuote, setHasQuote] = useState(init.pullQuote != null);
  const [quote, setQuote] = useState(localized(pq, 'text'));
  const [attribution, setAttribution] = useState(localized(pq, 'attribution'));
  const [figures, setFigures] = useState<string[]>(() => (Array.isArray(init.figureIds) ? (init.figureIds as string[]) : []));
  const [related, setRelated] = useState<string[]>(() => (Array.isArray(init.relatedEventIds) ? (init.relatedEventIds as string[]) : []));
  const [addHero, setAddHero] = useState(false);
  const [heroPath, setHeroPath] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [dirty, setDirty] = useState(false);
  const [confirmClose, setConfirmClose] = useState(false);
  const touch = <T,>(f: (v: T) => void) => (v: T) => {
    setDirty(true);
    f(v);
  };

  const onRoster = useMemo(() => D.peopleOnAnyRoster(draft), [draft]);
  const peopleOptions = useMemo(
    () =>
      D.people(draft)
        .filter((p) => !standalone || onRoster.has(String(p.id)) || figures.includes(String(p.id)))
        .map((p) => ({ id: String(p.id), label: viTitleOf(p, 'name', String(p.id)), sub: String(p.id) })),
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [draft, standalone, onRoster],
  );
  const eventOptions = useMemo(
    () =>
      D.events(draft)
        .filter((e) => e.id !== eventId)
        .map((e) => ({ id: String(e.id), label: viTitleOf(e, 'title', String(e.id)), sub: String(e.id) })),
    [draft, eventId],
  );
  const eraNeighbours = eraSlug ? (D.eventIdsByEra(draft)[eraSlug] ?? []).filter((x) => x !== eventId) : [];
  const manifest = useMemo(() => MediaManifest.fromJson(draft.files[D.PATHS.mediaManifest]), [draft]);
  const narration = useMemo(() => NarrationIndex.fromJson(draft.files[D.PATHS.narrationJobs]), [draft]);
  const existingHero = !isNew && init.hero != null ? init.hero : null;

  const onTitle = (v: typeof title) => {
    setDirty(true);
    setTitle(v);
    if (isNew && !idEdited) setId(D.suggestId(v.vi));
  };

  const close = () => (dirty ? setConfirmClose(true) : onOpenChange(false));

  const save = () => {
    const cleanId = id.trim();
    if (!cleanId || !title.vi.trim() || !citation.work.trim()) {
      setError('Id, title (vi) and a citation work are required.');
      return;
    }
    if (isNew && !/^[a-z0-9]+(-[a-z0-9]+)*$/.test(cleanId)) {
      setError('Use lowercase letters, digits and single hyphens in the id.');
      return;
    }
    const hero = existingHero ? (existingHero as JsonObject) : addHero && heroPath.trim() ? heroRef(cleanId, heroPath.trim()) : null;
    const event = eventFieldsFromForm(init, { title, summary, body, details, kind, year, anniversary, citation, hasQuote, quote, attribution, figures, related }, hero);
    const ok = stage((d) => {
      let next = d;
      if (eraSlug) for (const p of figures) next = D.ensureInRoster(next, eraSlug, p);
      if (isNew) next = eraSlug ? D.addEvent(next, eraSlug, cleanId, event) : D.addStandaloneEvent(next, cleanId, event);
      else next = D.updateEvent(next, eventId!, (e) => mergeManaged(e, event, EVENT_FORM_KEYS));
      return next;
    }, isNew ? `Event “${title.vi}” staged.` : 'Event changes staged.');
    if (ok) onOpenChange(false);
  };

  return (
    <>
      <Dialog
        open
        variant="sheet"
        onOpenChange={(o) => (o ? null : close())}
        title={isNew ? (standalone ? 'New standalone event' : 'New event') : 'Edit event'}
        description={standalone ? 'Standalone — listed by no era.' : `In era ${eraSlug}.`}
        footer={
          <>
            {error && (
              <p className="small danger-text" role="alert" style={{ marginRight: 'auto' }}>
                {error}
              </p>
            )}
            <Button onClick={close}>Cancel</Button>
            <Button variant="primary" onClick={save}>
              {isNew ? 'Create' : 'Stage changes'}
            </Button>
          </>
        }
      >
        <div className="field">
          <label htmlFor="event-id">Id</label>
          <input
            id="event-id"
            className="input input-mono"
            value={id}
            disabled={!isNew}
            onChange={(e) => {
              setDirty(true);
              setIdEdited(true);
              setId(e.target.value);
            }}
          />
          <span className="hint">
            {isNew
              ? 'Also becomes the event’s slug. Locked once created: it’s used in app links, the quiz and analytics.'
              : 'Locked: used in app links, the quiz and analytics.'}
          </span>
        </div>
        <LocalizedField label="Title" value={title} onChange={onTitle} viRequired />
        <LocalizedField label="Summary" value={summary} onChange={touch(setSummary)} rows={2} />
        <LocalizedField label="Body" value={body} onChange={touch(setBody)} rows={4} />
        <LocalizedField label="Details" value={details} onChange={touch(setDetails)} rows={4} />
        <div className="field">
          <label htmlFor="event-kind">Kind</label>
          <select id="event-kind" className="select" value={kind} onChange={(e) => touch(setKind)(e.target.value)}>
            {KINDS.map((k) => (
              <option key={k.id} value={k.id}>
                {k.label}
              </option>
            ))}
          </select>
        </div>
        <div className="form-section">
          <h3>When</h3>
          <EventYearField value={year} onChange={touch(setYear)} />
          <AnniversaryField value={anniversary} onChange={touch(setAnniversary)} />
        </div>
        <div className="form-section">
          <h3>Source</h3>
          <CitationField label="Citation" value={citation} onChange={touch(setCitation)} />
          <label className="check">
            <input type="checkbox" checked={hasQuote} onChange={(e) => touch(setHasQuote)(e.target.checked)} />
            <span>Pull quote</span>
          </label>
          {hasQuote && (
            <>
              <LocalizedField label="Quote" value={quote} onChange={touch(setQuote)} rows={2} />
              <LocalizedField label="Attribution" value={attribution} onChange={touch(setAttribution)} />
            </>
          )}
        </div>
        <div className="form-section">
          <h3>Links</h3>
          <MultiPicker
            label="Figures"
            hint={standalone ? 'Only people on at least one era’s roster — each chip has to open a page.' : 'Picking someone not on this era’s roster adds them to it.'}
            options={peopleOptions}
            selected={figures}
            onChange={touch(setFigures)}
            placeholder="Search people…"
          />
          <MultiPicker
            label="Related events"
            hint={standalone ? 'Any event. Search to find one.' : 'Any event — this era’s are suggested; search for others.'}
            options={eventOptions}
            selected={related}
            suggestions={eraNeighbours}
            onChange={touch(setRelated)}
            placeholder="Search events…"
          />
        </div>
        {!isNew && <NarrationPanel clip={narration.clipFor('events', eventId!)} />}
        <div className="form-section">
          <h3>Hero image</h3>
          {existingHero ? (
            <MediaSlot label="Hero image" path={sourceOf(existingHero)} manifest={manifest} />
          ) : (
            <>
              <label className="check">
                <input
                  type="checkbox"
                  checked={addHero}
                  onChange={(e) => {
                    setDirty(true);
                    setAddHero(e.target.checked);
                    if (e.target.checked && !heroPath) setHeroPath(defaultHeroPath(id, eraSlug));
                  }}
                />
                <span className="check-text">
                  <span>{standalone ? 'Hero image (required for a standalone event)' : 'Create a hero image slot'}</span>
                  <span className="hint">Creates the slot. Stage, then edit this event again to upload the picture.</span>
                </span>
              </label>
              {addHero && (
                <div className="field">
                  <label htmlFor="hero-path">Source path in long-ky-sources</label>
                  <input id="hero-path" className="input input-mono" value={heroPath} onChange={(e) => touch(setHeroPath)(e.target.value)} />
                  <span className="hint">Where the original goes once uploaded (a .png or .jpg).</span>
                </div>
              )}
            </>
          )}
        </div>
      </Dialog>
      <ConfirmDialog
        open={confirmClose}
        onOpenChange={setConfirmClose}
        title="Discard these edits?"
        confirmLabel="Discard"
        onConfirm={() => onOpenChange(false)}
      >
        <p>The event has edits that aren’t staged yet.</p>
      </ConfirmDialog>
    </>
  );
}

/** Permanent delete, listing exactly what else changes; type the id to confirm. */
export function DeleteEventDialog({
  open,
  onOpenChange,
  eventId,
  title,
}: {
  open: boolean;
  onOpenChange: (o: boolean) => void;
  eventId: string;
  title: string;
}) {
  const draft = useDraft();
  const refs = open ? D.referencesTo(draft, eventId) : null;
  return (
    <ConfirmDialog
      open={open}
      onOpenChange={onOpenChange}
      title={`Delete “${title}”`}
      typeToConfirm={eventId}
      confirmLabel="Delete permanently"
      onConfirm={() => stage((d) => D.deleteEvent(d, eventId), `Event “${title}” deleted (staged).`)}
    >
      <p>
        This permanently removes event <code>{eventId}</code>. To keep it, use <strong>Remove from era</strong> instead — it becomes a standalone event.
      </p>
      {refs && (refs.eraSlug || refs.relatedFrom.length > 0 || refs.streets.length > 0) && (
        <div className="notice" data-tone="danger">
          <ul>
            {refs.eraSlug && <li>Removed from era: {refs.eraSlug}</li>}
            {refs.relatedFrom.length > 0 && <li>Also removed from “Related events” on: {refs.relatedFrom.join(', ')}</li>}
            {refs.streets.map((s) => (
              <li key={`${s.file}:${s.streetId}`}>
                {s.losesLastTarget ? `Street “${s.name}” names only this event — the street is removed too.` : `Street “${s.name}” loses this as one of its targets.`}
              </li>
            ))}
          </ul>
        </div>
      )}
    </ConfirmDialog>
  );
}

/** Event list row data shared by the era Events tab and the Events screen. */
export function eventRow(e: JsonObject) {
  const id = String(e.id);
  const yearVi = str(asObject(e.year).display, 'vi') ?? '';
  return { id, title: viTitleOf(e, 'title', id), year: yearVi, kind: str(e, 'kind') ?? '' };
}

export { emptyLocalized, objects };
