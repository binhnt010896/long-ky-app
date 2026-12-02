'use client';

import { useEffect, useState } from 'react';

import { withPendingChanges } from '@/lib/content/draft';
import { triggerDownload } from '@/lib/media/download';
import { useDraftStore } from '@/state/draft-store';
import { clearSavedDraft, loadSavedDraft, savedDraftBlob, type SavedDraft } from '@/state/draft-persistence';

import { Button, toast } from './ui';

const time = (ms: number) => new Date(ms).toLocaleString(undefined, { hour: '2-digit', minute: '2-digit', day: 'numeric', month: 'short' });

/** After a reload: offer the staged changes saved before it. Applied only
 * onto the same commit they were made against — if main moved, they're
 * offered as a download instead (applying them would skip the 409 check). */
export function RestoreBanner({ uid }: { uid: string }) {
  const status = useDraftStore((s) => s.status);
  const draft = useDraftStore((s) => s.draft);
  const replace = useDraftStore((s) => s.replace);
  const [saved, setSaved] = useState<SavedDraft | null>(null);
  const [checked, setChecked] = useState(false);

  useEffect(() => {
    if (status !== 'ready' || checked) return;
    setChecked(true);
    void loadSavedDraft(uid).then((s) => {
      if (s && Object.keys(s.pendingChanges).length) setSaved(s);
    });
  }, [status, checked, uid]);

  if (!saved || !draft) return null;
  const n = Object.keys(saved.pendingChanges).length;
  const sameBase = saved.baseSha === draft.baseSha;
  const discard = async () => {
    await clearSavedDraft(uid);
    setSaved(null);
  };

  return (
    <div className="banner" role="status">
      {sameBase ? (
        <>
          <span style={{ flex: 1 }}>
            Restore {n} staged change{n === 1 ? '' : 's'} from {time(saved.savedAt)}?
          </span>
          <Button
            size="sm"
            variant="primary"
            onClick={() => {
              replace(withPendingChanges(draft, saved.pendingChanges));
              setSaved(null);
              toast(`Restored ${n} staged change${n === 1 ? '' : 's'}.`);
            }}
          >
            Restore
          </Button>
          <Button size="sm" onClick={discard}>
            Discard
          </Button>
        </>
      ) : (
        <>
          <span style={{ flex: 1 }}>
            {n} staged change{n === 1 ? '' : 's'} from {time(saved.savedAt)} were made before main moved, so they can’t be re-applied safely.
          </span>
          <Button size="sm" onClick={() => triggerDownload(savedDraftBlob(saved), `cms-unsaved-${saved.baseSha.slice(0, 7)}.json`)}>
            Download as JSON
          </Button>
          <Button size="sm" onClick={discard}>
            Discard
          </Button>
        </>
      )}
    </div>
  );
}
