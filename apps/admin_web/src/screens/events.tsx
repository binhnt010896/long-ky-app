'use client';

import * as Menu from '@radix-ui/react-dropdown-menu';
import { ArrowsLeftRight, LinkBreak, PencilSimple, Plus, Trash } from '@phosphor-icons/react';
import { useRouter, useSearchParams } from 'next/navigation';
import { useEffect, useMemo, useState } from 'react';

import { DeleteEventDialog, EventSheet, eventRow } from '@/components/events';
import { NarrationBadge } from '@/components/narration';
import { stage } from '@/components/stage';
import { Button, Chip, Empty, IconButton } from '@/components/ui';
import * as D from '@/lib/content/draft';
import { searchKey } from '@/lib/content/slugify';
import type { JsonObject } from '@/lib/content/types';
import { NarrationIndex } from '@/lib/media/narration';
import { useDraft } from '@/state/draft-store';

import { DraftGate } from './gate';

export const ALL = '*';
export const STANDALONE = '~standalone';

export function EventsScreen() {
  return (
    <DraftGate>
      <EventsList />
    </DraftGate>
  );
}

/** Every event once (the registry). Filter by era / standalone / text; create
 * a standalone event; edit; move into or out of an era; delete for good. */
function EventsList() {
  const draft = useDraft();
  const router = useRouter();
  const params = useSearchParams();
  const [scope, setScope] = useState(ALL);
  const [query, setQuery] = useState('');
  const [sheet, setSheet] = useState<{ eraSlug: string | null; eventId?: string; initial?: JsonObject } | null>(null);
  const [deleting, setDeleting] = useState<{ id: string; title: string } | null>(null);

  const byEra = D.eventIdsByEra(draft);
  const eraOf = useMemo(() => {
    const m = new Map<string, string>();
    for (const [slug, ids] of Object.entries(byEra)) for (const id of ids) m.set(id, slug);
    return m;
  }, [byEra]);
  const eraSlugs = Object.keys(byEra).sort();
  const events = D.events(draft);
  const standaloneCount = events.filter((e) => !eraOf.has(String(e.id))).length;
  const narration = useMemo(() => NarrationIndex.fromJson(draft.files[D.PATHS.narrationJobs]), [draft]);

  // ?id=<event> (from ⌘K or a validation link) opens that event.
  const focus = params.get('id');
  useEffect(() => {
    if (!focus) return;
    const e = D.eventById(draft, focus);
    if (e) setSheet({ eraSlug: eraOf.get(focus) ?? null, eventId: focus, initial: e });
    router.replace('/events/');
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [focus]);

  const q = searchKey(query.trim());
  const shown = events.filter((e) => {
    const id = String(e.id);
    const inScope = scope === ALL || (scope === STANDALONE ? !eraOf.has(id) : eraOf.get(id) === scope);
    return inScope && (!q || searchKey(haystack(e)).includes(q));
  });

  return (
    <>
      <header className="page-head">
        <div>
          <h1>Events</h1>
          <p className="lede">
            <span className="num">{events.length}</span> events, <span className="num">{standaloneCount}</span> standalone. An event lives here once; an era lists the ones it contains.
          </p>
        </div>
        <span className="spacer" />
        <Button variant="primary" onClick={() => setSheet({ eraSlug: null })}>
          <Plus size={16} /> New standalone event
        </Button>
      </header>
      <div className="row" style={{ marginBottom: 'var(--space-4)', alignItems: 'flex-end' }}>
        <div className="field" style={{ width: 260 }}>
          <label htmlFor="events-scope">Show</label>
          <select id="events-scope" className="select" value={scope} onChange={(e) => setScope(e.target.value)}>
            <option value={ALL}>All events</option>
            <option value={STANDALONE}>Standalone only ({standaloneCount})</option>
            {eraSlugs.map((s) => (
              <option key={s} value={s}>
                Era: {s}
              </option>
            ))}
          </select>
        </div>
        <div className="field" style={{ flex: 1, minWidth: 200 }}>
          <label htmlFor="events-search">Search</label>
          <input id="events-search" className="input" type="search" placeholder="Title, id or year…" value={query} onChange={(e) => setQuery(e.target.value)} />
        </div>
      </div>
      {shown.length === 0 ? (
        <Empty>No events match.</Empty>
      ) : (
        <ul className="ledger" aria-label="Events">
          {shown.map((e) => {
            const r = eventRow(e);
            const era = eraOf.get(r.id) ?? null;
            const eraCount = era ? (byEra[era]?.length ?? 0) : 0;
            return (
              <li key={r.id}>
                <div className="ledger-row">
                  <Chip tone={era ? undefined : 'accent'}>{era ?? 'Standalone'}</Chip>
                  <div className="ledger-main">
                    <span className="ledger-title">{r.title}</span>
                    <span className="ledger-sub">
                      {r.year} · {r.kind} · <span className="mono">{r.id}</span>
                    </span>
                  </div>
                  <span className="ledger-actions">
                    <NarrationBadge clip={narration.clipFor('events', r.id)} />
                    <IconButton label={`Edit ${r.title}`} onClick={() => setSheet({ eraSlug: era, eventId: r.id, initial: e })}>
                      <PencilSimple size={16} />
                    </IconButton>
                    <Menu.Root>
                      <Menu.Trigger asChild>
                        <button type="button" className="icon-btn" aria-label={era ? `Move ${r.title} to another era` : `Add ${r.title} to an era`}>
                          <ArrowsLeftRight size={16} />
                        </button>
                      </Menu.Trigger>
                      <Menu.Portal>
                        <Menu.Content className="menu" align="end" style={{ maxHeight: 360, overflow: 'auto' }}>
                          <div className="menu-label">{era ? 'Move to era' : 'Add to era'}</div>
                          {eraSlugs
                            .filter((s) => s !== era)
                            .map((s) => (
                              <Menu.Item key={s} className="menu-item" onSelect={() => stage((d) => D.moveEventToEra(d, r.id, s), `Moved to ${s} (staged).`)}>
                                {s}
                              </Menu.Item>
                            ))}
                        </Menu.Content>
                      </Menu.Portal>
                    </Menu.Root>
                    <IconButton
                      label={!era ? 'Already standalone' : eraCount <= 1 ? 'An era keeps at least one event' : `Remove ${r.title} from its era (it becomes standalone)`}
                      disabled={!era || eraCount <= 1}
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
        </ul>
      )}
      <EventSheet open={sheet !== null} onOpenChange={(o) => !o && setSheet(null)} eraSlug={sheet?.eraSlug ?? null} eventId={sheet?.eventId} initial={sheet?.initial} />
      {deleting && <DeleteEventDialog open onOpenChange={(o) => !o && setDeleting(null)} eventId={deleting.id} title={deleting.title} />}
    </>
  );
}

function haystack(e: JsonObject): string {
  const t = (e.title ?? {}) as Record<string, string>;
  const y = ((e.year as Record<string, unknown> | undefined)?.display ?? {}) as Record<string, string>;
  return `${t.vi ?? ''} ${t.en ?? ''} ${String(e.id)} ${y.vi ?? ''}`;
}
