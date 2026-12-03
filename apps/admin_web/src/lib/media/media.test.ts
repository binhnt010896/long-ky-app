import { describe, expect, it } from 'vitest';

import * as D from '../content/draft';
import { fixtureFiles } from '../../../test/fixtures';
import { pngHasAlphaChannel, replacementWarnings, aspectOf, mimeFor, formatKB, formatMB } from './image';
import { MediaManifest, isVideoPath } from './media-manifest';
import { collectMediaRefs, defaultHeroPath, heroRef, personAssetPath, usageLabel } from './media-refs';
import { NarrationIndex, clipUrl, formatClock, isReady } from './narration';

describe('MediaManifest', () => {
  const m = MediaManifest.fromJson(JSON.stringify({ schemaVersion: 2, files: { 'a.png': { key: 'a.webp', v: '7' }, 'bad.png': { key: 'x' } } }));
  it('resolves published paths to cache-busted CDN URLs', () => {
    expect(m.isPublished('a.png')).toBe(true);
    expect(m.urlFor('a.png')).toBe('https://media.binh-nt.dev/media/a.webp?v=7');
    expect(m.isPublished('b.png')).toBe(false);
    expect(m.urlFor('b.png')).toBeNull();
    expect(m.urlFor('bad.png')).toBeNull();
  });
  it('tolerates a missing or broken file', () => {
    expect(MediaManifest.fromJson(undefined).isPublished('a.png')).toBe(false);
    expect(MediaManifest.fromJson('{').urlFor('a.png')).toBeNull();
  });
  it('isVideoPath', () => {
    expect(isVideoPath('x/LOOP.MP4')).toBe(true);
    expect(isVideoPath('x.png')).toBe(false);
  });
});

describe('collectMediaRefs (ported + standalone heroes + videos)', () => {
  function draft() {
    const files = fixtureFiles();
    const asset = (p: string) => ({ id: p, type: 'image', flagship: p, reduced: p });
    files['content/periods.json'] = JSON.stringify({ periods: [{ id: 'p1', order: 0, title: { en: 'Kingdom' }, cover: asset('p/cover.png') }] });
    files['content/eras/era-a.json'] = JSON.stringify({
      slug: 'era-a', title: { en: 'Era A' }, period: 'p1', order: 0,
      cover: { id: 'c', type: 'image', reduced: 'a/cover.png' },
      scene: { layers: [{ ...asset('a/l1.png'), video: 'a/l1.mp4' }, { type: 'particles' }] },
      events: [{ ref: 'e1' }, { id: 'inline', title: { vi: 'Nội tuyến' }, hero: asset('a/inline.png') }],
      characters: [{ ref: 'person-1' }],
    });
    files['content/events.json'] = JSON.stringify({
      events: [
        { id: 'e1', title: { en: 'Battle' }, hero: asset('a/e1.png') },
        { id: 'alone', title: { vi: 'Riêng' }, hero: asset('events/alone/hero.png') },
      ],
    });
    files['content/people.json'] = JSON.stringify({
      people: [{ id: 'person-1', name: { vi: 'Một' }, portrait: asset('shared.png'), avatar: asset('shared.png'), fullBody: asset('p1-full.png') }],
    });
    return D.draftFromLoad('s', files);
  }

  it('indexes every usage, grouped', () => {
    const refs = collectMediaRefs(draft());
    expect(refs.get('p/cover.png')).toEqual([{ group: 'Period', label: 'Kingdom' }]);
    expect(refs.get('a/cover.png')).toEqual([{ group: 'Era: Era A', label: 'Cover' }]);
    expect(refs.get('a/l1.png')).toEqual([{ group: 'Era: Era A', label: 'Scene layer 1' }]);
    expect(refs.get('a/l1.mp4')).toEqual([{ group: 'Era: Era A', label: 'Scene layer 1 — video' }]);
    expect(refs.get('a/e1.png')).toEqual([{ group: 'Era: Era A', label: 'Event hero: Battle' }]);
    expect(refs.get('a/inline.png')).toEqual([{ group: 'Era: Era A', label: 'Event hero: Nội tuyến' }]);
    expect(refs.get('events/alone/hero.png')).toEqual([{ group: 'Standalone events', label: 'Event hero: Riêng' }]);
    expect(refs.get('shared.png')!.map(usageLabel)).toEqual(['Person: Một · Portrait', 'Person: Một · Avatar']);
    expect(refs.get('p1-full.png')).toHaveLength(1);
    expect(refs.size).toBe(9);
  });

  it('personAssetPath / defaultHeroPath / heroRef', () => {
    expect(personAssetPath('x', ['era-a', 'era-b'], 'avatar')).toBe('eras/era-a/characters/x-avatar.png');
    expect(personAssetPath('x', [], 'full')).toBe('people/x-full.png');
    expect(defaultHeroPath('ev', 'era-a')).toBe('eras/era-a/events/ev.png');
    expect(defaultHeroPath(' ', null)).toBe('events/su-kien-moi/hero.png');
    expect(heroRef('ev', 'p.png')).toMatchObject({ id: 'ev-hero', role: 'hero', flagship: 'p.png', reduced: 'p.png' });
  });
});

describe('image helpers', () => {
  const png = (colorType: number) => {
    const b = new Uint8Array(26);
    b.set([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
    b[25] = colorType;
    return b;
  };
  it.each([[0, false], [2, false], [3, false], [4, true], [6, true]])('PNG colour type %i → alpha %s', (t, alpha) => {
    expect(pngHasAlphaChannel(png(t))).toBe(alpha);
  });
  it('rejects truncated and non-PNG bytes', () => {
    expect(pngHasAlphaChannel(new Uint8Array(10))).toBe(false);
    const jpg = png(6);
    jpg[0] = 0xff;
    expect(pngHasAlphaChannel(jpg)).toBe(false);
  });
  it('warns on aspect, size and lost transparency', () => {
    const w = replacementWarnings({
      current: { width: 100, height: 100, bytes: 1 },
      picked: { width: 50, height: 80, bytes: 1 },
      currentBytes: png(6),
      pickedBytes: png(2),
      pickedName: 'x.PNG',
    });
    expect(w).toEqual([
      'Aspect ratio differs: 100×100 → 50×80',
      'New image is smaller than the current one.',
      'Current image has transparency; the new one does not — this will flatten it opaque.',
    ]);
    expect(replacementWarnings({ current: null, picked: null, currentBytes: null, pickedBytes: null, pickedName: null })).toEqual([]);
    expect(replacementWarnings({ current: { width: 10, height: 10, bytes: 1 }, picked: { width: 20, height: 20, bytes: 1 }, currentBytes: null, pickedBytes: png(2), pickedName: 'a.png' })).toEqual([]);
  });
  it('aspectOf / mimeFor / formatting', () => {
    expect(aspectOf({ width: 4, height: 0, bytes: 0 })).toBe(0);
    expect(mimeFor('a.JPG')).toBe('image/jpeg');
    expect(mimeFor('a.mp4')).toBe('video/mp4');
    expect(mimeFor('a.xyz')).toBe('application/octet-stream');
    expect(formatKB(2048)).toBe('2 KB');
    expect(formatMB(3 * 1024 * 1024)).toBe('3.0 MB');
  });
});

describe('NarrationIndex (ported + malformed)', () => {
  const json = JSON.stringify({
    jobs: [
      { id: 'events/tran-bach-dang', text: 'Năm 938…', chars: 120.0, hash: 'abc', status: 'done', durationSecs: 61.5 },
      { id: 'people/ngo-quyen', status: 'pending' },
    ],
  });
  it('looks clips up by kind + slug, ready only when done', () => {
    const idx = NarrationIndex.fromJson(json);
    expect(idx.size).toBe(2);
    const c = idx.clipFor('events', 'tran-bach-dang')!;
    expect(c).toMatchObject({ kind: 'events', slug: 'tran-bach-dang', chars: 120, durationSecs: 61.5 });
    expect(isReady(c)).toBe(true);
    expect(clipUrl(c)).toBe('https://media.binh-nt.dev/audio/vi/events/tran-bach-dang.mp3?v=abc');
    expect(idx.readyClipFor('people', 'ngo-quyen')).toBeNull();
    expect(idx.clipFor('people', 'ngo-quyen')).toMatchObject({ text: '', chars: 0, hash: '', durationSecs: null });
    expect(idx.clipFor('eras', 'x')).toBeNull();
    expect(idx.readyClipFor('events', 'tran-bach-dang')).toBe(c);
  });
  it('a missing or malformed file never breaks the editors', () => {
    expect(NarrationIndex.fromJson(null).size).toBe(0);
    expect(NarrationIndex.fromJson('  ').size).toBe(0);
    expect(NarrationIndex.fromJson('{').size).toBe(0);
    expect(NarrationIndex.fromJson('{"jobs":[{"nope":1}]}').size).toBe(0);
  });
  it('formatClock', () => {
    expect(formatClock(0)).toBe('0:00');
    expect(formatClock(61.9)).toBe('1:01');
    expect(formatClock(-3)).toBe('0:00');
  });
});

describe('readFileBytes', () => {
  it('reads via arrayBuffer or FileReader', async () => {
    const { readFileBytes } = await import('./image');
    const blob = new Blob([new Uint8Array([1, 2, 3])]);
    expect(await readFileBytes(blob)).toEqual(new Uint8Array([1, 2, 3]));
    const noAB = Object.assign(new Blob([new Uint8Array([4])]), { arrayBuffer: undefined }) as unknown as Blob;
    expect(await readFileBytes(noAB)).toEqual(new Uint8Array([4]));
  });
});
