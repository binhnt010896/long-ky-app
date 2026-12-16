import { act, fireEvent, screen, within } from '@testing-library/react';
import { describe, expect, it, vi } from 'vitest';

import * as D from '@/lib/content/draft';
import { useDraftStore } from '@/state/draft-store';
import { useUnsaved } from '@/state/unsaved';

import { screenFiles } from '../../test/fixtures';
import { renderApp } from '../../test/render';
import { router } from '../../test/router';
import { Shell } from './shell';

const open = (opts: Partial<Parameters<typeof renderApp>[1]> = {}) => renderApp(<Shell><p>page</p></Shell>, { files: screenFiles(), ...opts });

describe('Shell', () => {
  it('nav: Admins only for the superadmin; current section marked', () => {
    router.reset('/people/');
    open({ route: '/people/' });
    expect(screen.getByRole('link', { name: 'Admins' })).toBeInTheDocument();
    expect(screen.getByRole('link', { name: 'People' })).toHaveAttribute('aria-current', 'page');
  });

  it('an admin has no Admins link', () => {
    open({ role: 'admin' });
    expect(screen.queryByRole('link', { name: 'Admins' })).toBeNull();
  });

  it('the tray shows staged files and validity, with Review & publish', () => {
    open();
    expect(screen.getByText(/Nothing staged/)).toBeInTheDocument();
    expect(screen.getByText(/valid/)).toBeInTheDocument();
    act(() => {
      useDraftStore.getState().apply((d) => D.moveEraToPeriod(d, 'era-b', 'ghost'));
    });
    expect(screen.getByText(/1 file staged/)).toBeInTheDocument();
    expect(screen.getByText(/2 issues/)).toBeInTheDocument();
    expect(screen.getByRole('link', { name: /Review & publish/ })).toHaveAttribute('href', '/publish/');
  });

  it('⌘K opens the palette; diacritic-free search finds and opens a person', async () => {
    const { user } = open();
    fireEvent.keyDown(window, { key: 'k', metaKey: true });
    const input = await screen.findByPlaceholderText(/Jump to an era/);
    expect(screen.getByRole('option', { name: 'Overview' })).toBeInTheDocument();
    await user.type(input, 'ngo quyen');
    const opt = await screen.findByRole('option', { name: /Ngô Quyền · Ngo Quyen/ });
    await user.click(opt);
    expect(router.push).toHaveBeenCalledWith('/people/?id=person-1');
  });

  it('nav asks before discarding unstaged edits', async () => {
    const confirm = vi.spyOn(window, 'confirm').mockReturnValue(false);
    const { user } = open();
    act(() => useUnsaved.getState().setDirty('form', true));
    await user.click(screen.getByRole('link', { name: 'Events' }));
    expect(confirm).toHaveBeenCalled();
    expect(router.push).not.toHaveBeenCalled();
    confirm.mockReturnValue(true);
    await user.click(screen.getByRole('link', { name: 'Events' }));
    expect(router.push).toHaveBeenCalledWith('/events/');
    expect(useUnsaved.getState().anyDirty()).toBe(false);
    confirm.mockRestore();
  });

  it('closing the tab with staged changes is guarded', () => {
    open();
    const clean = new Event('beforeunload', { cancelable: true });
    window.dispatchEvent(clean);
    expect(clean.defaultPrevented).toBe(false);
    act(() => {
      useDraftStore.getState().apply((d) => D.moveEraToPeriod(d, 'era-b', 'period-2'));
    });
    const dirty = new Event('beforeunload', { cancelable: true });
    window.dispatchEvent(dirty);
    expect(dirty.defaultPrevented).toBe(true);
  });

  it('account menu: appearance; change password only for password admins; sign out', async () => {
    const { user, unmount } = open({ role: 'admin', provider: 'password' });
    await user.click(screen.getByRole('button', { name: 'Account menu' }));
    expect(await screen.findByRole('menuitem', { name: /Change password/ })).toBeInTheDocument();
    await user.click(screen.getByRole('menuitem', { name: /Appearance/ }));
    const dialog = await screen.findByRole('dialog', { name: 'Appearance' });
    await user.click(within(dialog).getByRole('radio', { name: 'Dark' }));
    expect(document.documentElement.dataset.theme).toBe('dark');
    await user.click(within(dialog).getByRole('radio', { name: /Teal/ }));
    expect(document.documentElement.dataset.accent).toBe('teal');
    unmount();
    const r2 = open();
    await r2.user.click(screen.getByRole('button', { name: 'Account menu' }));
    expect(await screen.findByRole('menuitem', { name: /Sign out/ })).toBeInTheDocument();
    expect(screen.queryByRole('menuitem', { name: /Change password/ })).toBeNull();
  });
});
