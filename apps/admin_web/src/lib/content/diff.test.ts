import { describe, expect, it } from 'vitest';

import { diffStats, unifiedDiff } from './diff';

const lines = (n: number, change?: [number, string]) =>
  Array.from({ length: n }, (_, i) => (change && change[0] === i ? change[1] : `line ${i}`)).join('\n') + '\n';

describe('unifiedDiff', () => {
  it('shows a change with 3 lines of context and collapses the rest', () => {
    const d = unifiedDiff(lines(20), lines(20, [10, 'CHANGED']));
    expect(d[0]).toEqual({ op: 'skip', text: '… 7 unchanged lines' });
    expect(d.filter((l) => l.op === 'ctx')).toHaveLength(6);
    expect(d.find((l) => l.op === 'del')).toEqual({ op: 'del', text: 'line 10' });
    expect(d.find((l) => l.op === 'add')).toEqual({ op: 'add', text: 'CHANGED' });
    expect(d.at(-1)).toEqual({ op: 'skip', text: '… 6 unchanged lines' });
    expect(diffStats(d)).toEqual({ added: 1, removed: 1 });
  });

  it('a new file is all additions; a deleted one all removals', () => {
    expect(unifiedDiff('', 'a\nb\n').map((l) => l.op)).toEqual(['add', 'add']);
    expect(unifiedDiff('a\n', '').map((l) => l.op)).toEqual(['del']);
  });

  it('identical text yields nothing', () => {
    expect(unifiedDiff('a\nb\n', 'a\nb\n')).toEqual([]);
  });

  it('singular skip wording', () => {
    const d = unifiedDiff(lines(9), lines(9, [4, 'X']), 3);
    expect(d[0]).toEqual({ op: 'skip', text: '… 1 unchanged line' });
  });
});
