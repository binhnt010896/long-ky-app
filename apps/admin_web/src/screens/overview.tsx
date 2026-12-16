'use client';

import { CheckCircle, WarningCircle } from '@phosphor-icons/react';
import { useMemo } from 'react';

import { GuardedLink } from '@/components/guarded-link';
import { Spinner } from '@/components/ui';
import * as D from '@/lib/content/draft';
import { issueHref } from '@/lib/validation/validate-draft';
import { useDraft } from '@/state/draft-store';
import { useValidation } from '@/state/validation';

import { DraftGate } from './gate';

export function OverviewScreen() {
  return (
    <DraftGate>
      <Overview />
    </DraftGate>
  );
}

/** What needs attention, as a ledger — not stat cards. */
function Overview() {
  const draft = useDraft();
  const { result } = useValidation();
  const counts = useMemo(
    () => ({
      periods: D.periods(draft).length,
      eras: D.eras(draft).length,
      events: D.events(draft).length,
      standalone: D.standaloneEvents(draft).length,
      people: D.people(draft).length,
      drafts: D.eras(draft).filter(([, e]) => e.draft === true).length,
    }),
    [draft],
  );
  const pending = Object.keys(D.pendingChanges(draft)).length;
  const issues = result?.issues ?? [];

  return (
    <>
      <header className="page-head">
        <div>
          <h1>Overview</h1>
          <p className="lede">
            The draft is <code>main</code> at <code>{draft.baseSha.slice(0, 7)}</code>
            {pending ? `, with ${pending} file${pending === 1 ? '' : 's'} staged.` : ', nothing staged.'}
          </p>
        </div>
      </header>

      <nav className="overview-ledger" aria-label="Content">
        <GuardedLink href="/eras/">
          <span className="overview-count">{counts.eras}</span>
          <span>Eras</span>
          <span className="xsmall muted">
            in {counts.periods} periods{counts.drafts ? ` · ${counts.drafts} draft` : ''}
          </span>
        </GuardedLink>
        <GuardedLink href="/events/">
          <span className="overview-count">{counts.events}</span>
          <span>Events</span>
          <span className="xsmall muted">{counts.standalone} standalone</span>
        </GuardedLink>
        <GuardedLink href="/people/">
          <span className="overview-count">{counts.people}</span>
          <span>People</span>
          <span className="xsmall muted">in the registry</span>
        </GuardedLink>
        <GuardedLink href="/publish/">
          <span className="overview-count">{pending}</span>
          <span>Staged files</span>
          <span className="xsmall muted">{pending ? 'review and publish' : 'nothing to publish'}</span>
        </GuardedLink>
      </nav>

      <section className="stack" style={{ marginTop: 'var(--space-8)' }} aria-labelledby="validation-h">
        <h2 id="validation-h">Validation</h2>
        {!result ? (
          <Spinner label="Validating" />
        ) : issues.length === 0 ? (
          <p className="row ok-text">
            <CheckCircle size={20} weight="fill" aria-hidden /> All loaded content is valid.
          </p>
        ) : (
          <>
            <p className="row danger-text">
              <WarningCircle size={20} weight="fill" aria-hidden /> {issues.length} issue{issues.length === 1 ? '' : 's'} — fix them before committing.
            </p>
            <ValidationList issues={issues} />
          </>
        )}
      </section>
    </>
  );
}

export function ValidationList({ issues }: { issues: { file: string; message: string }[] }) {
  const byFile = new Map<string, string[]>();
  for (const i of issues) byFile.set(i.file, [...(byFile.get(i.file) ?? []), i.message]);
  return (
    <ul className="ledger">
      {[...byFile].map(([file, msgs]) => (
        <li key={file}>
          <div className="ledger-row" style={{ alignItems: 'flex-start' }}>
            <div className="ledger-main">
              <span className="mono small">{file}</span>
              <ul className="small" style={{ margin: 'var(--space-1) 0 0', paddingLeft: 'var(--space-5)' }}>
                {msgs.map((m, i) => (
                  <li key={i} className="wrap-any">
                    <GuardedLink href={issueHref({ file, message: m })}>{m}</GuardedLink>
                  </li>
                ))}
              </ul>
            </div>
          </div>
        </li>
      ))}
    </ul>
  );
}
