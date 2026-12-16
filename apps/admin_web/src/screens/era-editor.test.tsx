import { act, screen, waitFor, within } from '@testing-library/react';
import { describe, expect, it } from 'vitest';

import * as D from '@/lib/content/draft';
import { useDraftStore } from '@/state/draft-store';

import { screenFiles } from '../../test/fixtures';
import { currentDraft, renderApp } from '../../test/render';
import { router } from '../../test/router';
import { EraScreen, stageRaw } from './era-editor';

const open = (files = screenFiles()) => renderApp(<EraScreen />, { files, route: '/era/?slug=era-a' });

describe('Era editor', () => {
  it('shows the era, its events count, and a not-found state', () => {
    open();
    expect(screen.getByRole('heading', { level: 1 })).toHaveTextContent('Era A');
    expect(screen.getByText('2 events')).toBeInTheDocument();
    renderApp(<EraScreen />, { files: screenFiles(), route: '/era/?slug=nope' });
    expect(screen.getByText(/isn’t in the loaded draft/)).toBeInTheDocument();
  });

  it('Text tab stages bilingual fields; Draft on/off writes or removes the key', async () => {
    const { user } = open();
    await user.type(screen.getByRole('textbox', { name: 'Overview (vi)' }), 'Tổng quan');
    await user.click(screen.getByRole('checkbox', { name: /Draft/ }));
    await user.click(screen.getByRole('button', { name: 'Stage changes' }));
    let era = D.eraBySlug(currentDraft(), 'era-a')!;
    expect(era.overview).toEqual({ vi: 'Tổng quan' });
    expect(era.draft).toBe(true);
    await user.click(screen.getByRole('checkbox', { name: /Draft/ }));
    await user.click(screen.getByRole('button', { name: 'Stage changes' }));
    era = D.eraBySlug(currentDraft(), 'era-a')!;
    expect(era).not.toHaveProperty('draft');
  });

  it('Events tab: reading order, reorder, remove-from-era rules, add existing standalone', async () => {
    const { user } = open();
    await user.click(screen.getByRole('tab', { name: 'Events' }));
    const list = screen.getByRole('list', { name: 'Events in reading order' });
    expect(within(list).getAllByRole('listitem').map((li) => li.textContent)).toEqual([
      expect.stringContaining('Trận Bạch Đằng'),
      expect.stringContaining('Thành Cổ Loa'),
    ]);
    await user.click(screen.getByRole('button', { name: 'Move Thành Cổ Loa up' }));
    expect(D.eventIdsByEra(currentDraft())['era-a']).toEqual(['co-loa', 'bach-dang']);
    await user.click(screen.getByRole('button', { name: /Remove Trận Bạch Đằng from this era/ }));
    expect(D.eventIdsByEra(currentDraft())['era-a']).toEqual(['co-loa']);
    expect(screen.getByRole('button', { name: 'An era keeps at least one event' })).toBeDisabled();
    await user.click(screen.getByRole('button', { name: /Add existing event \(2 standalone\)/ }));
    await user.click(within(screen.getByRole('dialog')).getByRole('button', { name: /Sự kiện riêng/ }));
    expect(D.eventIdsByEra(currentDraft())['era-a']).toEqual(['co-loa', 'rieng']);
  });

  it('Images tab: cover, scene layers incl. non-image and video, event heroes', async () => {
    const { user } = open();
    await user.click(screen.getByRole('tab', { name: 'Images' }));
    expect(screen.getByText('eras/era-a/cover.png')).toBeInTheDocument();
    expect(screen.getByText('Layer 1 — back')).toBeInTheDocument();
    expect(screen.getByText('Layer 1 — video')).toBeInTheDocument();
    expect(screen.getByText(/Layer 2 — particles \(no image/)).toBeInTheDocument();
    expect(screen.getByText('Thành Cổ Loa — no hero image')).toBeInTheDocument();
    // unpublished video → Missing badge + Upload…
    expect(screen.getAllByText('Not published yet').length).toBeGreaterThan(0);
  });

  it('Raw JSON follows the draft: an Events-tab change is never reverted (B1)', async () => {
    const { user } = open();
    await user.click(screen.getByRole('tab', { name: 'Raw JSON' }));
    // a change made elsewhere while Raw shows the file, with no raw edit pending
    act(() => {
      useDraftStore.getState().apply((d) => D.reorderEvent(d, 'era-a', 'co-loa', 0));
    });
    await waitFor(() => expect(document.querySelector('.cm-content')!.textContent).toMatch(/co-loa.*bach-dang/s));
    expect(screen.getByRole('button', { name: 'Stage changes' })).toBeDisabled();
  });

  it('stageRaw validates JSON and reports line/column', () => {
    open();
    expect(stageRaw('content/eras/era-a.json', '{\n "x": }')).toMatch(/Invalid JSON: .*line 2/);
    expect(stageRaw('content/eras/era-a.json', '{"slug":"era-a","period":"period-1","order":0,"events":[]}')).toBeNull();
    expect(currentDraft().files['content/eras/era-a.json']).toBe('{\n  "slug": "era-a",\n  "period": "period-1",\n  "order": 0,\n  "events": []\n}\n');
  });

  it('delete era requires typing the slug, keeps its events as standalone, and returns to Content', async () => {
    const { user } = open();
    await user.click(screen.getByRole('button', { name: 'Delete era' }));
    const dialog = screen.getByRole('dialog');
    expect(dialog).toHaveTextContent('Its 2 events are kept, as standalone events');
    const del = within(dialog).getByRole('button', { name: 'Delete' });
    expect(del).toBeDisabled();
    await user.type(within(dialog).getByRole('textbox'), 'era-a');
    await user.click(del);
    expect(currentDraft().files['content/eras/era-a.json']).toBeUndefined();
    expect(D.standaloneEvents(currentDraft()).map((e) => e.id)).toEqual(expect.arrayContaining(['bach-dang', 'co-loa']));
    expect(router.push).toHaveBeenLastCalledWith('/eras/');
  });

  it('lists this era’s validation issues', () => {
    const files = screenFiles();
    files['content/eras/era-a.json'] = files['content/eras/era-a.json']!.replace('"period-1"', '"ghost"');
    open(files);
    expect(screen.getByRole('alert')).toHaveTextContent('unknown period: ghost');
  });

  it('an era whose JSON is broken offers Raw JSON only', async () => {
    const files = screenFiles();
    files['content/eras/era-a.json'] = '{ broken';
    const { user } = open(files);
    expect(screen.getByText(/doesn’t parse right now/)).toBeInTheDocument();
    await user.click(screen.getByRole('tab', { name: 'Raw JSON' }));
    expect(document.querySelector('.cm-content')!.textContent).toContain('{ broken');
  });
});
