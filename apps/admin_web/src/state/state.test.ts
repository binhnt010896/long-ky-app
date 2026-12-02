import { act } from '@testing-library/react';
import { del, get } from 'idb-keyval';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

import { CmsApiClient } from '@/lib/api/cms-api-client';
import { FakeBackend } from '@/lib/api/fake-backend';
import * as D from '@/lib/content/draft';
import { readFileBytes } from '@/lib/media/image';

import { screenFiles } from '../../test/fixtures';
import { CommitConflictError, useDraftStore } from './draft-store';
import { SAVE_DEBOUNCE_MS, clearSavedDraft, flushDraftSave, loadSavedDraft, saveDraftSoon, savedDraftBlob } from './draft-persistence';
import { useMediaSession } from './media-session';
import { setApi } from './services';
import { applyTheme, readStoredPrefs, useTheme } from './theme';
import { confirmDiscardUnstaged, useUnsaved } from './unsaved';

function withBackend(b = new FakeBackend({ files: screenFiles() })) {
  setApi(new CmsApiClient({ baseUrl: 'https://api.test', idToken: async () => 't', fetch: b.fetch }));
  return b;
}

beforeEach(async () => {
  useDraftStore.getState().reset();
  await del('cms.draft.u1');
  await del('cms.draft.u2');
});

describe('draft store', () => {
  it('load → ready; load failure → error with message', async () => {
    const b = withBackend();
    await useDraftStore.getState().load('u1');
    expect(useDraftStore.getState()).toMatchObject({ status: 'ready', owner: 'u1' });
    expect(useDraftStore.getState().draft!.baseSha).toBe('sha-0');
    b.failNext['GET /content'] = { status: 502, error: 'GitHub API GET → 502' };
    await useDraftStore.getState().load('u1');
    expect(useDraftStore.getState()).toMatchObject({ status: 'error', error: 'GitHub API GET → 502' });
  });

  it('apply returns the rule message and changes nothing when refused', async () => {
    withBackend();
    await useDraftStore.getState().load('u1');
    const before = useDraftStore.getState().draft;
    expect(useDraftStore.getState().apply((d) => D.deletePeriod(d, 'period-1'))).toMatch(/Still has eras/);
    expect(useDraftStore.getState().draft).toBe(before);
    expect(useDraftStore.getState().apply((d) => D.editFile(d, 'x.json', '{'))).toMatch(/line 1/);
  });

  it('apply before load is refused; unexpected errors propagate', () => {
    expect(useDraftStore.getState().apply((d) => d)).toMatch(/hasn’t loaded/);
    useDraftStore.setState({ draft: D.draftFromLoad('s', {}), status: 'ready' });
    expect(() => useDraftStore.getState().apply(() => { throw new TypeError('bug'); })).toThrow('bug');
  });

  it('commit sends the diff, settles, and keeps edits made while it was in flight', async () => {
    const b = withBackend();
    await useDraftStore.getState().load('u1');
    useDraftStore.getState().apply((d) => D.moveEraToPeriod(d, 'era-b', 'period-2'));
    const p = useDraftStore.getState().commit('m');
    // an edit lands while the request is in flight
    useDraftStore.getState().apply((d) => D.updatePerson(d, 'person-2', (x) => ({ ...x, bio: { vi: 'b' } })));
    await p;
    const d = useDraftStore.getState().draft!;
    expect(b.commits[0]!.files).toHaveProperty(['content/eras/era-b.json']);
    expect(d.baseSha).toBe('sha-1');
    expect(Object.keys(D.pendingChanges(d))).toEqual(['content/people.json']);
  });

  it('commit with nothing pending does nothing; a 409 throws CommitConflictError and keeps the draft', async () => {
    const b = withBackend();
    await useDraftStore.getState().load('u1');
    await useDraftStore.getState().commit('m');
    expect(b.commits).toHaveLength(0);
    useDraftStore.getState().apply((d) => D.moveEraToPeriod(d, 'era-b', 'period-2'));
    b.moveMain();
    await expect(useDraftStore.getState().commit('m')).rejects.toBeInstanceOf(CommitConflictError);
    expect(D.isDirty(useDraftStore.getState().draft!)).toBe(true);
  });

  it('reload clears the saved copy and fetches main again', async () => {
    const b = withBackend();
    await useDraftStore.getState().load('u1');
    useDraftStore.getState().apply((d) => D.moveEraToPeriod(d, 'era-b', 'period-2'));
    await flushDraftSave();
    expect(await loadSavedDraft('u1')).not.toBeNull();
    b.moveMain();
    await useDraftStore.getState().reload();
    expect(await loadSavedDraft('u1')).toBeNull();
    expect(useDraftStore.getState().draft!.baseSha).toBe(b.sha);
    expect(D.isDirty(useDraftStore.getState().draft!)).toBe(false);
  });
});

describe('draft persistence (restore after reload)', () => {
  afterEach(() => vi.useRealTimers());

  it('debounces saves and stores pending changes per uid', async () => {
    vi.useFakeTimers();
    const d = D.withFile(D.draftFromLoad('s1', { 'a.json': '{}' }), 'a.json', '{"x":1}');
    saveDraftSoon('u1', d);
    saveDraftSoon('u1', d);
    expect(await loadSavedDraft('u1')).toBeNull();
    await vi.advanceTimersByTimeAsync(SAVE_DEBOUNCE_MS + 10);
    vi.useRealTimers();
    await new Promise((r) => setTimeout(r, 10));
    const saved = (await loadSavedDraft('u1'))!;
    expect(saved).toMatchObject({ uid: 'u1', baseSha: 's1', pendingChanges: { 'a.json': '{"x":1}' } });
    expect(await loadSavedDraft('u2')).toBeNull();
    expect(new TextDecoder().decode(await readFileBytes(savedDraftBlob(saved)))).toContain('"baseSha": "s1"');
  });

  it('an empty diff clears the saved copy; clear cancels a pending save', async () => {
    const base = D.draftFromLoad('s1', { 'a.json': '{}' });
    saveDraftSoon('u1', D.withFile(base, 'a.json', '{"x":1}'));
    await flushDraftSave();
    saveDraftSoon('u1', base);
    await flushDraftSave();
    expect(await get('cms.draft.u1')).toBeUndefined();
    saveDraftSoon('u1', D.withFile(base, 'a.json', '{"y":1}'));
    await clearSavedDraft('u1');
    await flushDraftSave();
    expect(await loadSavedDraft('u1')).toBeNull();
  });
});

describe('media session', () => {
  it('records bytes and object URLs, revoking replaced ones and on clear', () => {
    useMediaSession.getState().markReplaced('a.png', new Uint8Array([1]), 'image/png');
    const first = useMediaSession.getState().replaced['a.png']!.url;
    useMediaSession.getState().markReplaced('a.png', new Uint8Array([2]), 'image/png');
    expect(URL.revokeObjectURL).toHaveBeenCalledWith(first);
    useMediaSession.getState().clear();
    expect(useMediaSession.getState().replaced).toEqual({});
  });
});

describe('theme', () => {
  beforeEach(() => localStorage.clear());

  it('defaults to system + gold', () => {
    expect(readStoredPrefs()).toEqual({ mode: 'system', accent: 'gold' });
  });

  it('reads the Flutter app’s stored choice (flutter.* keys) so nobody’s pick is lost', () => {
    localStorage.setItem('flutter.cms.themeMode', '2');
    localStorage.setItem('flutter.cms.seedColor', '"slate"');
    expect(readStoredPrefs()).toEqual({ mode: 'dark', accent: 'slate' });
    localStorage.setItem('flutter.cms.seedColor', 'not json');
    expect(readStoredPrefs().accent).toBe('gold');
  });

  it('new keys win, persist, and apply to <html>', () => {
    localStorage.setItem('flutter.cms.themeMode', '2');
    useTheme.getState().setMode('light');
    useTheme.getState().setAccent('oxblood');
    expect(readStoredPrefs()).toEqual({ mode: 'light', accent: 'oxblood' });
    expect(document.documentElement.dataset.theme).toBe('light');
    expect(document.documentElement.dataset.accent).toBe('oxblood');
    applyTheme('system', 'gold');
    expect(document.documentElement.dataset.theme).toBeUndefined();
    expect(document.documentElement.dataset.accent).toBeUndefined();
    useTheme.getState().hydrate();
    expect(useTheme.getState()).toMatchObject({ mode: 'light', accent: 'oxblood' });
  });

  it('still works when storage throws', () => {
    const spy = vi.spyOn(Storage.prototype, 'getItem').mockImplementation(() => {
      throw new Error('blocked');
    });
    const set = vi.spyOn(Storage.prototype, 'setItem').mockImplementation(() => {
      throw new Error('blocked');
    });
    expect(readStoredPrefs()).toEqual({ mode: 'system', accent: 'gold' });
    act(() => useTheme.getState().setMode('dark'));
    expect(useTheme.getState().mode).toBe('dark');
    spy.mockRestore();
    set.mockRestore();
  });
});

describe('unsaved edits', () => {
  it('tracks dirty forms and confirms before discarding', () => {
    expect(confirmDiscardUnstaged()).toBe(true);
    useUnsaved.getState().setDirty('a', true);
    useUnsaved.getState().setDirty('a', true);
    const c = vi.spyOn(window, 'confirm').mockReturnValueOnce(false).mockReturnValueOnce(true);
    expect(confirmDiscardUnstaged()).toBe(false);
    expect(useUnsaved.getState().anyDirty()).toBe(true);
    expect(confirmDiscardUnstaged()).toBe(true);
    expect(useUnsaved.getState().anyDirty()).toBe(false);
    useUnsaved.getState().setDirty('b', true);
    useUnsaved.getState().setDirty('b', false);
    expect(useUnsaved.getState().anyDirty()).toBe(false);
    c.mockRestore();
  });
});
