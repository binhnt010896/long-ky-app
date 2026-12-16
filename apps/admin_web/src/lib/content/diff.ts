import { diffLines } from 'diff';

export interface DiffLine {
  op: 'add' | 'del' | 'ctx' | 'skip';
  text: string;
}

/** A unified line diff of [before] → [after] with [context] unchanged lines
 * around each change; longer unchanged runs collapse into one 'skip' line. */
export function unifiedDiff(before: string, after: string, context = 3): DiffLine[] {
  const raw: DiffLine[] = [];
  for (const part of diffLines(before, after)) {
    const lines = part.value.replace(/\n$/, '').split('\n');
    const op = part.added ? 'add' : part.removed ? 'del' : 'ctx';
    for (const text of lines) raw.push({ op, text });
  }
  const keep = new Array(raw.length).fill(false);
  raw.forEach((l, i) => {
    if (l.op === 'ctx') return;
    for (let k = Math.max(0, i - context); k <= Math.min(raw.length - 1, i + context); k++) keep[k] = true;
  });
  const out: DiffLine[] = [];
  let skipped = 0;
  raw.forEach((l, i) => {
    if (keep[i]) {
      if (skipped) out.push({ op: 'skip', text: `… ${skipped} unchanged line${skipped === 1 ? '' : 's'}` });
      skipped = 0;
      out.push(l);
    } else skipped++;
  });
  if (skipped && out.length) out.push({ op: 'skip', text: `… ${skipped} unchanged line${skipped === 1 ? '' : 's'}` });
  return out;
}

export function diffStats(lines: DiffLine[]): { added: number; removed: number } {
  return { added: lines.filter((l) => l.op === 'add').length, removed: lines.filter((l) => l.op === 'del').length };
}
