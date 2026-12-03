'use client';

import * as Tabs from '@radix-ui/react-tabs';
import { ArrowDown, ArrowLeft, ArrowUp, LinkBreak, LinkSimple, PencilSimple, Plus, Trash } from '@phosphor-icons/react';
import { json } from '@codemirror/lang-json';
import CodeMirror from '@uiw/react-codemirror';
import { useRouter, useSearchParams } from 'next/navigation';
import { useEffect, useMemo, useState } from 'react';

import { DeleteEventDialog, EventSheet, eventRow } from '@/components/events';
import { LocalizedField } from '@/components/fields';
import { GuardedLink } from '@/components/guarded-link';
import { MediaSlot } from '@/components/media';
import { STAGED, stage } from '@/components/stage';
import { Button, Chip, ConfirmDialog, Dialog, Empty, IconButton, toast } from '@/components/ui';
import * as D from '@/lib/content/draft';
import { applyEraText } from '@/lib/content/forms';
import { asArray, isObject, localized, sourceOf, str, titleOf, type JsonObject } from '@/lib/content/types';
import { MediaManifest } from '@/lib/media/media-manifest';
import { useDraft, useDraftStore } from '@/state/draft-store';
import { confirmDiscardUnstaged, useUnsaved } from '@/state/unsaved';
import { useValidation } from '@/state/validation';

import { DraftGate } from './gate';

export function EraScreen() {
  const slug = useSearchParams().get('slug') ?? '';
  return (
    <DraftGate>
      <EraEditor key={slug} slug={slug} />
    </DraftGate>
  );
}

type Tab = 'guided' | 'events' | 'images' | 'raw';

/** Edits content/eras/<slug>.json: a guided bilingual form, the era's events,
 * its images, and the raw JSON (everything else). */
export function EraEditor({ slug }: { slug: string }) {
  const draft = useDraft();
  const router = useRouter();
  const path = D.PATHS.era(slug);
  const text = draft.files[path];
  const { result } = useValidation();
  const [tab, setTab] = useState<Tab>('guided');
  const [confirmDelete, setConfirmDelete] = useState(false);

  if (text === undefined) {
    return (
      <Empty>
        <p>
          <code>{slug || '(no slug)'}</code> isn’t in the loaded draft.
        </p>
        <p style={{ marginTop: 'var(--space-3)' }}>
          <GuardedLink href="/eras/">Back to Content</GuardedLink>
        </p>
      </Empty>
    );
  }
  const era = D.eraBySlug(draft, slug);
  const issues = (result?.issues ?? []).filter((i) => i.file === `${slug}.json`);
  const eventCount = D.eventIdsByEra(draft)[slug]?.length ?? 0;

  const changeTab = (t: string) => {
    if (confirmDiscardUnstaged()) setTab(t as Tab);
  };

  return (
    <>
      <header className="page-head">
        <div style={{ minWidth: 0 }}>
          <GuardedLink href="/eras/" className="back-link">
            <ArrowLeft size={14} aria-hidden /> Content
          </GuardedLink>
          <h1 className="wrap-any">{era ? titleOf(era, 'title', slug) : slug}</h1>
          <p className="row small muted" style={{ marginTop: 'var(--space-1)' }}>
            <code>{slug}</code>
            {era?.draft === true && <Chip tone="accent">Draft</Chip>}
            <Chip tone={D.changeKind(draft, path) === 'added' ? 'info' : undefined}>{eventCount} events</Chip>
          </p>
        </div>
        <span className="spacer" />
        <IconButton label="Delete era" tone="danger" onClick={() => setConfirmDelete(true)}>
          <Trash size={18} />
        </IconButton>
      </header>

      {issues.length > 0 && (
        <div className="notice" data-tone="danger" role="alert" style={{ marginBottom: 'var(--space-5)' }}>
          <ul>
            {issues.map((i, n) => (
              <li key={n} className="wrap-any">
                {i.message}
              </li>
            ))}
          </ul>
        </div>
      )}

      <Tabs.Root value={tab} onValueChange={changeTab}>
        <Tabs.List className="tabs-list" aria-label="Era editor">
          <Tabs.Trigger value="guided">Text</Tabs.Trigger>
          <Tabs.Trigger value="events">Events</Tabs.Trigger>
          <Tabs.Trigger value="images">Images</Tabs.Trigger>
          <Tabs.Trigger value="raw">Raw JSON</Tabs.Trigger>
        </Tabs.List>
        <Tabs.Content value="guided" className="tabs-panel">{era ? <GuidedTab slug={slug} era={era} /> : <InvalidJson />}</Tabs.Content>
        <Tabs.Content value="events" className="tabs-panel">{era ? <EventsTab slug={slug} era={era} /> : <InvalidJson />}</Tabs.Content>
        <Tabs.Content value="images" className="tabs-panel">{era ? <ImagesTab era={era} /> : <InvalidJson />}</Tabs.Content>
        <Tabs.Content value="raw" className="tabs-panel">
          <RawTab path={path} text={text} />
        </Tabs.Content>
      </Tabs.Root>

      <ConfirmDialog
        open={confirmDelete}
        onOpenChange={setConfirmDelete}
        title="Delete era"
        typeToConfirm={slug}
        onConfirm={() => {
          if (stage((d) => D.deleteEra(d, slug), `Era ${slug} deleted (staged).`)) {
            useUnsaved.setState({ dirty: {} });
            router.push('/eras/');
          }
        }}
      >
        <p>
          This permanently removes <code>content/eras/{slug}.json</code> and its <code>index.json</code> entry.
        </p>
        {eventCount > 0 && <p>Its {eventCount} events are kept, as standalone events — they will need a dated year and a hero image to pass validation.</p>}
      </ConfirmDialog>
    </>
  );
}

function InvalidJson() {
  return <Empty>This era’s JSON doesn’t parse right now — fix it in Raw JSON first.</Empty>;
}

function useDirtyFlag(id: string) {
  const [dirty, setDirtyLocal] = useState(false);
  const setDirty = useUnsaved((s) => s.setDirty);
  useEffect(() => setDirty(id, dirty), [id, dirty, setDirty]);
  useEffect(() => () => setDirty(id, false), [id, setDirty]);
  return [dirty, setDirtyLocal] as const;
}

function GuidedTab({ slug, era }: { slug: string; era: JsonObject }) {
  const seed = () => ({
    draft: era.draft === true,
    title: localized(era, 'title'),
    kicker: localized(era, 'kicker'),
    subtitle: localized(era, 'subtitle'),
    overview: localized(era, 'overview'),
  });
  const [form, setForm] = useState(seed);
  const [dirty, setDirty] = useDirtyFlag('era-guided');
  // Re-seed when the file changes elsewhere (Events / Raw tabs) and nothing is pending here.
  useEffect(() => {
    if (!dirty) setForm(seed());
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [era]);
  const set = <K extends keyof ReturnType<typeof seed>>(k: K) => (v: ReturnType<typeof seed>[K]) => {
    setDirty(true);
    setForm((f) => ({ ...f, [k]: v }));
  };
  const save = () => {
    const ok = stage((d) => D.updateEra(d, slug, (e) => applyEraText(e, form)));
    if (ok) setDirty(false);
  };
  return (
    <div className="stack-lg">
      <label className="check">
        <input type="checkbox" checked={form.draft} onChange={(e) => set('draft')(e.target.checked)} />
        <span className="check-text">
          <span>Draft</span>
          <span className="hint">Still valid content, but left out of the next publish — installed apps never receive it over the air.</span>
        </span>
      </label>
      <LocalizedField label="Title" value={form.title} onChange={set('title')} viRequired />
      <LocalizedField label="Kicker" value={form.kicker} onChange={set('kicker')} />
      <LocalizedField label="Subtitle" value={form.subtitle} onChange={set('subtitle')} />
      <LocalizedField label="Overview" value={form.overview} onChange={set('overview')} rows={6} />
      <p className="hint">Characters, citations and everything else not covered by the Events or Images tabs are edited in Raw JSON.</p>
      <div className="form-actions">
        <Button variant="primary" onClick={save} disabled={!dirty}>
          Stage changes
        </Button>
        {dirty && <span className="small muted">Unstaged edits</span>}
      </div>
    </div>
  );
}

function EventsTab({ slug, era }: { slug: string; era: JsonObject }) {
  const draft = useDraft();
  const events = D.resolvedEraEvents(draft, era);
  const standalone = D.standaloneEvents(draft);
  const [sheet, setSheet] = useState<{ eventId?: string; initial?: JsonObject } | null>(null);
  const [deleting, setDeleting] = useState<{ id: string; title: string } | null>(null);
  const [picking, setPicking] = useState(false);

  return (
    <div className="stack">
      <div className="row" style={{ justifyContent: 'flex-end' }}>
        <Button disabled={standalone.length === 0} onClick={() => setPicking(true)}>
          <LinkSimple size={16} /> Add existing event ({standalone.length} standalone)
        </Button>
        <Button variant="primary" onClick={() => setSheet({})}>
          <Plus size={16} /> Add event
        </Button>
      </div>
      {events.length === 0 ? (
        <Empty>No events yet.</Empty>
      ) : (
        <ol className="ledger" aria-label="Events in reading order">
          {events.map((e, i) => {
            const r = eventRow(e);
            const last = events.length <= 1;
            return (
              <li key={r.id}>
                <div className="ledger-row">
                  <span className="ledger-index">{i + 1}</span>
                  <div className="ledger-main">
                    <span className="ledger-title">{r.title}</span>
                    <span className="ledger-sub">
                      {r.year} · {r.kind} · <span className="mono">{r.id}</span>
                    </span>
                  </div>
                  <span className="ledger-actions">
                    <IconButton label={`Move ${r.title} up`} disabled={i === 0} onClick={() => stage((d) => D.reorderEvent(d, slug, r.id, i - 1), null)}>
                      <ArrowUp size={16} />
                    </IconButton>
                    <IconButton label={`Move ${r.title} down`} disabled={i === events.length - 1} onClick={() => stage((d) => D.reorderEvent(d, slug, r.id, i + 1), null)}>
                      <ArrowDown size={16} />
                    </IconButton>
                    <IconButton label={`Edit ${r.title}`} onClick={() => setSheet({ eventId: r.id, initial: e })}>
                      <PencilSimple size={16} />
                    </IconButton>
                    <IconButton
                      label={last ? 'An era keeps at least one event' : `Remove ${r.title} from this era (it becomes standalone)`}
                      disabled={last}
                      onClick={() => stage((d) => D.removeEventFromEra(d, r.id), `“${r.title}” is now a standalone event (it needs a dated year and a hero image).`)}
                    >
                      <LinkBreak size={16} />
                    </IconButton>
                    <IconButton label={`Delete ${r.title} permanently`} tone="danger" onClick={() => setDeleting({ id: r.id, title: r.title })}>
                      <Trash size={16} />
                    </IconButton>
                  </span>
                </div>
              </li>
            );
          })}
        </ol>
      )}
      <EventSheet open={sheet !== null} onOpenChange={(o) => !o && setSheet(null)} eraSlug={slug} eventId={sheet?.eventId} initial={sheet?.initial} />
      {deleting && <DeleteEventDialog open onOpenChange={(o) => !o && setDeleting(null)} eventId={deleting.id} title={deleting.title} />}
      <Dialog open={picking} onOpenChange={setPicking} title="Add a standalone event to this era">
        <ul className="ledger">
          {standalone.map((e) => {
            const r = eventRow(e);
            return (
              <li key={r.id}>
                <button
                  type="button"
                  className="ledger-row ledger-btn"
                  style={{ flexDirection: 'row', width: '100%', boxSizing: 'border-box' }}
                  onClick={() => {
                    setPicking(false);
                    stage((d) => D.moveEventToEra(d, r.id, slug), `“${r.title}” added to this era (staged).`);
                  }}
                >
                  <span className="ledger-main">
                    <span className="ledger-title">{r.title}</span>
                    <span className="ledger-sub">
                      {r.year} · <span className="mono">{r.id}</span>
                    </span>
                  </span>
                </button>
              </li>
            );
          })}
        </ul>
      </Dialog>
    </div>
  );
}

function ImagesTab({ era }: { era: JsonObject }) {
  const draft = useDraft();
  const manifest = useMemo(() => MediaManifest.fromJson(draft.files[D.PATHS.mediaManifest]), [draft]);
  const layers = isObject(era.scene) ? asArray(era.scene.layers) : [];
  const events = D.resolvedEraEvents(draft, era);
  return (
    <div className="stack-lg">
      <MediaSlot label="Cover" path={sourceOf(era.cover)} manifest={manifest} />
      {layers.length > 0 && (
        <section className="form-section">
          <h3>Scene layers</h3>
          {layers.map((l, i) => {
            const layer = isObject(l) ? l : {};
            const src = sourceOf(layer);
            const video = str(layer, 'video');
            return (
              <div key={i} className="stack">
                {src ? (
                  <MediaSlot label={`Layer ${i + 1} — ${str(layer, 'role') ?? str(layer, 'id') ?? ''}`} path={src} manifest={manifest} size={112} />
                ) : (
                  <p className="small muted">
                    Layer {i + 1} — {str(layer, 'type') ?? 'layer'} (no image, e.g. particles or gradient)
                  </p>
                )}
                {video && <MediaSlot label={`Layer ${i + 1} — video`} path={video} manifest={manifest} size={112} />}
              </div>
            );
          })}
        </section>
      )}
      {events.length > 0 && (
        <section className="form-section">
          <h3>Event heroes</h3>
          {events.map((e) => {
            const label = titleOf(e, 'title', String(e.id ?? ''));
            return e.hero != null ? (
              <MediaSlot key={String(e.id)} label={label} path={sourceOf(e.hero)} manifest={manifest} size={112} />
            ) : (
              <p key={String(e.id)} className="small muted">
                {label} — no hero image
              </p>
            );
          })}
        </section>
      )}
    </div>
  );
}

/** Raw JSON, always derived from the current draft. apps/admin seeded this
 * once, so staging it after an Events-tab change silently reverted that
 * change (bug B1); here an edit remembers the text it started from, and if
 * the file changes underneath, the admin chooses. */
function RawTab({ path, text }: { path: string; text: string }) {
  const [edit, setEdit] = useState<{ value: string; base: string } | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [, setDirty] = useDirtyFlag('era-raw');
  useEffect(() => setDirty(edit !== null && edit.value !== edit.base), [edit, setDirty]);

  const value = edit?.value ?? text;
  const stale = edit !== null && edit.base !== text;
  const save = () => {
    const refused = stageRaw(path, value);
    if (refused) setError(refused);
    else {
      setError(null);
      setEdit(null);
      toast(STAGED);
    }
  };
  return (
    <div className="stack">
      {stale && (
        <div className="notice" data-tone="accent" role="alert">
          <span style={{ flex: 1 }}>This file changed since you started editing here (another tab staged a change).</span>
          <Button size="sm" onClick={() => setEdit(null)}>
            Reload
          </Button>
          <Button size="sm" onClick={() => setEdit({ value: edit.value, base: text })}>
            Keep my text
          </Button>
        </div>
      )}
      {error && (
        <p className="small danger-text" role="alert">
          {error}
        </p>
      )}
      <div className="code-wrap">
        <CodeMirror
          value={value}
          extensions={[json()]}
          basicSetup={{ lineNumbers: true, foldGutter: true, highlightActiveLine: true }}
          onChange={(v) => setEdit((e) => ({ value: v, base: e?.base ?? text }))}
          aria-label="Era JSON"
        />
      </div>
      <div className="form-actions">
        <Button variant="primary" onClick={save} disabled={edit === null || stale}>
          Stage changes
        </Button>
        {edit !== null && (
          <Button variant="ghost" onClick={() => setEdit(null)}>
            Discard edits
          </Button>
        )}
      </div>
    </div>
  );
}

/** Stages raw text; returns the parse error (with line/column) if invalid. */
export function stageRaw(path: string, value: string): string | null {
  return stageOrMessage((d) => D.editFile(d, path, value));
}

function stageOrMessage(op: (d: D.Draft) => D.Draft): string | null {
  const refused = useDraftStore.getState().apply(op);
  return refused ? `Invalid JSON: ${refused}` : null;
}
