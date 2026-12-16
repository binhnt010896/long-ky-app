// Compiles the battle_engine content calls to JavaScript
// (public/engine/long-chien-engine.js), which the admin loads in the browser
// for checks, canonical saves and simulations. Skips the build when the file
// is newer than every engine source file.
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readdirSync, rmSync, statSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const engine = resolve(here, '../../../packages/battle_engine');
const out = resolve(here, '../public/engine/long-chien-engine.js');

function newest(dir) {
  let t = 0;
  for (const name of readdirSync(dir)) {
    const p = join(dir, name);
    const s = statSync(p);
    t = Math.max(t, s.isDirectory() ? newest(p) : s.mtimeMs);
  }
  return t;
}

const sourceTime = Math.max(newest(join(engine, 'lib')), newest(join(engine, 'web')));
if (existsSync(out) && statSync(out).mtimeMs > sourceTime) {
  console.log('long-chien-engine.js is up to date');
} else {
  mkdirSync(dirname(out), { recursive: true });
  console.log('compiling the battle_engine to JavaScript…');
  execFileSync('dart', ['compile', 'js', '-O2', '--no-source-maps', join(engine, 'web/long_chien_engine.dart'), '-o', out], {
    stdio: 'inherit',
    cwd: engine,
  });
  // dart2js also writes a .deps list; nothing needs it.
  rmSync(`${out}.deps`, { force: true });
}
