import { act, screen, waitFor, within } from '@testing-library/react';
import { describe, expect, it, vi } from 'vitest';

import { FakeBackend } from '@/lib/api/fake-backend';
import * as D from '@/lib/content/draft';
import { useDraftStore } from '@/state/draft-store';

import { screenFiles } from '../../test/fixtures';
import { currentDraft, renderApp } from '../../test/render';
import { PublishScreen } from './publish';

function openWithEdit(backend?: FakeBackend) {
  const r = renderApp(<PublishScreen />, { files: screenFiles(), route: '/publish/', backend });
  act(() => {
    useDraftStore.getState().apply((d) => D.updatePerson(d, 'person-2', (p) => ({ ...p, bio: { vi: 'Tiểu sử' } })));
  });
  return r;
}

describe('Publish', () => {
  it('with nothing staged: commit disabled, no run yet', async () => {
    renderApp(<PublishScreen />, { files: screenFiles(), route: '/publish/' });
    expect(screen.getByText('No staged changes.')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /Commit/ })).toBeDisabled();
    expect(await screen.findByText('No publish run yet.')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Publish for real' })).toBeDisabled();
  });

  it('reviews each changed file with its diff', async () => {
    const { user } = openWithEdit();
    const summary = screen.getByText('content/people.json');
    expect(summary.closest('summary')).toHaveTextContent('modified');
    await user.click(summary);
    const diff = await screen.findByRole('region', { name: 'Changes in content/people.json' });
    expect(diff).toHaveTextContent('+ "bio": {');
    expect(diff).toHaveTextContent('"vi": "Tiểu sử"');
  });

  it('commits exactly the pending diff with the message, then settles', async () => {
    const { user, backend } = openWithEdit();
    const msg = screen.getByLabelText('Commit message');
    expect(msg).toHaveValue('content: edit via CMS');
    await user.clear(msg);
    await user.type(msg, 'content: Lê Hoàn bio');
    await user.click(screen.getByRole('button', { name: 'Commit 1 file to main' }));
    await waitFor(() => expect(backend.commits).toHaveLength(1));
    expect(backend.commits[0]).toMatchObject({ baseSha: 'sha-0', message: 'content: Lê Hoàn bio' });
    expect(Object.keys(backend.commits[0]!.files)).toEqual(['content/people.json']);
    await waitFor(() => expect(currentDraft().baseSha).toBe('sha-1'));
    expect(D.isDirty(currentDraft())).toBe(false);
    expect(await screen.findAllByText('Committed to main.')).not.toHaveLength(0);
  });

  it('blocks committing while content is invalid, listing the issues', () => {
    renderApp(<PublishScreen />, { files: screenFiles(), route: '/publish/' });
    act(() => {
      useDraftStore.getState().apply((d) => D.moveEraToPeriod(d, 'era-b', 'ghost'));
    });
    expect(screen.getByRole('alert')).toHaveTextContent('2 validation issues — fix before committing.');
    // era-b now fails, so index.json lists an era that isn't valid on disk — same as the Dart validator
    expect(screen.getByRole('link', { name: 'unknown period: ghost' })).toHaveAttribute('href', '/era/?slug=era-b');
    expect(screen.getByRole('button', { name: /Commit/ })).toBeDisabled();
  });

  it('a 409 says main moved and offers Reload; the draft keeps the edit', async () => {
    const backend = new FakeBackend({ files: screenFiles() });
    const { user } = openWithEdit(backend);
    backend.moveMain();
    await user.click(screen.getByRole('button', { name: 'Commit 1 file to main' }));
    expect(await screen.findByText(/main moved since this draft was loaded — reload and retry — reload the draft and redo your edit\./)).toBeInTheDocument();
    expect(D.isDirty(currentDraft())).toBe(true);
    expect(screen.getByRole('button', { name: /Reload draft/ })).toBeInTheDocument();
  });

  it('dry run → status → gate unlocks Publish for this exact sha → publish sends expectedSha', async () => {
    const { user, backend } = renderApp(<PublishScreen />, { files: screenFiles(), route: '/publish/' });
    expect(await screen.findByText('No publish run yet.')).toBeInTheDocument();
    await user.click(screen.getByRole('button', { name: 'Dry run' }));
    await waitFor(() => expect(screen.getByRole('button', { name: 'Publish for real' })).toBeEnabled());
    expect(screen.getByText(/A dry run of this exact commit succeeded/)).toBeInTheDocument();
    expect(await screen.findByText('Publish content (dry run) finished: success.')).toBeInTheDocument();
    expect(screen.getByText(/Publish content \(dry run\) · completed · success/)).toBeInTheDocument();
    expect(screen.getByRole('link', { name: /View run/ })).toHaveAttribute('href', expect.stringContaining('/actions/runs/1'));
    await user.click(screen.getByRole('button', { name: 'Publish for real' }));
    await waitFor(() => expect(backend.runs).toHaveLength(2));
    expect(backend.publishes).toEqual([
      { dryRun: true, mode: 'incremental' },
      { dryRun: false, mode: 'incremental', expectedSha: 'sha-0' },
    ]);
  });

  it('a new commit re-locks Publish until that sha has its own dry run', async () => {
    const { user } = openWithEdit();
    await user.click(screen.getByRole('button', { name: 'Dry run' }));
    await waitFor(() => expect(screen.getByRole('button', { name: 'Publish for real' })).toBeEnabled());
    await user.click(screen.getByRole('button', { name: 'Commit 1 file to main' }));
    await waitFor(() => expect(currentDraft().baseSha).toBe('sha-1'));
    await waitFor(() => expect(screen.getByRole('button', { name: 'Publish for real' })).toBeDisabled());
    expect(screen.getByText(/Run a successful dry run of this exact commit \(sha-1\)/)).toBeInTheDocument();
  });

  it('polls a running run every 10s and stops when it completes', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    const backend = new FakeBackend({ files: screenFiles(), runMs: 15_000 });
    const { user } = renderApp(<PublishScreen />, { files: screenFiles(), route: '/publish/', backend });
    await user.click(screen.getByRole('button', { name: 'Dry run' }));
    expect(await screen.findByText(/in_progress · running/)).toBeInTheDocument();
    await act(async () => {
      vi.advanceTimersByTime(20_000);
    });
    expect(await screen.findByText(/completed · success/)).toBeInTheDocument();
    vi.useRealTimers();
  });

  it('a failed trigger is reported', async () => {
    const backend = new FakeBackend({ files: screenFiles() });
    backend.failNext['POST /publish'] = { status: 500, error: 'workflow dispatch failed' };
    const { user } = renderApp(<PublishScreen />, { files: screenFiles(), route: '/publish/', backend });
    await user.click(screen.getByRole('button', { name: 'Dry run' }));
    expect(await screen.findByText('Couldn’t start it: workflow dispatch failed')).toBeInTheDocument();
  });

  it('lists added and deleted files with their kind', async () => {
    renderApp(<PublishScreen />, { files: screenFiles(), route: '/publish/' });
    act(() => {
      useDraftStore.getState().apply((d) => D.deleteEra(D.addEra(d, { slug: 'era-z', period: 'period-2', events: [] }), 'era-b'));
    });
    const list = screen.getAllByRole('group');
    expect(list.map((g) => within(g).getByText(/content\//).textContent)).toEqual(expect.arrayContaining(['content/eras/era-z.json', 'content/eras/era-b.json']));
    expect(screen.getByText('new')).toBeInTheDocument();
    expect(screen.getByText('deleted')).toBeInTheDocument();
  });
});
