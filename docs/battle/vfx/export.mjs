// usage: node export.mjs <repoDir> <outDir> <spec.json>
// Spec entries: { name, id, from, to, hue?, noSolids?, w?, h? } (from/to in display seconds).
// Writes <name>.rgba (frames at 12 fps, 2D camera, transparent, no props, no shake) and <name>.json.
import fs from 'node:fs'; import path from 'node:path'; import vm from 'node:vm';
const [repo, out, specPath] = process.argv.slice(2);
for (const f of ['engine/pxfx.js', 'engine/kit.js']) vm.runInThisContext(fs.readFileSync(path.join(repo, f), 'utf8'), { filename: f });
const PXFX = globalThis.PXFX, FPS = 12;
for (const s of JSON.parse(fs.readFileSync(specPath, 'utf8'))) {
  if (!PXFX.get(s.id)) vm.runInThisContext(fs.readFileSync(path.join(repo, 'fx', s.id + '.js'), 'utf8'), { filename: s.id });
  const def = PXFX.get(s.id), timing = PXFX.timing(def, {});
  const w = s.w || 240, h = s.h || 150;
  const draw = def.draw;
  const d2 = s.noSolids ? Object.assign(Object.create(Object.getPrototypeOf(def)), def, {
    draw(p, t) { p.capsule = () => {}; p.figure = () => ({}); p.ball = () => {}; p.box = () => {}; return draw.call(this, p, t); } }) : def;
  const view = new PXFX.View(null, w, h); view.mode = '2d'; view.transparent = true; view.noProps = true; view.params = {}; view.tune = {}; view.hue = s.hue || 0;
  const n = Math.max(1, Math.round((s.to - s.from) * FPS)), buf = Buffer.alloc(w * h * 4 * n);
  for (let k = 0; k < n; k++) {
    view.renderAt(d2, s.from + k / FPS, timing, { noShake: true });
    for (let i = 0; i < w * h; i++) { const c = view.pix[i], o = (k * w * h + i) * 4; buf[o] = c & 255; buf[o+1] = c >> 8 & 255; buf[o+2] = c >> 16 & 255; buf[o+3] = c >>> 24; }
  }
  fs.writeFileSync(path.join(out, s.name + '.rgba'), buf);
  fs.writeFileSync(path.join(out, s.name + '.json'), (view.P(0, 0, 0), JSON.stringify({ w, h, n, ox: view.px, oy: view.py, ps: view.ps, fps: FPS })));
  console.log(s.name, n, view.px.toFixed(1), view.py.toFixed(1), "px/unit", view.ps.toFixed(1));
}
