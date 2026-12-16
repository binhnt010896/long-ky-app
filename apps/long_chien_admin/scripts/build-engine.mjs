// Compiles the battle_engine content CLI to .bin/content-cli, so each admin
// call runs in milliseconds instead of starting the Dart VM. Skips the build
// when the executable is newer than every engine source file.
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readdirSync, statSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const engine = resolve(here, '../../../packages/battle_engine');
const out = resolve(here, '../.bin/content-cli');

function newest(dir) {
  let t = 0;
  for (const name of readdirSync(dir)) {
    const p = join(dir, name);
    const s = statSync(p);
    t = Math.max(t, s.isDirectory() ? newest(p) : s.mtimeMs);
  }
  return t;
}

const sourceTime = Math.max(newest(join(engine, 'lib')), newest(join(engine, 'bin')));
if (existsSync(out) && statSync(out).mtimeMs > sourceTime) {
  console.log('content-cli is up to date');
} else {
  mkdirSync(dirname(out), { recursive: true });
  console.log('compiling the battle_engine content CLI…');
  execFileSync('dart', ['compile', 'exe', join(engine, 'bin/content_cli.dart'), '-o', out], { stdio: 'inherit' });
}
