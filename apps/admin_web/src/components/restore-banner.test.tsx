import { screen, waitFor } from '@testing-library/react';
import { set } from 'idb-keyval';
import { describe, expect, it, vi } from 'vitest';

import * as D from '@/lib/content/draft';

import { screenFiles } from '../../test/fixtures';
import { currentDraft, renderApp } from '../../test/render';
import { RestoreBanner } from './restore-banner';

const PEOPLE = 'content/people.json';

describe('RestoreBanner', () => {
  it('same base sha → Restore re-applies the saved changes', async () => {
    const edited = screenFiles()[PEOPLE]!.replace('Lê Hoàn', 'Lê Đại Hành');
    await set('cms.draft.test-uid', { uid: 'test-uid', baseSha: 'sha-0', pendingChanges: { [PEOPLE]: edited }, savedAt: Date.now() });
    const { user } = renderApp(<RestoreBanner uid="test-uid" />, { files: screenFiles() });
    expect(await screen.findByText(/Restore 1 staged change from/)).toBeInTheDocument();
    await user.click(screen.getByRole('button', { name: 'Restore' }));
    expect(D.personById(currentDraft(), 'person-2')!.name).toEqual({ vi: 'Lê Đại Hành', en: 'Le Hoan' });
    expect(screen.queryByText(/Restore 1 staged change/)).toBeNull();
  });

  it('main moved → never auto-applied; offers download and discard', async () => {
    await set('cms.draft.test-uid', { uid: 'test-uid', baseSha: 'old-sha', pendingChanges: { [PEOPLE]: '{}' }, savedAt: Date.now() });
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {});
    const { user } = renderApp(<RestoreBanner uid="test-uid" />, { files: screenFiles() });
    expect(await screen.findByText(/made before main moved/)).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: 'Restore' })).toBeNull();
    await user.click(screen.getByRole('button', { name: 'Download as JSON' }));
    expect(click).toHaveBeenCalled();
    await user.click(screen.getByRole('button', { name: 'Discard' }));
    await waitFor(() => expect(screen.queryByText(/made before main moved/)).toBeNull());
    expect(D.isDirty(currentDraft())).toBe(false);
    click.mockRestore();
  });

  it('nothing saved → nothing shown; another uid’s save is invisible', async () => {
    await set('cms.draft.someone-else', { uid: 'someone-else', baseSha: 'sha-0', pendingChanges: { [PEOPLE]: '{}' }, savedAt: 1 });
    renderApp(<RestoreBanner uid="test-uid" />, { files: screenFiles() });
    await new Promise((r) => setTimeout(r, 20));
    expect(screen.queryByRole('status')).toBeNull();
  });
});
