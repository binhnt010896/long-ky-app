import { screen, within } from '@testing-library/react';
import { describe, expect, it } from 'vitest';

import * as D from '@/lib/content/draft';

import { screenFiles } from '../../test/fixtures';
import { currentDraft, renderApp } from '../../test/render';
import { router } from '../../test/router';
import { PeopleScreen } from './people';

const open = (route = '/people/', files = screenFiles()) => renderApp(<PeopleScreen />, { files, route });
const listNames = () => within(screen.getByRole('list', { name: 'People' })).getAllByRole('listitem').map((li) => li.textContent);

describe('People screen', () => {
  it('lists people sorted by en name with search and filters', async () => {
    const { user } = open();
    expect(listNames()).toEqual([expect.stringContaining('Dinh Bo Linh'), expect.stringContaining('Le Hoan'), expect.stringContaining('Ngo Quyen')]);
    await user.type(screen.getByRole('searchbox', { name: 'Search people' }), 'hoàn');
    expect(listNames()).toEqual([expect.stringContaining('Le Hoan')]);
    await user.clear(screen.getByRole('searchbox', { name: 'Search people' }));
    await user.click(screen.getByRole('button', { name: 'Missing portrait' }));
    expect(listNames()).toHaveLength(2);
    await user.click(screen.getByRole('button', { name: 'Missing portrait' }));
    await user.click(screen.getByRole('button', { name: 'Unused' }));
    expect(listNames()).toEqual([expect.stringContaining('Dinh Bo Linh')]);
  });

  it('edits name/epithet/bio; an emptied epithet is removed', async () => {
    const files = screenFiles();
    files['content/people.json'] = files['content/people.json']!.replace('"name": {\n        "vi": "Lê Hoàn"', '"epithet": {\n        "vi": "Vua"\n      },\n      "name": {\n        "vi": "Lê Hoàn"');
    const { user } = open('/people/?id=person-2', files);
    await user.clear(screen.getByRole('textbox', { name: 'Epithet (vi)' }));
    await user.type(screen.getByRole('textbox', { name: 'Bio (vi)' }), 'Vua Lê Đại Hành');
    await user.click(screen.getByRole('button', { name: 'Stage changes' }));
    const p = D.personById(currentDraft(), 'person-2')!;
    expect(p).not.toHaveProperty('epithet');
    expect(p.bio).toEqual({ vi: 'Vua Lê Đại Hành' });
  });

  it('shows images, legacy portrait caption, narration and "Used in"', () => {
    open('/people/?id=person-1');
    expect(screen.getByRole('button', { name: /Add avatar/ })).toBeInTheDocument();
    expect(screen.getByText(/Legacy 3-part sheet/)).toBeInTheDocument();
    expect(screen.getByText('Narration is queued but not generated yet.')).toBeInTheDocument();
    expect(screen.getByText('era-a')).toBeInTheDocument();
    expect(screen.getByRole('checkbox', { name: /Photo fidelity confirmed/ })).not.toBeChecked();
  });

  it('Add avatar creates the ref at the conventional path and opens the upload dialog', async () => {
    const { user } = open('/people/?id=person-2');
    await user.click(screen.getByRole('button', { name: /Add avatar/ }));
    expect(D.personById(currentDraft(), 'person-2')!.avatar).toEqual({
      id: 'person-2-avatar',
      type: 'image',
      flagship: 'eras/era-a/characters/person-2-avatar.png',
      reduced: 'eras/era-a/characters/person-2-avatar.png',
    });
    expect(await screen.findByRole('dialog', { name: 'eras/era-a/characters/person-2-avatar.png' })).toBeInTheDocument();
  });

  it('refuses to delete someone a standalone event features, saying so (B3)', async () => {
    const files = screenFiles();
    // take person-1 off era-a's roster: only the standalone event "rieng" still features them
    files['content/eras/era-a.json'] = files['content/eras/era-a.json']!.replace('{\n      "ref": "person-1"\n    },\n    ', '');
    const { user } = open('/people/?id=person-1', files);
    await user.click(screen.getByRole('button', { name: 'Delete person' }));
    const dialog = await screen.findByRole('dialog', { name: 'Can’t delete this person' });
    expect(dialog).toHaveTextContent('Featured by standalone events: rieng');
    expect(D.personById(currentDraft(), 'person-1')).not.toBeNull();
  });

  it('deletes an unreferenced person after confirming', async () => {
    const { user } = open('/people/?id=person-3');
    await user.click(screen.getByRole('button', { name: 'Delete person' }));
    await user.click(await screen.findByRole('button', { name: 'Delete' }));
    expect(D.personById(currentDraft(), 'person-3')).toBeNull();
    expect(router.replace).toHaveBeenLastCalledWith('/people/');
  });

  it('new person: id suggested from the name, selected after creating', async () => {
    const { user } = open();
    await user.click(screen.getByRole('button', { name: /New person/ }));
    await user.type(screen.getByLabelText('Name (vi)'), 'Trần Hưng Đạo');
    expect(screen.getByLabelText('Id')).toHaveValue('tran-hung-dao');
    await user.click(screen.getByRole('button', { name: 'Create' }));
    expect(D.personById(currentDraft(), 'tran-hung-dao')).toEqual({ id: 'tran-hung-dao', name: { vi: 'Trần Hưng Đạo', en: 'Trần Hưng Đạo' } });
    expect(router.replace).toHaveBeenLastCalledWith('/people/?id=tran-hung-dao');
  });

  it('refuses a duplicate id', async () => {
    const { user } = open();
    await user.click(screen.getByRole('button', { name: /New person/ }));
    await user.type(screen.getByLabelText('Name (vi)'), 'x');
    await user.clear(screen.getByLabelText('Id'));
    await user.type(screen.getByLabelText('Id'), 'person-1');
    await user.click(screen.getByRole('button', { name: 'Create' }));
    expect(await screen.findByText('A person with id "person-1" already exists')).toBeInTheDocument();
  });
});
