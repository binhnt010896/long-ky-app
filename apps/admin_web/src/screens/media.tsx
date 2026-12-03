'use client';

import { useRouter, useSearchParams } from 'next/navigation';
import { useEffect, useMemo, useState } from 'react';

import { MediaReplaceDialog, Thumbnail } from '@/components/media';
import { Chip, Empty } from '@/components/ui';
import * as D from '@/lib/content/draft';
import { searchKey } from '@/lib/content/slugify';
import { MediaManifest } from '@/lib/media/media-manifest';
import { collectMediaRefs, usageLabel } from '@/lib/media/media-refs';
import { useDraft } from '@/state/draft-store';
import { useMediaSession } from '@/state/media-session';

import { DraftGate } from './gate';

export function MediaScreen() {
  return (
    <DraftGate>
      <MediaLibrary />
    </DraftGate>
  );
}

/** Every image and video the draft references, with its state; replace in place. */
function MediaLibrary() {
  const draft = useDraft();
  const router = useRouter();
  const focus = useSearchParams().get('focus');
  const replaced = useMediaSession((s) => s.replaced);
  const [query, setQuery] = useState('');
  const [missingOnly, setMissingOnly] = useState(false);
  const [open, setOpen] = useState<string | null>(null);
  const refs = useMemo(() => collectMediaRefs(draft), [draft]);
  const manifest = useMemo(() => MediaManifest.fromJson(draft.files[D.PATHS.mediaManifest]), [draft]);

  useEffect(() => {
    if (focus) {
      setOpen(focus);
      router.replace('/media/');
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [focus]);

  // One predicate for the count and the filter (bug B7): replaced this session isn't missing.
  const isMissing = (p: string) => !manifest.isPublished(p) && !replaced[p];
  const all = [...refs.keys()].sort();
  const q = searchKey(query.trim());
  const paths = all
    .filter((p) => !q || searchKey(`${p} ${refs.get(p)!.map(usageLabel).join(' ')}`).includes(q))
    .filter((p) => !missingOnly || isMissing(p));
  const missingCount = all.filter(isMissing).length;

  return (
    <>
      <header className="page-head">
        <div>
          <h1>Media</h1>
          <p className="lede">
            <span className="num">{all.length}</span> files referenced by the draft. Replacing one uploads the original; the public copy updates on the next publish.
          </p>
        </div>
        {missingCount > 0 && <Chip tone="danger">{missingCount} missing</Chip>}
      </header>
      <div className="row" style={{ marginBottom: 'var(--space-5)' }}>
        <input className="input" type="search" aria-label="Search media" placeholder="Search path or usage" value={query} onChange={(e) => setQuery(e.target.value)} style={{ flex: 1, minWidth: 200 }} />
        <button type="button" className="chip" data-tone={missingOnly ? 'accent' : undefined} aria-pressed={missingOnly} onClick={() => setMissingOnly((v) => !v)} style={{ cursor: 'pointer' }}>
          Missing only
        </button>
      </div>
      {paths.length === 0 ? (
        <Empty>No media matches.</Empty>
      ) : (
        <ul className="media-grid" aria-label="Media" style={{ listStyle: 'none', margin: 0, padding: 0 }}>
          {paths.map((p) => {
            const usages = refs.get(p)!;
            const r = replaced[p];
            return (
              <li key={p}>
                <button type="button" className="media-tile" onClick={() => setOpen(p)} aria-label={`${p}${r ? ' (replaced)' : isMissing(p) ? ' (missing)' : ''}`}>
                  <span className="thumb">
                    <Thumbnail path={p} manifest={manifest} replacedUrl={r?.url} />
                    {r ? (
                      <span className="badge" data-tone="info">Replaced</span>
                    ) : !manifest.isPublished(p) ? (
                      <span className="badge" data-tone="danger">Missing</span>
                    ) : null}
                  </span>
                  <span className="xsmall truncate">{usages.length ? usageLabel(usages[0]!) : p}</span>
                  {usages.length > 1 && <span className="xsmall muted">+{usages.length - 1} more</span>}
                </button>
              </li>
            );
          })}
        </ul>
      )}
      {open && <MediaReplaceDialog path={open} usages={refs.get(open) ?? []} manifest={manifest} open onOpenChange={(o) => !o && setOpen(null)} />}
    </>
  );
}
