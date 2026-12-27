import { describe, expect, it } from 'vitest';

import { stages, summary, heroes, type Ctx, type Obj } from './schema';

const meta = {
  tiers: ['D', 'C', 'B', 'A', 'S', 'SS'],
  classes: [],
  binhChung: [],
  gearSlots: [],
  damageTypes: [],
  fields: [],
  statuses: [],
  stagesPerChapter: 20,
};

describe('stage template', () => {
  it('takes the next free number in the last chapter', () => {
    const ctx: Ctx = {
      meta,
      files: {
        stages: [
          { id: 'a', chapter: 7, number: 1 },
          { id: 'b', chapter: 7, number: 2 },
          { id: 'c', chapter: 3, number: 9 },
        ],
        enemies: [{ id: 'bo-binh' }],
      },
    };
    const t = stages.template(ctx);
    expect(t).toMatchObject({ id: 'chuong-7-man-3', chapter: 7, number: 3, enemies: [{ unit: 'bo-binh', slot: 'front0' }] });
  });
});

describe('hero summary and sort', () => {
  const items: Obj[] = [
    { id: 'a', name: 'An', tier: 'C', starter: true },
    { id: 's', name: 'Sơn Tinh', tier: 'SS' },
    { id: 'b', name: 'Bình', tier: 'C' },
  ];
  const ctx: Ctx = { meta, files: { heroes: items } };

  it('counts starters and tiers', () => {
    expect(summary(heroes, items, ctx)).toBe('3 tướng · 1 khởi đầu · SS 1 · S 0 · A 0 · B 0 · C 2 · D 0');
  });

  it('sorts by tier, rarest first, then name', () => {
    expect([...items].sort((a, b) => heroes.sort!(a, b, ctx)).map((h) => h.id)).toEqual(['s', 'a', 'b']);
  });
});
