'use client';

import * as Menu from '@radix-ui/react-dropdown-menu';
import { ArrowDown, ArrowUp, FolderSimplePlus, NotePencil, Plus, Trash, ArrowsLeftRight } from '@phosphor-icons/react';
import { useRouter, useSearchParams } from 'next/navigation';
import { useEffect, useMemo, useRef, useState } from 'react';

import {
  CitationField,
  HexColorField,
  LocalizedField,
  YearRangeField,
  citationToJson,
  emptyLocalized,
  isHexColor,
  type CitationValue,
  type YearRange,
} from '@/components/fields';
import { GuardedLink } from '@/components/guarded-link';
import { MediaSlot } from '@/components/media';
import { stage } from '@/components/stage';
import { AlertDialog, Button, Chip, ConfirmDialog, Dialog, Empty, IconButton } from '@/components/ui';
import * as D from '@/lib/content/draft';
import { locValue } from '@/lib/content/edit';
import { applyPeriodForm } from '@/lib/content/forms';
import { asObject, localized, sourceOf, titleOf, type JsonObject } from '@/lib/content/types';
import { MediaManifest } from '@/lib/media/media-manifest';
import { issuesByFile } from '@/lib/validation/validate-draft';
import { useDraft } from '@/state/draft-store';
import { confirmDiscardUnstaged, useUnsaved } from '@/state/unsaved';
import { useValidation } from '@/state/validation';

import { DraftGate } from './gate';

export const DEFAULT_ACCENT = '#5f8f74';

export function ContentScreen() {
  return (
    <DraftGate>
      <ContentTree />
    </DraftGate>
  );
}

/** Periods in `order`, their eras nested in global `order`. Selecting a period
 * edits it here; an era opens its own page. */
function ContentTree() {
  const draft = useDraft();
  const router = useRouter();
  const params = useSearchParams();
  const selected = params.get('period');
  const { result } = useValidation();
  const issues = useMemo(() => (result ? issuesByFile(result) : {}), [result]);
  const [newPeriod, setNewPeriod] = useState(false);
  const [newEraIn, setNewEraIn] = useState<string | null>(null);
  const detailRef = useScrollToDetail(selected);

  const periods = D.periodsInOrder(draft);
  const erasByPeriod = new Map<string, Array<[string, JsonObject]>>();
  for (const [slug, era] of D.eras(draft)) {
    const list = erasByPeriod.get(String(era.period)) ?? [];
    list.push([slug, era]);
    erasByPeriod.set(String(era.period), list);
  }
  for (const list of erasByPeriod.values()) list.sort(([, a], [, b]) => (Number(a.order) || 0) - (Number(b.order) || 0));

  // Eras whose period doesn't exist would otherwise vanish from the tree.
  const known = new Set(periods.map((p) => String(p.id)));
  const orphans = [...erasByPeriod].filter(([pid]) => !known.has(pid)).flatMap(([, list]) => list);

  const select = (id: string | null) => {
    if (id === selected || !confirmDiscardUnstaged()) return;
    router.replace(id ? `/eras/?period=${encodeURIComponent(id)}` : '/eras/');
  };

  return (
    <>
      <header className="page-head">
        <div>
          <h1>Content</h1>
          <p className="lede">Periods hold eras. Reorder with the arrows; open an era to edit its text, events and images.</p>
        </div>
        <span className="spacer" />
        <Button onClick={() => setNewPeriod(true)}>
          <FolderSimplePlus size={16} /> New period
        </Button>
      </header>
      <div className="workbench">
        <div className="workbench-list">
          <ul className="ledger" aria-label="Periods and eras">
            {periods.map((p, i) => {
              const id = String(p.id);
              const eras = erasByPeriod.get(id) ?? [];
              const label = titleOf(p, 'title', id);
              return (
                <li key={id} className="ledger-group">
                  <div className="ledger-row" data-selected={selected === id}>
                    <button type="button" className="ledger-btn" aria-pressed={selected === id} onClick={() => select(id)}>
                      <span className="ledger-title">{label}</span>
                      <span className="ledger-sub mono">
                        {id} · {eras.length} era{eras.length === 1 ? '' : 's'}
                      </span>
                    </button>
                    <span className="ledger-actions">
                      <IconButton label={`Move ${label} up`} disabled={i === 0} onClick={() => stage((d) => D.reorderPeriod(d, id, i - 1), null)}>
                        <ArrowUp size={16} />
                      </IconButton>
                      <IconButton label={`Move ${label} down`} disabled={i === periods.length - 1} onClick={() => stage((d) => D.reorderPeriod(d, id, i + 1), null)}>
                        <ArrowDown size={16} />
                      </IconButton>
                      <IconButton label={`Add era to ${label}`} onClick={() => setNewEraIn(id)}>
                        <Plus size={16} />
                      </IconButton>
                    </span>
                  </div>
                  {eras.length > 0 && (
                    <ul className="ledger-nested">
                      {eras.map(([slug, era], j) => (
                        <EraRow key={slug} slug={slug} era={era} index={j} count={eras.length} periods={periods} issues={issues[`${slug}.json`] ?? 0} />
                      ))}
                    </ul>
                  )}
                </li>
              );
            })}
            {orphans.length > 0 && (
              <li className="ledger-group">
                <div className="ledger-row">
                  <div className="ledger-main">
                    <span className="ledger-title danger-text">Eras with no period</span>
                    <span className="ledger-sub">Their period doesn’t exist. Move each one to a period.</span>
                  </div>
                </div>
                <ul className="ledger-nested">
                  {orphans.map(([slug, era], j) => (
                    <EraRow key={slug} slug={slug} era={era} index={j} count={orphans.length} periods={periods} issues={issues[`${slug}.json`] ?? 0} />
                  ))}
                </ul>
              </li>
            )}
          </ul>
        </div>
        <div className="workbench-detail" ref={detailRef}>
          {selected && periods.some((p) => p.id === selected) ? (
            <PeriodPane key={selected} periodId={selected} onDeleted={() => router.replace('/eras/')} />
          ) : selected ? (
            <Empty>Period “{selected}” was removed.</Empty>
          ) : (
            <Empty>Select a period to edit it.</Empty>
          )}
        </div>
      </div>
      <NewPeriodDialog
        open={newPeriod}
        onOpenChange={setNewPeriod}
        onCreated={(id) => router.replace(`/eras/?period=${encodeURIComponent(id)}`)}
      />
      {newEraIn && <NewEraDialog periodId={newEraIn} onClose={() => setNewEraIn(null)} onCreated={(slug) => router.push(`/era/?slug=${encodeURIComponent(slug)}`)} />}
    </>
  );
}

/** When the list and detail are stacked (narrow screens), bring the detail into view on selection. */
export function useScrollToDetail(selected: string | null) {
  const ref = useRef<HTMLDivElement>(null);
  const first = useRef(true);
  useEffect(() => {
    // Not on page load (a deep link): only when the admin picks something.
    if (first.current) {
      first.current = false;
      return;
    }
    if (selected && typeof window !== 'undefined' && window.innerWidth < 1280) {
      ref.current?.scrollIntoView({ block: 'start', behavior: window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' });
    }
  }, [selected]);
  return ref;
}

function EraRow({ slug, era, index, count, periods, issues }: { slug: string; era: JsonObject; index: number; count: number; periods: JsonObject[]; issues: number }) {
  const title = titleOf(era, 'title', slug);
  return (
    <li>
      <div className="ledger-row">
        {era.draft === true ? (
          <NotePencil size={16} aria-label="Draft" className="muted" style={{ flex: 'none' }} />
        ) : (
          <span style={{ width: 16, flex: 'none' }} />
        )}
        <GuardedLink href={`/era/?slug=${encodeURIComponent(slug)}`} className="ledger-btn" style={{ color: 'inherit', textDecoration: 'none' }}>
          <span className="ledger-title">{title}</span>
          <span className="ledger-sub mono">{slug}</span>
        </GuardedLink>
        {issues > 0 && <Chip tone="danger" title={`${issues} validation issue(s)`}>{issues}</Chip>}
        <span className="ledger-actions">
          <IconButton label={`Move ${title} up`} disabled={index === 0} onClick={() => stage((d) => D.nudgeEraOrder(d, slug, true), null)}>
            <ArrowUp size={14} />
          </IconButton>
          <IconButton label={`Move ${title} down`} disabled={index === count - 1} onClick={() => stage((d) => D.nudgeEraOrder(d, slug, false), null)}>
            <ArrowDown size={14} />
          </IconButton>
          <Menu.Root>
            <Menu.Trigger asChild>
              <button type="button" className="icon-btn" aria-label={`Move ${title} to another period`}>
                <ArrowsLeftRight size={14} />
              </button>
            </Menu.Trigger>
            <Menu.Portal>
              <Menu.Content className="menu" align="end">
                <div className="menu-label">Move to period</div>
                {periods.map((p) => (
                  <Menu.Item
                    key={String(p.id)}
                    className="menu-item"
                    disabled={p.id === era.period}
                    onSelect={() => stage((d) => D.moveEraToPeriod(d, slug, String(p.id)), `Moved to ${titleOf(p, 'title', String(p.id))} (staged).`)}
                  >
                    {titleOf(p, 'title', String(p.id))}
                  </Menu.Item>
                ))}
              </Menu.Content>
            </Menu.Portal>
          </Menu.Root>
        </span>
      </div>
    </li>
  );
}

function yearRangeOf(p: JsonObject): YearRange {
  const y = asObject(p.yearRange);
  return { display: localized(y, 'display'), startYear: Number(y.startYear) || 0, endYear: Number(y.endYear) || 0 };
}

function PeriodPane({ periodId, onDeleted }: { periodId: string; onDeleted: () => void }) {
  const draft = useDraft();
  const period = D.periods(draft).find((p) => p.id === periodId)!;
  const [title, setTitle] = useState(localized(period, 'title'));
  const [kicker, setKicker] = useState(localized(period, 'kicker'));
  const [subtitle, setSubtitle] = useState(localized(period, 'subtitle'));
  const [yearRange, setYearRange] = useState<YearRange>(() => yearRangeOf(period));
  const [yearEdited, setYearEdited] = useState(false);
  const [accent, setAccent] = useState(typeof period.accent === 'string' ? period.accent : DEFAULT_ACCENT);
  const [dirty, setDirtyLocal] = useState(false);
  const [blocked, setBlocked] = useState<string[] | null>(null);
  const [confirmDelete, setConfirmDelete] = useState(false);
  const setDirty = useUnsaved((s) => s.setDirty);
  const manifest = useMemo(() => MediaManifest.fromJson(draft.files[D.PATHS.mediaManifest]), [draft]);
  const touch = <T,>(f: (v: T) => void) => (v: T) => {
    setDirtyLocal(true);
    f(v);
  };
  useEffect(() => setDirty('period-pane', dirty), [dirty, setDirty]);
  useEffect(() => () => setDirty('period-pane', false), [setDirty]);

  const save = () => {
    if (!isHexColor(accent)) return;
    // An untouched year range is left exactly as it is.
    const ok = stage((d) => D.updatePeriod(d, periodId, (p) => applyPeriodForm(p, { title, kicker, subtitle, yearRange: yearEdited ? yearRange : null, accent })));
    if (ok) setDirtyLocal(false);
  };

  const askDelete = () => {
    const eras = D.erasInPeriod(draft, periodId);
    if (eras.length) setBlocked(eras);
    else setConfirmDelete(true);
  };

  return (
    <section className="stack-lg" aria-labelledby="period-h">
      <div className="row">
        <h2 id="period-h" className="mono" style={{ fontFamily: 'var(--font-mono)', fontSize: 'var(--text-lg)' }}>
          {periodId}
        </h2>
        <span className="spacer" />
        <IconButton label="Delete period" tone="danger" onClick={askDelete}>
          <Trash size={18} />
        </IconButton>
      </div>
      <LocalizedField label="Title" value={title} onChange={touch(setTitle)} viRequired />
      <LocalizedField label="Kicker" value={kicker} onChange={touch(setKicker)} />
      <LocalizedField label="Subtitle" value={subtitle} onChange={touch(setSubtitle)} />
      <YearRangeField
        value={yearRange}
        onChange={(v) => {
          setYearEdited(true);
          touch(setYearRange)(v);
        }}
      />
      <HexColorField label="Accent" value={accent} onChange={touch(setAccent)} />
      <MediaSlot label="Cover" path={sourceOf(period.cover)} manifest={manifest} />
      <div className="form-actions">
        <Button variant="primary" onClick={save} disabled={!dirty || !isHexColor(accent)}>
          Stage changes
        </Button>
        {dirty && <span className="small muted">Unstaged edits</span>}
      </div>
      <AlertDialog open={blocked !== null} onOpenChange={(o) => !o && setBlocked(null)} title="Can’t delete this period">
        <p>Move or delete these eras first: {blocked?.join(', ')}</p>
      </AlertDialog>
      <ConfirmDialog
        open={confirmDelete}
        onOpenChange={setConfirmDelete}
        title="Delete period"
        onConfirm={() => {
          if (stage((d) => D.deletePeriod(d, periodId), 'Period deleted (staged).')) {
            setDirtyLocal(false);
            onDeleted();
          }
        }}
      >
        <p>This period has no eras. Delete it?</p>
      </ConfirmDialog>
    </section>
  );
}

function NewPeriodDialog({ open, onOpenChange, onCreated }: { open: boolean; onOpenChange: (o: boolean) => void; onCreated: (id: string) => void }) {
  const [title, setTitle] = useState(emptyLocalized());
  const [kicker, setKicker] = useState(emptyLocalized());
  const [id, setId] = useState('');
  const [idEdited, setIdEdited] = useState(false);
  const close = (o: boolean) => {
    if (!o) {
      setTitle(emptyLocalized());
      setKicker(emptyLocalized());
      setId('');
      setIdEdited(false);
    }
    onOpenChange(o);
  };
  const create = () => {
    const clean = id.trim();
    if (!clean || !title.vi.trim()) return;
    const ok = stage(
      (d) =>
        D.addPeriod(d, {
          id: clean,
          title: locValue(undefined, title),
          kicker: locValue(undefined, kicker),
          yearRange: { display: { vi: '', en: '' } },
          accent: DEFAULT_ACCENT,
        }),
      `Period “${title.vi}” staged.`,
    );
    if (ok) {
      close(false);
      onCreated(clean);
    }
  };
  return (
    <Dialog
      open={open}
      onOpenChange={close}
      title="New period"
      footer={
        <>
          <Button onClick={() => close(false)}>Cancel</Button>
          <Button variant="primary" disabled={!id.trim() || !title.vi.trim()} onClick={create}>
            Create
          </Button>
        </>
      }
    >
      <LocalizedField
        label="Title"
        viRequired
        value={title}
        onChange={(v) => {
          setTitle(v);
          if (!idEdited) setId(D.suggestId(v.vi));
        }}
      />
      <LocalizedField label="Kicker" value={kicker} onChange={setKicker} />
      <div className="field">
        <label htmlFor="new-period-id">Id</label>
        <input
          id="new-period-id"
          className="input input-mono"
          value={id}
          onChange={(e) => {
            setIdEdited(true);
            setId(e.target.value);
          }}
        />
        <span className="hint">Locked once created.</span>
      </div>
    </Dialog>
  );
}

function NewEraDialog({ periodId, onClose, onCreated }: { periodId: string; onClose: () => void; onCreated: (slug: string) => void }) {
  const [title, setTitle] = useState(emptyLocalized());
  const [kicker, setKicker] = useState(emptyLocalized());
  const [subtitle, setSubtitle] = useState(emptyLocalized());
  const [slug, setSlug] = useState('');
  const [slugEdited, setSlugEdited] = useState(false);
  const [accent, setAccent] = useState(DEFAULT_ACCENT);
  const [citation, setCitation] = useState<CitationValue>({ work: '', author: '', section: emptyLocalized() });
  const [isDraft, setIsDraft] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const create = () => {
    const s = slug.trim();
    if (!s || !title.vi.trim() || !citation.work.trim()) {
      setError('Slug, title (vi) and a primary source work are required.');
      return;
    }
    if (!isHexColor(accent)) {
      setError('Accent must be #rrggbb.');
      return;
    }
    const cite = citationToJson(citation);
    const era: JsonObject = {
      schemaVersion: 1,
      id: s,
      slug: s,
      period: periodId,
      title: locValue(undefined, title),
      kicker: locValue(undefined, kicker),
      subtitle: locValue(undefined, subtitle),
      yearRange: { display: { vi: '', en: '' }, startYear: 0, endYear: 0 },
      palette: { accent },
      primarySource: cite,
      events: [
        {
          id: `${s}-event-1`,
          order: 0,
          kind: 'historical',
          year: { display: { vi: '', en: '' } },
          title: { vi: 'Sự kiện mới', en: 'New event' },
          summary: { vi: 'Chỉnh sửa sự kiện này', en: 'Edit this event' },
          citation: cite,
        },
      ],
      ...(isDraft ? { draft: true } : {}),
    };
    if (stage((d) => D.addEra(d, era), `Era “${title.vi}” staged.`)) {
      onClose();
      onCreated(s);
    }
  };

  return (
    <Dialog
      open
      onOpenChange={(o) => !o && onClose()}
      title={`New era in ${periodId}`}
      footer={
        <>
          {error && (
            <p className="small danger-text" role="alert" style={{ marginRight: 'auto' }}>
              {error}
            </p>
          )}
          <Button onClick={onClose}>Cancel</Button>
          <Button variant="primary" onClick={create}>
            Create
          </Button>
        </>
      }
    >
      <LocalizedField
        label="Title"
        viRequired
        value={title}
        onChange={(v) => {
          setTitle(v);
          if (!slugEdited) setSlug(D.suggestId(v.vi));
        }}
      />
      <LocalizedField label="Kicker" value={kicker} onChange={setKicker} />
      <LocalizedField label="Subtitle" value={subtitle} onChange={setSubtitle} />
      <div className="field">
        <label htmlFor="new-era-slug">Slug</label>
        <input
          id="new-era-slug"
          className="input input-mono"
          value={slug}
          onChange={(e) => {
            setSlugEdited(true);
            setSlug(e.target.value);
          }}
        />
        <span className="hint">Locked once created.</span>
      </div>
      <HexColorField label="Accent" value={accent} onChange={setAccent} />
      <CitationField label="Primary source" value={citation} onChange={setCitation} />
      <label className="check">
        <input type="checkbox" checked={isDraft} onChange={(e) => setIsDraft(e.target.checked)} />
        <span className="check-text">
          <span>Create as draft</span>
          <span className="hint">Recommended — keeps it off the next publish until ready.</span>
        </span>
      </label>
    </Dialog>
  );
}
