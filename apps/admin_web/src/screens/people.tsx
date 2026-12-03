'use client';

import { ImageSquare, Trash, UserPlus } from '@phosphor-icons/react';
import { useRouter, useSearchParams } from 'next/navigation';
import { useEffect, useMemo, useState } from 'react';

import { LocalizedField, emptyLocalized } from '@/components/fields';
import { MediaReplaceDialog, MediaSlot } from '@/components/media';
import { NarrationBadge, NarrationPanel } from '@/components/narration';
import { stage } from '@/components/stage';
import { AlertDialog, Button, Chip, ConfirmDialog, Dialog, Empty, IconButton } from '@/components/ui';
import * as D from '@/lib/content/draft';
import { applyPersonForm } from '@/lib/content/forms';
import { searchKey } from '@/lib/content/slugify';
import { localized, sourceOf, titleOf, type JsonObject } from '@/lib/content/types';
import { MediaManifest } from '@/lib/media/media-manifest';
import { personAssetPath } from '@/lib/media/media-refs';
import { NarrationIndex } from '@/lib/media/narration';
import { useDraft } from '@/state/draft-store';
import { confirmDiscardUnstaged, useUnsaved } from '@/state/unsaved';

import { useScrollToDetail } from './content';
import { DraftGate } from './gate';

export function PeopleScreen() {
  return (
    <DraftGate>
      <People />
    </DraftGate>
  );
}

/** The shared people registry: a searchable list, and a form for one person. */
function People() {
  const draft = useDraft();
  const router = useRouter();
  const selected = useSearchParams().get('id');
  const [query, setQuery] = useState('');
  const [missingPortrait, setMissingPortrait] = useState(false);
  const [unused, setUnused] = useState(false);
  const [adding, setAdding] = useState(false);
  const detailRef = useScrollToDetail(selected);
  const narration = useMemo(() => NarrationIndex.fromJson(draft.files[D.PATHS.narrationJobs]), [draft]);

  const all = D.people(draft);
  const q = searchKey(query.trim());
  const list = [...all]
    .sort((a, b) => titleOf(a, 'name', '').localeCompare(titleOf(b, 'name', '')))
    .filter((p) => !q || searchKey(`${localized(p, 'name').vi} ${localized(p, 'name').en} ${String(p.id)}`).includes(q))
    .filter((p) => !missingPortrait || p.portrait == null)
    .filter((p) => !unused || D.erasReferencingPerson(draft, String(p.id)).length === 0);

  const select = (id: string | null) => {
    if (id === selected || !confirmDiscardUnstaged()) return;
    router.replace(id ? `/people/?id=${encodeURIComponent(id)}` : '/people/');
  };

  return (
    <>
      <header className="page-head">
        <div>
          <h1>People</h1>
          <p className="lede">
            <span className="num">{all.length}</span> people in the shared registry.
          </p>
        </div>
        <span className="spacer" />
        <Button onClick={() => setAdding(true)}>
          <UserPlus size={16} /> New person
        </Button>
      </header>
      <div className="workbench">
        <div className="workbench-list">
          <input className="input" type="search" aria-label="Search people" placeholder="Search name or id" value={query} onChange={(e) => setQuery(e.target.value)} />
          <div className="row" role="group" aria-label="Filters">
            <button type="button" className="chip" data-tone={missingPortrait ? 'accent' : undefined} aria-pressed={missingPortrait} onClick={() => setMissingPortrait((v) => !v)} style={{ cursor: 'pointer' }}>
              Missing portrait
            </button>
            <button type="button" className="chip" data-tone={unused ? 'accent' : undefined} aria-pressed={unused} onClick={() => setUnused((v) => !v)} style={{ cursor: 'pointer' }}>
              Unused
            </button>
            <span className="xsmall muted num">{list.length} shown</span>
          </div>
          <ul className="ledger" aria-label="People">
            {list.map((p) => {
              const id = String(p.id);
              return (
                <li key={id}>
                  <div className="ledger-row" data-selected={selected === id}>
                    <button type="button" className="ledger-btn" aria-pressed={selected === id} onClick={() => select(id)}>
                      <span className="ledger-title">{titleOf(p, 'name', id)}</span>
                      <span className="ledger-sub mono">{id}</span>
                    </button>
                    <NarrationBadge clip={narration.clipFor('people', id)} />
                  </div>
                </li>
              );
            })}
          </ul>
        </div>
        <div className="workbench-detail" ref={detailRef}>
          {selected && D.personById(draft, selected) ? (
            <PersonPane key={selected} personId={selected} narration={narration} onDeleted={() => router.replace('/people/')} />
          ) : selected ? (
            <Empty>Person “{selected}” was removed.</Empty>
          ) : (
            <Empty>Select a person to edit.</Empty>
          )}
        </div>
      </div>
      <NewPersonDialog open={adding} onOpenChange={setAdding} onCreated={(id) => router.replace(`/people/?id=${encodeURIComponent(id)}`)} />
    </>
  );
}

function PersonPane({ personId, narration, onDeleted }: { personId: string; narration: NarrationIndex; onDeleted: () => void }) {
  const draft = useDraft();
  const person = D.personById(draft, personId)!;
  const [name, setName] = useState(localized(person, 'name'));
  const [epithet, setEpithet] = useState(localized(person, 'epithet'));
  const [bio, setBio] = useState(localized(person, 'bio'));
  const [dirty, setDirtyLocal] = useState(false);
  const [photoConfirmed, setPhotoConfirmed] = useState(false);
  const [blockers, setBlockers] = useState<{ eras: string[]; events: string[] } | null>(null);
  const [confirmDelete, setConfirmDelete] = useState(false);
  const setDirty = useUnsaved((s) => s.setDirty);
  useEffect(() => setDirty('person-pane', dirty), [dirty, setDirty]);
  useEffect(() => () => setDirty('person-pane', false), [setDirty]);
  const touch = <T,>(f: (v: T) => void) => (v: T) => {
    setDirtyLocal(true);
    f(v);
  };

  const manifest = useMemo(() => MediaManifest.fromJson(draft.files[D.PATHS.mediaManifest]), [draft]);
  const usedIn = D.erasReferencingPerson(draft, personId);
  const hasPhoto = person.portrait != null || person.avatar != null || person.fullBody != null;

  const save = () => {
    const ok = stage((d) => D.updatePerson(d, personId, (p) => applyPersonForm(p, { name, epithet, bio })));
    if (ok) setDirtyLocal(false);
  };

  const askDelete = () => {
    const b = D.personDeleteBlockers(draft, personId);
    if (b.eras.length || b.events.length) setBlockers(b);
    else setConfirmDelete(true);
  };

  return (
    <section className="stack-lg" aria-labelledby="person-h">
      <div className="row">
        <h2 id="person-h" style={{ fontFamily: 'var(--font-mono)', fontSize: 'var(--text-lg)' }}>
          {personId}
        </h2>
        <span className="spacer" />
        <IconButton label="Delete person" tone="danger" onClick={askDelete}>
          <Trash size={18} />
        </IconButton>
      </div>
      <LocalizedField label="Name" value={name} onChange={touch(setName)} viRequired />
      <LocalizedField label="Epithet" value={epithet} onChange={touch(setEpithet)} />
      <LocalizedField label="Bio" value={bio} onChange={touch(setBio)} rows={6} />
      <div className="form-actions">
        <Button variant="primary" onClick={save} disabled={!dirty}>
          Stage changes
        </Button>
        {dirty && <span className="small muted">Unstaged edits</span>}
      </div>

      <section className="form-section">
        <h3>Images</h3>
        <PersonImageSlot label="Avatar" field="avatar" suffix="avatar" person={person} usedIn={usedIn} manifest={manifest} />
        <PersonImageSlot label="Full body" field="fullBody" suffix="full" person={person} usedIn={usedIn} manifest={manifest} />
        {person.portrait != null && (
          <MediaSlot
            label="Portrait"
            path={sourceOf(person.portrait)}
            manifest={manifest}
            caption={
              person.avatar != null || person.fullBody != null
                ? 'Legacy — not shown while Avatar / Full body are set.'
                : 'Legacy 3-part sheet — the app crops this era’s figures from it until there’s a dedicated Avatar / Full body.'
            }
          />
        )}
        {hasPhoto && (
          <label className="check">
            <input type="checkbox" checked={photoConfirmed} onChange={(e) => setPhotoConfirmed(e.target.checked)} />
            <span className="check-text">
              <span>Photo fidelity confirmed</span>
              <span className="hint">A reminder for this session only, not saved — a photographed-era figure’s portrait must match their real photo.</span>
            </span>
          </label>
        )}
      </section>

      <NarrationPanel clip={narration.clipFor('people', personId)} />

      <section className="stack">
        <span className="label">Used in</span>
        {usedIn.length === 0 ? (
          <p className="small muted">No era currently references this person.</p>
        ) : (
          <div className="row">
            {usedIn.map((s) => (
              <Chip key={s}>{s}</Chip>
            ))}
          </div>
        )}
      </section>

      <AlertDialog open={blockers !== null} onOpenChange={(o) => !o && setBlockers(null)} title="Can’t delete this person">
        {blockers?.eras.length ? <p>On the roster of: {blockers.eras.join(', ')}</p> : null}
        {blockers?.events.length ? <p>Featured by standalone events: {blockers.events.join(', ')}</p> : null}
      </AlertDialog>
      <ConfirmDialog
        open={confirmDelete}
        onOpenChange={setConfirmDelete}
        title="Delete person"
        onConfirm={() => {
          if (stage((d) => D.deletePerson(d, personId), `${personId} deleted (staged).`)) {
            setDirtyLocal(false);
            onDeleted();
          }
        }}
      >
        <p>
          Delete <code>{personId}</code>? No era or event references them.
        </p>
      </ConfirmDialog>
    </section>
  );
}

/** Avatar / full body, with "Add …" when missing: creates the asset ref at the
 * conventional path, then opens the upload dialog for it. */
function PersonImageSlot({
  label,
  field,
  suffix,
  person,
  usedIn,
  manifest,
}: {
  label: string;
  field: 'avatar' | 'fullBody';
  suffix: 'avatar' | 'full';
  person: JsonObject;
  usedIn: string[];
  manifest: MediaManifest;
}) {
  const [uploadPath, setUploadPath] = useState<string | null>(null);
  const id = String(person.id);
  // The upload dialog lives outside the branch: adding the ref flips this
  // slot to a MediaSlot, and the dialog must survive that.
  const dialog = uploadPath && <MediaReplaceDialog path={uploadPath} manifest={manifest} open onOpenChange={(o) => !o && setUploadPath(null)} />;
  if (person[field] != null) {
    return (
      <>
        <MediaSlot label={label} path={sourceOf(person[field])} manifest={manifest} />
        {dialog}
      </>
    );
  }
  return (
    <div className="stack" style={{ gap: 'var(--space-2)' }}>
      <span className="label">{label}</span>
      <div>
        <Button
          onClick={() => {
            const path = personAssetPath(id, usedIn, suffix);
            if (stage((d) => D.updatePerson(d, id, (p) => ({ ...p, [field]: { id: `${id}-${suffix}`, type: 'image', flagship: path, reduced: path } })), null)) {
              setUploadPath(path);
            }
          }}
        >
          <ImageSquare size={16} /> Add {label.toLowerCase()}
        </Button>
      </div>
      {dialog}
    </div>
  );
}

function NewPersonDialog({ open, onOpenChange, onCreated }: { open: boolean; onOpenChange: (o: boolean) => void; onCreated: (id: string) => void }) {
  const [name, setName] = useState('');
  const [id, setId] = useState('');
  const [idEdited, setIdEdited] = useState(false);
  const close = (o: boolean) => {
    if (!o) {
      setName('');
      setId('');
      setIdEdited(false);
    }
    onOpenChange(o);
  };
  const create = () => {
    const cleanId = id.trim();
    const cleanName = name.trim();
    if (!cleanId || !cleanName) return;
    if (stage((d) => D.addPerson(d, { id: cleanId, name: { vi: cleanName, en: cleanName } }), `${cleanName} added (staged). Add an avatar and full body, or a portrait, before committing.`)) {
      close(false);
      onCreated(cleanId);
    }
  };
  return (
    <Dialog
      open={open}
      onOpenChange={close}
      title="New person"
      footer={
        <>
          <Button onClick={() => close(false)}>Cancel</Button>
          <Button variant="primary" disabled={!id.trim() || !name.trim()} onClick={create}>
            Create
          </Button>
        </>
      }
    >
      <div className="field">
        <label htmlFor="new-person-name">Name (vi)</label>
        <input
          id="new-person-name"
          className="input"
          value={name}
          onChange={(e) => {
            setName(e.target.value);
            if (!idEdited) setId(D.suggestId(e.target.value));
          }}
        />
      </div>
      <div className="field">
        <label htmlFor="new-person-id">Id</label>
        <input
          id="new-person-id"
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

export { emptyLocalized };
