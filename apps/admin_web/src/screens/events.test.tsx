import { screen, within } from '@testing-library/react';
import { describe, expect, it } from 'vitest';

import * as D from '@/lib/content/draft';
import { parseJson } from '@/lib/content/json';
import type { JsonObject } from '@/lib/content/types';

import { screenFiles } from '../../test/fixtures';
import { currentDraft, renderApp } from '../../test/render';
import { router } from '../../test/router';
import { EventsScreen } from './events';

const open = (route = '/events/') => renderApp(<EventsScreen />, { files: screenFiles(), route });
const rows = () => within(screen.getByRole('list', { name: 'Events' })).getAllByRole('listitem');

describe('Events screen', () => {
  it('shows the registry with era / standalone chips and counts', () => {
    open();
    expect(screen.getByText(/events, /).textContent).toMatch(/4 events, 1 standalone/);
    expect(rows()).toHaveLength(4);
    expect(within(rows()[3]!).getByText('Standalone')).toBeInTheDocument();
  });

  it('filters by standalone, by era, and by search (diacritics ignored)', async () => {
    const { user } = open();
    await user.selectOptions(screen.getByLabelText('Show'), '~standalone');
    expect(rows()).toHaveLength(1);
    await user.selectOptions(screen.getByLabelText('Show'), 'era-a');
    expect(rows()).toHaveLength(2);
    await user.selectOptions(screen.getByLabelText('Show'), '*');
    await user.type(screen.getByLabelText('Search'), 'bach dang');
    expect(rows()).toHaveLength(1);
    await user.clear(screen.getByLabelText('Search'));
    await user.type(screen.getByLabelText('Search'), 'zzz');
    expect(screen.getByText('No events match.')).toBeInTheDocument();
  });

  it('the narration badge appears only for a generated clip', () => {
    open();
    expect(screen.getAllByRole('img', { name: /Narration · 1:15/ })).toHaveLength(1);
  });

  it('new standalone event: id from the vi title, required fields, hero slot, figures limited to rosters', async () => {
    const { user } = open();
    await user.click(screen.getByRole('button', { name: /New standalone event/ }));
    const sheet = screen.getByRole('dialog', { name: 'New standalone event' });
    await user.type(within(sheet).getByRole('textbox', { name: 'Title (vi)' }), 'Khởi nghĩa Lam Sơn');
    expect(within(sheet).getByLabelText('Id')).toHaveValue('khoi-nghia-lam-son');
    await user.click(within(sheet).getByRole('button', { name: 'Create' }));
    expect(within(sheet).getByRole('alert')).toHaveTextContent('citation work are required');
    await user.type(within(sheet).getByLabelText(/^Work/), 'Lam Sơn thực lục');
    // figures: person-3 is on no roster → not offered for a standalone event
    await user.type(within(sheet).getByRole('searchbox', { name: 'Search figures' }), 'Đinh');
    expect(within(sheet).queryByRole('option', { name: /Đinh Bộ Lĩnh/ })).toBeNull();
    await user.clear(within(sheet).getByRole('searchbox', { name: 'Search figures' }));
    await user.type(within(sheet).getByRole('searchbox', { name: 'Search figures' }), 'ngo');
    await user.click(within(sheet).getByRole('option', { name: /Ngô Quyền/ }));
    // dated year → display suggested automatically (B10)
    await user.click(within(sheet).getByRole('checkbox', { name: /Has a numeric year/ }));
    await user.clear(within(sheet).getByLabelText('Year'));
    await user.type(within(sheet).getByLabelText('Year'), '1418');
    expect(within(sheet).getByRole('textbox', { name: 'Year shown (vi)' })).toHaveValue('1418');
    expect(within(sheet).getByRole('textbox', { name: 'Year shown (en)' })).toHaveValue('1418 CE');
    await user.click(within(sheet).getByRole('checkbox', { name: /Hero image \(required/ }));
    expect(within(sheet).getByLabelText('Source path in long-ky-sources')).toHaveValue('events/khoi-nghia-lam-son/hero.png');
    await user.click(within(sheet).getByRole('button', { name: 'Create' }));
    const e = D.eventById(currentDraft(), 'khoi-nghia-lam-son')!;
    expect(Object.keys(e).slice(0, 2)).toEqual(['id', 'slug']);
    expect(e).toMatchObject({
      year: { display: { vi: '1418', en: '1418 CE' }, value: 1418 },
      figureIds: ['person-1'],
      citation: { work: 'Lam Sơn thực lục' },
      hero: { flagship: 'events/khoi-nghia-lam-son/hero.png', role: 'hero' },
    });
    expect(D.eraSlugOfEvent(currentDraft(), 'khoi-nghia-lam-son')).toBeNull();
  });

  it('editing keeps slug, key order and untouched shapes (B11); only the edited field diffs', async () => {
    const { user } = open();
    await user.click(screen.getByRole('button', { name: 'Edit Trận Bạch Đằng' }));
    const sheet = screen.getByRole('dialog', { name: 'Edit event' });
    expect(within(sheet).getByLabelText('Id')).toBeDisabled();
    const sum = within(sheet).getByRole('textbox', { name: 'Summary (en)' });
    await user.clear(sum);
    await user.type(sum, 'A famous victory');
    await user.click(within(sheet).getByRole('button', { name: 'Stage changes' }));
    const before = parseJson(screenFiles()['content/events.json']!) as { events: JsonObject[] };
    const after = parseJson(currentDraft().files['content/events.json']!) as { events: JsonObject[] };
    expect(after.events[0]).toEqual({ ...before.events[0], summary: { vi: 'Thắng quân Nam Hán', en: 'A famous victory' } });
    expect(Object.keys(after.events[0]!)).toEqual(Object.keys(before.events[0]!));
  });

  it('related events: the chosen ones always show and can be removed (B4)', async () => {
    const { user } = open();
    await user.click(screen.getByRole('button', { name: 'Edit Thành Cổ Loa' }));
    const sheet = screen.getByRole('dialog', { name: 'Edit event' });
    const chosen = within(sheet).getByRole('group', { name: /Related events/ });
    await user.click(within(chosen).getByRole('button', { name: 'Remove Trận Bạch Đằng' }));
    await user.click(within(sheet).getByRole('button', { name: 'Stage changes' }));
    expect(D.eventById(currentDraft(), 'co-loa')).not.toHaveProperty('relatedEventIds');
  });

  it('in an era, picking someone off the roster adds them to it', async () => {
    const { user } = open();
    await user.click(screen.getByRole('button', { name: 'Edit Định đô Hoa Lư' }));
    const sheet = screen.getByRole('dialog', { name: 'Edit event' });
    await user.type(within(sheet).getByRole('searchbox', { name: 'Search figures' }), 'dinh bo');
    await user.click(within(sheet).getByRole('option', { name: /Đinh Bộ Lĩnh/ }));
    await user.click(within(sheet).getByRole('button', { name: 'Stage changes' }));
    expect((D.eraBySlug(currentDraft(), 'era-b')!.characters as JsonObject[]).map((c) => c.ref)).toEqual(['person-3']);
  });

  it('closing the sheet with edits asks first', async () => {
    const { user } = open();
    await user.click(screen.getByRole('button', { name: 'Edit Thành Cổ Loa' }));
    await user.type(screen.getByRole('textbox', { name: 'Title (en)' }), 'Co Loa');
    await user.click(screen.getByRole('button', { name: 'Cancel' }));
    expect(screen.getByRole('dialog', { name: 'Discard these edits?' })).toBeInTheDocument();
    await user.click(screen.getByRole('button', { name: 'Discard' }));
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(D.isDirty(currentDraft())).toBe(false);
  });

  it('moves an event into an era from its menu; remove-from-era respects the last-event rule', async () => {
    const { user } = open();
    expect(screen.getByRole('button', { name: 'Already standalone' })).toBeDisabled();
    expect(screen.getByRole('button', { name: 'An era keeps at least one event' })).toBeDisabled(); // hoa-lu, alone in era-b
    await user.click(screen.getByRole('button', { name: 'Add Sự kiện riêng to an era' }));
    await user.click(await screen.findByRole('menuitem', { name: 'era-b' }));
    expect(D.eraSlugOfEvent(currentDraft(), 'rieng')).toBe('era-b');
    expect(screen.queryAllByRole('button', { name: 'Already standalone' })).toHaveLength(0);
    // era-b now has two events, so either can leave it
    await user.click(screen.getByRole('button', { name: /Remove Định đô Hoa Lư from its era/ }));
    expect(D.eraSlugOfEvent(currentDraft(), 'hoa-lu')).toBeNull();
  });

  it('delete lists era, related links and streets, and needs the id typed', async () => {
    const { user } = open();
    await user.click(screen.getByRole('button', { name: 'Delete Trận Bạch Đằng permanently' }));
    const dialog = screen.getByRole('dialog', { name: /Delete “Trận Bạch Đằng”/ });
    expect(dialog).toHaveTextContent('Removed from era: era-a');
    expect(dialog).toHaveTextContent('Also removed from “Related events” on: co-loa');
    expect(dialog).toHaveTextContent('Street “Ngô Quyền” names only this event — the street is removed too.');
    await user.type(within(dialog).getByRole('textbox'), 'bach-dang');
    await user.click(within(dialog).getByRole('button', { name: 'Delete permanently' }));
    expect(D.eventById(currentDraft(), 'bach-dang')).toBeNull();
    expect(currentDraft().files['content/streets/hcm.json']).not.toContain('ngo-quyen-st');
  });

  it('?id= opens that event, then clears the URL', async () => {
    open('/events/?id=hoa-lu');
    expect(await screen.findByRole('dialog', { name: 'Edit event' })).toBeInTheDocument();
    expect(router.replace).toHaveBeenCalledWith('/events/');
  });
});

describe('event sheet keeps nested shapes', () => {
  it('re-staging an untouched event with citation {work, section, author} changes nothing', async () => {
    const files = screenFiles();
    files['content/events.json'] = files['content/events.json']!.replace(
      '"citation": {\n        "work": "Toàn thư"\n      },\n      "hero"',
      '"citation": {\n        "work": "Toàn thư",\n        "section": {\n          "vi": "Quyển 5",\n          "en": "Book 5"\n        },\n        "author": "Ngô Sĩ Liên"\n      },\n      "pullQuote": {\n        "text": {\n          "vi": "q"\n        },\n        "attribution": {\n          "vi": "a"\n        }\n      },\n      "anniversary": {\n        "month": 3,\n        "day": 10,\n        "calendar": "lunar"\n      },\n      "hero"',
    );
    const { user } = renderApp(<EventsScreen />, { files, route: '/events/' });
    await user.click(screen.getByRole('button', { name: 'Edit Trận Bạch Đằng' }));
    await user.click(within(screen.getByRole('dialog', { name: 'Edit event' })).getByRole('button', { name: 'Stage changes' }));
    expect(D.pendingChanges(currentDraft())).toEqual({});
  });
});
