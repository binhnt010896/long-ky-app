// Writes public/demo-content.json — every content/**/*.json, keyed like the
// Worker's GET /content — for `npm run demo`. Gitignored.
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join, relative } from 'node:path';

const root = new URL('../../../content/', import.meta.url).pathname;
const out = {};
const walk = (dir) => {
  for (const e of readdirSync(dir, { withFileTypes: true })) {
    const p = join(dir, e.name);
    if (e.isDirectory()) walk(p);
    else if (e.isFile() && e.name.endsWith('.json')) out[`content/${relative(root, p)}`] = readFileSync(p, 'utf8');
  }
};
walk(root);
writeFileSync(new URL('../public/demo-content.json', import.meta.url), JSON.stringify(out));
console.log(`demo-content.json: ${Object.keys(out).length} files`);
