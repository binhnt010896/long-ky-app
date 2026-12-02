import { describe, expect, it } from 'vitest';

import { draftFromLoad } from '../content/draft';
import { screenFiles } from '../../../test/fixtures';
import { buildJumpIndex, matchJump } from './jump-index';

describe('jump index (⌘K)', () => {
  const index = buildJumpIndex(draftFromLoad('s', screenFiles()), { isSuperadmin: true });

  it('empty query → screens and actions only; Admins only for the superadmin', () => {
    expect(matchJump(index, '').map((e) => e.label)).toEqual(['Overview', 'Content (periods & eras)', 'Events', 'People', 'Media', 'Publish', 'Admins', 'Review & publish', 'Reload draft from main']);
    expect(buildJumpIndex(null, { isSuperadmin: false }).some((e) => e.label === 'Admins')).toBe(false);
  });

  it('matches ignoring diacritics and case, every word', () => {
    expect(matchJump(index, 'BACH dang').map((e) => e.key)).toEqual(['event:bach-dang', 'media:eras/era-a/events/bach-dang.png']);
    expect(matchJump(index, 'đinh bộ').map((e) => e.key)).toEqual(['person:person-3']);
    expect(matchJump(index, 'nope xyz')).toEqual([]);
  });

  it('routes every kind to its editor', () => {
    const href = (key: string) => index.find((e) => e.key === key)!.href;
    expect(href('era:era-a')).toBe('/era/?slug=era-a');
    expect(href('period:period-2')).toBe('/eras/?period=period-2');
    expect(href('person:person-1')).toBe('/people/?id=person-1');
    expect(href('event:hoa-lu')).toBe('/events/?id=hoa-lu');
    expect(href('media:eras/era-a/cover.png')).toBe('/media/?focus=eras%2Fera-a%2Fcover.png');
    expect(index.find((e) => e.key === 'action:reload')!.action).toBe('reload');
  });

  it('respects the limit and ranks screens first', () => {
    expect(matchJump(index, 'e', 3)).toHaveLength(3);
    expect(matchJump(index, 'events')[0]!.group).toBe('Screens');
  });
});
