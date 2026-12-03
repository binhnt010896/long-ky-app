'use client';

import { ArrowClockwise, ArrowSquareOut, CheckCircle, HourglassMedium, WarningCircle } from '@phosphor-icons/react';
import { useCallback, useEffect, useMemo, useRef, useState } from 'react';

import { Button, Chip, Spinner, toast } from '@/components/ui';
import { CommitConflictError, isRunning, succeeded, type PublishRunStatus } from '@/lib/api/cms-api-client';
import * as D from '@/lib/content/draft';
import { diffStats, unifiedDiff } from '@/lib/content/diff';
import { useDraft, useDraftStore } from '@/state/draft-store';
import { getApi } from '@/state/services';
import { useValidation } from '@/state/validation';

import { DraftGate } from './gate';
import { ValidationList } from './overview';

export const POLL_MS = 10_000;
export const DEFAULT_COMMIT_MESSAGE = 'content: edit via CMS';

export function PublishScreen() {
  return (
    <DraftGate>
      <Publish />
    </DraftGate>
  );
}

/** Review → commit → dry run → publish, in that order. Publishing for real
 * unlocks only once a dry run of this exact commit has succeeded. */
function Publish() {
  const draft = useDraft();
  const commit = useDraftStore((s) => s.commit);
  const reload = useDraftStore((s) => s.reload);
  const { result, pending: validating } = useValidation();
  const changes = D.pendingChanges(draft);
  const paths = Object.keys(changes).sort();
  const valid = result?.isValid ?? false;

  const [message, setMessage] = useState(DEFAULT_COMMIT_MESSAGE);
  const [busy, setBusy] = useState<'commit' | 'dry' | 'publish' | null>(null);
  const [status, setStatus] = useState<{ text: string; tone?: 'danger' | 'ok'; conflict?: boolean } | null>(null);
  const [run, setRun] = useState<PublishRunStatus | null | undefined>(undefined);
  const [gate, setGate] = useState<{ sha: string; ok: boolean } | null>(null);
  const timer = useRef<ReturnType<typeof setInterval> | null>(null);
  /** Set while a run this page started is being watched. */
  const watching = useRef(false);

  const refreshGate = useCallback(async (sha: string) => {
    try {
      const ok = await getApi().dryRunOk(sha);
      setGate({ sha, ok });
    } catch {
      // A transient failure must not spuriously lock or unlock Publish.
    }
  }, []);

  const refresh = useCallback(async () => {
    try {
      const r = await getApi().publishStatus();
      setRun(r);
      if (r && !isRunning(r)) {
        if (timer.current) {
          clearInterval(timer.current);
          timer.current = null;
        }
        if (watching.current) {
          watching.current = false;
          setStatus({ text: `${r.title ?? 'Run'} finished: ${r.conclusion ?? 'unknown'}.`, tone: succeeded(r) ? 'ok' : 'danger' });
        }
      }
    } catch {
      // Keep polling through a transient GitHub hiccup.
    }
    const sha = useDraftStore.getState().draft?.baseSha;
    if (sha) await refreshGate(sha);
  }, [refreshGate]);

  const startPolling = useCallback(() => {
    if (timer.current) clearInterval(timer.current);
    timer.current = setInterval(() => void refresh(), POLL_MS);
    void refresh();
  }, [refresh]);

  useEffect(() => {
    void refresh();
    return () => {
      if (timer.current) clearInterval(timer.current);
    };
  }, [refresh]);

  // Re-check the gate whenever the sha on screen changes (after a commit, or a reload).
  useEffect(() => {
    if (gate?.sha !== draft.baseSha) void refreshGate(draft.baseSha);
  }, [draft.baseSha, gate?.sha, refreshGate]);

  const doCommit = async () => {
    setBusy('commit');
    setStatus(null);
    try {
      await commit(message.trim() || DEFAULT_COMMIT_MESSAGE);
      setStatus({ text: 'Committed to main.', tone: 'ok' });
      toast('Committed to main.');
    } catch (e) {
      if (e instanceof CommitConflictError) setStatus({ text: `${e.message} — reload the draft and redo your edit.`, tone: 'danger', conflict: true });
      else setStatus({ text: `Commit failed: ${e instanceof Error ? e.message : String(e)}`, tone: 'danger' });
    } finally {
      setBusy(null);
    }
  };

  const trigger = async (dryRun: boolean) => {
    setBusy(dryRun ? 'dry' : 'publish');
    setStatus(null);
    try {
      await getApi().publish({ dryRun, expectedSha: dryRun ? null : draft.baseSha });
      setStatus({ text: `${dryRun ? 'Dry run' : 'Publish'} started — checking its status every 10 seconds.` });
      watching.current = true;
      startPolling();
    } catch (e) {
      setStatus({ text: `Couldn’t start it: ${e instanceof Error ? e.message : String(e)}`, tone: 'danger' });
    } finally {
      setBusy(null);
    }
  };

  const unlocked = gate?.sha === draft.baseSha && gate.ok;
  const canCommit = busy === null && paths.length > 0 && valid && !validating;

  return (
    <>
      <header className="page-head">
        <div>
          <h1>Publish</h1>
          <p className="lede">Review what changed, commit it to main, then dry-run and publish to the apps.</p>
        </div>
      </header>
      <ol className="stage-list">
        <li className="stage">
          <span className="stage-num">1</span>
          <div className="stage-body">
            <h2>Review</h2>
            {paths.length === 0 ? (
              <p className="muted">No staged changes.</p>
            ) : (
              <div className="stack">
                {paths.map((p) => (
                  <FileChange key={p} path={p} kind={D.changeKind(draft, p)} before={draft.baseline[p] ?? ''} after={changes[p] ?? ''} />
                ))}
              </div>
            )}
          </div>
        </li>

        <li className="stage">
          <span className="stage-num">2</span>
          <div className="stage-body">
            <h2>Commit to main</h2>
            {!result || validating ? (
              <Spinner label="Validating" />
            ) : valid ? (
              <p className="row ok-text small">
                <CheckCircle size={18} weight="fill" aria-hidden /> All content is valid.
              </p>
            ) : (
              <>
                <p className="row danger-text small" role="alert">
                  <WarningCircle size={18} weight="fill" aria-hidden /> {result.issues.length} validation issue{result.issues.length === 1 ? '' : 's'} — fix before committing.
                </p>
                <ValidationList issues={result.issues} />
              </>
            )}
            <div className="field" style={{ maxWidth: 560 }}>
              <label htmlFor="commit-message">Commit message</label>
              <input id="commit-message" className="input" value={message} onChange={(e) => setMessage(e.target.value)} />
            </div>
            <div className="row">
              <Button variant="primary" onClick={doCommit} disabled={!canCommit} loading={busy === 'commit'}>
                Commit {paths.length || ''} file{paths.length === 1 ? '' : 's'} to main
              </Button>
              {status?.conflict && (
                <Button onClick={() => void reload()}>
                  <ArrowClockwise size={16} /> Reload draft
                </Button>
              )}
            </div>
          </div>
        </li>

        <li className="stage">
          <span className="stage-num">3</span>
          <div className="stage-body">
            <h2>Dry run, then publish</h2>
            <div className="row">
              <Button onClick={() => trigger(true)} disabled={busy !== null} loading={busy === 'dry'}>
                Dry run
              </Button>
              <Button variant="primary" onClick={() => trigger(false)} disabled={busy !== null || !unlocked} loading={busy === 'publish'}>
                Publish for real
              </Button>
              <button type="button" className="icon-btn" aria-label="Refresh run status" onClick={() => void refresh()}>
                <ArrowClockwise size={18} />
              </button>
            </div>
            <p className="hint">
              {unlocked
                ? 'A dry run of this exact commit succeeded — Publish is unlocked.'
                : `Run a successful dry run of this exact commit (${draft.baseSha.slice(0, 7)}) to unlock Publish.`}
            </p>
            {run === undefined ? (
              <Spinner label="Checking the last run" />
            ) : run === null ? (
              <p className="small muted">No publish run yet.</p>
            ) : (
              <p className="row small" aria-live="polite">
                {isRunning(run) ? (
                  <HourglassMedium size={18} aria-label="Running" />
                ) : succeeded(run) ? (
                  <CheckCircle size={18} weight="fill" className="ok-text" aria-label="Succeeded" />
                ) : (
                  <WarningCircle size={18} weight="fill" className="danger-text" aria-label="Failed" />
                )}
                <span className="wrap-any">
                  {run.title ?? 'run'} · {run.status} · {run.conclusion ?? 'running'}
                </span>
                <a href={run.htmlUrl} target="_blank" rel="noreferrer" className="row-tight">
                  View run <ArrowSquareOut size={14} aria-hidden />
                </a>
              </p>
            )}
          </div>
        </li>
      </ol>
      {status && (
        <p className="notice" data-tone={status.tone} role="status" style={{ marginTop: 'var(--space-4)' }}>
          {status.text}
        </p>
      )}
    </>
  );
}

function FileChange({ path, kind, before, after }: { path: string; kind: D.ChangeKind; before: string; after: string }) {
  const [open, setOpen] = useState(false);
  const lines = useMemo(() => (open || kind !== 'deleted' ? unifiedDiff(before, after) : []), [open, before, after, kind]);
  const stats = diffStats(lines);
  const symbol = kind === 'added' ? '+' : kind === 'deleted' ? '−' : '~';
  return (
    <details className="file-change" onToggle={(e) => setOpen((e.currentTarget as HTMLDetailsElement).open)}>
      <summary>
        <span aria-hidden>{symbol}</span>
        <span className="truncate" style={{ flex: 1 }}>
          {path}
        </span>
        <Chip tone={kind === 'added' ? 'ok' : kind === 'deleted' ? 'danger' : undefined}>{kind === 'added' ? 'new' : kind}</Chip>
        {kind !== 'deleted' && (
          <span className="xsmall num">
            <span className="ok-text">+{stats.added}</span> <span className="danger-text">−{stats.removed}</span>
          </span>
        )}
      </summary>
      {open && (
        <div className="diff" role="region" aria-label={`Changes in ${path}`}>
          {kind === 'deleted' ? (
            <span className="diff-line" data-op="del">
              (file deleted)
            </span>
          ) : (
            lines.map((l, i) => (
              <span key={i} className="diff-line" data-op={l.op}>
                {l.op === 'add' ? '+ ' : l.op === 'del' ? '− ' : l.op === 'skip' ? '' : '  '}
                {l.text}
              </span>
            ))
          )}
        </div>
      )}
    </details>
  );
}
