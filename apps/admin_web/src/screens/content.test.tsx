import { screen, waitFor, within } from '@testing-library/react';
import { describe, expect, it, vi } from 'vitest';

import * as D from '@/lib/content/draft';
import { validateDraft } from '@/lib/validation/validate-draft';

import { screenFiles } from '../../test/fixtures';
import { currentDraft, renderApp } from '../../test/render';
import { router } from '../../test/router';
import { ContentScreen } from './content';

describe('Content screen (periods & eras)', () => {
  it('the screen fixture validates clean', () => {
    expect(validateDraft(D.draftFromLoad('s', screenFiles())).issues).toEqual([]);
  });

  it('lists periods in order with their eras nested, and counts', () => {
    renderApp(<ContentScreen />, { files: screenFiles(), route: '/eras/' });
    const tree = screen.getByRole('list', { name: 'Periods and eras' });
    expect(within(tree).getAllByRole('button', { pressed: false }).map((b) => b.textContent)).toEqual([
      expect.stringContaining('period-1 · 2 eras'),
      expect.stringContaining('period-2 · 0 eras'),
    ]);
    expect(within(tree).getByRole('link', { name: /Era A/ })).toHaveAttribute('href', '/era/?slug=era-a');
  });

  it('selecting a period opens its pane; editing and staging writes the period', async () => {
    const { user } = renderApp(<ContentScreen />, { files: screenFiles(), route: '/eras/' });
    await user.click(screen.getByRole('button', { name: /^Kỳ Hai period-2/ }));
    expect(router.replace).toHaveBeenCalledWith('/eras/?period=period-2');
    const en = await screen.findByRole('textbox', { name: 'Title (en)' });
    await user.type(en, 'Second');
    await user.click(screen.getByRole('button', { name: 'Stage changes' }));
    const p = D.periods(currentDraft()).find((x) => x.id === 'period-2')!;
    expect(p.title).toEqual({ vi: 'Kỳ Hai', en: 'Second' });
    // untouched yearRange keeps its exact shape (no startYear/endYear added)
    expect(p.yearRange).toEqual({ display: { vi: 'y' } });
    expect(await screen.findByText(/Staged\. Commit it from Publish/)).toBeInTheDocument();
  });

  it('accent must be #rrggbb before staging', async () => {
    const { user } = renderApp(<ContentScreen />, { files: screenFiles(), route: '/eras/?period=period-1' });
    const accent = await screen.findByLabelText('Accent');
    await user.clear(accent);
    await user.type(accent, '#12');
    expect(screen.getByText('Use #rrggbb')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Stage changes' })).toBeDisabled();
  });

  it('editing the year range writes signed years', async () => {
    const { user } = renderApp(<ContentScreen />, { files: screenFiles(), route: '/eras/?period=period-1' });
    await user.clear(await screen.findByLabelText('Start year'));
    await user.type(screen.getByLabelText('Start year'), '2879');
    await user.click(screen.getByLabelText('Start BCE'));
    await user.click(screen.getByRole('button', { name: 'Stage changes' }));
    expect(D.periods(currentDraft())[0]!.yearRange).toMatchObject({ startYear: -2879, endYear: 0 });
  });

  it('reorders periods and eras with the arrows (end buttons disabled)', async () => {
    const { user } = renderApp(<ContentScreen />, { files: screenFiles(), route: '/eras/' });
    expect(screen.getByRole('button', { name: 'Move Kỳ Một up' })).toBeDisabled();
    await user.click(screen.getByRole('button', { name: 'Move Kỳ Một down' }));
    expect(D.periodsInOrder(currentDraft()).map((p) => p.id)).toEqual(['period-2', 'period-1']);
    await user.click(screen.getByRole('button', { name: 'Move Era B up' }));
    expect(D.eraBySlug(currentDraft(), 'era-b')!.order).toBe(0);
  });

  it('moves an era to another period from its menu', async () => {
    const { user } = renderApp(<ContentScreen />, { files: screenFiles(), route: '/eras/' });
    await user.click(screen.getByRole('button', { name: 'Move Era A to another period' }));
    await user.click(await screen.findByRole('menuitem', { name: 'Kỳ Hai' }));
    expect(D.eraBySlug(currentDraft(), 'era-a')!.period).toBe('period-2');
  });

  it('refuses to delete a period that still has eras, listing them', async () => {
    const { user } = renderApp(<ContentScreen />, { files: screenFiles(), route: '/eras/?period=period-1' });
    await user.click(await screen.findByRole('button', { name: 'Delete period' }));
    expect(await screen.findByText('Move or delete these eras first: era-a, era-b')).toBeInTheDocument();
  });

  it('deletes an empty period after confirming', async () => {
    const { user } = renderApp(<ContentScreen />, { files: screenFiles(), route: '/eras/?period=period-2' });
    await user.click(await screen.findByRole('button', { name: 'Delete period' }));
    await user.click(await screen.findByRole('button', { name: 'Delete' }));
    expect(D.periods(currentDraft()).map((p) => p.id)).toEqual(['period-1']);
    expect(router.replace).toHaveBeenLastCalledWith('/eras/');
  });

  it('new period: id follows the vi title until edited, then selects it', async () => {
    const { user } = renderApp(<ContentScreen />, { files: screenFiles(), route: '/eras/' });
    await user.click(screen.getByRole('button', { name: /New period/ }));
    await user.type(screen.getByRole('textbox', { name: 'Title (vi)' }), 'Bắc thuộc lần ba');
    expect(screen.getByLabelText('Id')).toHaveValue('bac-thuoc-lan-ba');
    await user.click(screen.getByRole('button', { name: 'Create' }));
    const p = D.periods(currentDraft()).at(-1)!;
    expect(p).toMatchObject({ id: 'bac-thuoc-lan-ba', order: 2, accent: '#5f8f74', title: { vi: 'Bắc thuộc lần ba' } });
    expect(router.replace).toHaveBeenLastCalledWith('/eras/?period=bac-thuoc-lan-ba');
  });

  it('new era requires slug, vi title and a primary source; creates it as a draft and opens it', async () => {
    const { user } = renderApp(<ContentScreen />, { files: screenFiles(), route: '/eras/' });
    await user.click(screen.getByRole('button', { name: 'Add era to Kỳ Hai' }));
    await user.type(screen.getByRole('textbox', { name: 'Title (vi)' }), 'Nhà Lý');
    await user.click(screen.getByRole('button', { name: 'Create' }));
    expect(screen.getByRole('alert')).toHaveTextContent('primary source work are required');
    await user.type(screen.getByLabelText(/^Work/), 'Đại Việt sử ký toàn thư');
    await user.click(screen.getByRole('button', { name: 'Create' }));
    const era = D.eraBySlug(currentDraft(), 'nha-ly')!;
    expect(era).toMatchObject({ period: 'period-2', draft: true, order: 2, events: [{ ref: 'nha-ly-event-1' }] });
    expect(D.eventById(currentDraft(), 'nha-ly-event-1')).toMatchObject({ citation: { work: 'Đại Việt sử ký toàn thư' } });
    expect(router.push).toHaveBeenLastCalledWith('/era/?slug=nha-ly');
  });

  it('asks before discarding unstaged pane edits when switching period', async () => {
    const confirm = vi.spyOn(window, 'confirm').mockReturnValue(false);
    const { user } = renderApp(<ContentScreen />, { files: screenFiles(), route: '/eras/?period=period-1' });
    await user.type(await screen.findByRole('textbox', { name: 'Kicker (en)' }), 'x');
    await waitFor(() => expect(screen.getByText('Unstaged edits')).toBeInTheDocument());
    await user.click(screen.getByRole('button', { name: /^Kỳ Hai period-2/ }));
    expect(confirm).toHaveBeenCalled();
    expect(router.replace).not.toHaveBeenCalledWith('/eras/?period=period-2');
    confirm.mockRestore();
  });

  it('shows an issue badge on an era with validation problems', async () => {
    const files = screenFiles();
    files['content/eras/era-b.json'] = files['content/eras/era-b.json']!.replace('"period-1"', '"ghost"');
    renderApp(<ContentScreen />, { files, route: '/eras/' });
    expect(screen.getByText('Eras with no period')).toBeInTheDocument();
    expect(await screen.findByTitle('1 validation issue(s)')).toHaveTextContent('1');
  });
});
