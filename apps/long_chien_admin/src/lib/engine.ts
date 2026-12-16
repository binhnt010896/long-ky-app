import 'server-only';

import { spawn } from 'node:child_process';
import { existsSync } from 'node:fs';
import { join, resolve } from 'node:path';

/**
 * Runs one call of the battle_engine content CLI (packages/battle_engine/
 * bin/content_cli.dart). Every content rule and the battle simulator live in
 * Dart; this admin never re-implements them.
 *
 * Uses the compiled .bin/content-cli (built by `npm run engine`), or falls
 * back to `dart run`, which is much slower.
 */
export type Command = 'load' | 'check' | 'save' | 'simulate';

const appDir = process.cwd();
const exe = join(appDir, '.bin/content-cli');
const engineDir = resolve(appDir, '../../packages/battle_engine');

export async function runEngine(command: Command, body?: unknown): Promise<Response> {
  const [cmd, args] = existsSync(exe)
    ? [exe, [command]]
    : ['dart', ['run', 'battle_engine:content_cli', command]];
  const child = spawn(cmd, args, { cwd: existsSync(exe) ? appDir : engineDir });
  let out = '';
  let err = '';
  child.stdout.setEncoding('utf8').on('data', (d: string) => (out += d));
  child.stderr.setEncoding('utf8').on('data', (d: string) => (err += d));
  child.stdin.end(body === undefined ? '' : JSON.stringify(body));
  const code = await new Promise<number | null>((done, fail) => {
    child.on('error', fail);
    child.on('close', done);
  });
  const line = out.trim().split('\n').pop() ?? '';
  try {
    const r = JSON.parse(line) as { status: number; body: unknown };
    return Response.json(r.body, { status: r.status });
  } catch {
    return Response.json({ error: `content CLI failed (exit ${code}): ${err || out}`.trim() }, { status: 500 });
  }
}
