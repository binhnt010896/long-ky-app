import { act, screen } from '@testing-library/react';
import { describe, expect, it } from 'vitest';

import * as D from '@/lib/content/draft';
import { useDraftStore } from '@/state/draft-store';

import { screenFiles } from '../../test/fixtures';
import { renderApp } from '../../test/render';
import { OverviewScreen } from './overview';

describe('Overview', () => {
  it('counts from the draft, link to each section, says what is staged', () => {
    renderApp(<OverviewScreen />, { files: screenFiles() });
    expect(screen.getByText(/nothing staged/)).toBeInTheDocument();
    expect(screen.getByRole('link', { name: /2\s*Eras\s*in 2 periods/ })).toHaveAttribute('href', '/eras/');
    expect(screen.getByRole('link', { name: /4\s*Events\s*1 standalone/ })).toHaveAttribute('href', '/events/');
    expect(screen.getByRole('link', { name: /3\s*People/ })).toHaveAttribute('href', '/people/');
    expect(screen.getByText('All loaded content is valid.')).toBeInTheDocument();
  });

  it('lists validation issues grouped by file, each linking to its fix', () => {
    renderApp(<OverviewScreen />, { files: screenFiles() });
    act(() => {
      useDraftStore.getState().apply((d) => D.updateEra(D.moveEraToPeriod(d, 'era-b', 'ghost'), 'era-a', (e) => ({ ...e, draft: true })));
    });
    expect(screen.getByText(/2 issues — fix them before committing/)).toBeInTheDocument();
    expect(screen.getByRole('link', { name: 'unknown period: ghost' })).toHaveAttribute('href', '/era/?slug=era-b');
    expect(screen.getByRole('link', { name: 'listed but absent: era-b' })).toHaveAttribute('href', '/eras/');
    expect(screen.getByText(/with 2 files staged/)).toBeInTheDocument();
    expect(screen.getByText(/1 draft/)).toBeInTheDocument();
  });
});
