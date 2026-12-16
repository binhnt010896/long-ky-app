// Trims event narration clips from title + year + body + details down to
// title + year + details, without regenerating them: the details paragraph
// retells the body, so reading both repeats the story.
//
// For each event job that is `done` and whose text still holds the body
// paragraph, it decodes the clip (macOS `afconvert`), finds the pauses, and
// aligns every punctuation break in the script to a pause. The two paragraph
// breaks around the body give the cut points. It then copies whole MP3 frames
// (no re-encode): the head up to the middle of the year→body pause, then the
// tail from the middle of the body→details pause. Before writing, it re-aligns
// the trimmed clip to the new script and refuses the clip if any sentence
// break no longer lines up with a pause.
//
// Afterwards it re-runs tool/narration_jobs.mjs (which now leaves the body out
// of events with details) and marks the trimmed jobs `done` under their new
// hash, with the new duration.
//
// Usage: node tool/trim_event_narration.mjs [--dry-run] [--only <slug>]
import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { speakable } from './narration_jobs.mjs';

const JOBS = 'content/audio/narration-jobs.json';
const DIR = 'content/audio/vi/events';
const args = process.argv.slice(2);
const dryRun = args.includes('--dry-run');
const only = args.includes('--only') ? args[args.indexOf('--only') + 1] : null;

// ---------------------------------------------------------------- pauses

/// Decodes [mp3] to 16-bit PCM and returns the runs quieter than [thr] that
/// last at least [minLen] seconds, as [start, end] in seconds.
function decode(mp3, tmp) {
  const wav = join(tmp, 'clip.wav');
  const r = spawnSync('afconvert', ['-f', 'WAVE', '-d', 'LEI16', mp3, wav]);
  if (r.status !== 0) throw new Error(`afconvert failed for ${mp3}: ${r.stderr}`);
  const b = readFileSync(wav);
  let p = 12, data, sr;
  while (p < b.length) {
    const id = b.toString('ascii', p, p + 4), n = b.readUInt32LE(p + 4);
    if (id === 'fmt ') sr = b.readUInt32LE(p + 12);
    if (id === 'data') { data = b.subarray(p + 8, p + 8 + n); break; }
    p += 8 + n + (n & 1);
  }
  // RMS every 10 ms (every other sample is plenty).
  const win = Math.round(sr * 0.01), env = [];
  for (let i = 0; i + win <= data.length / 2; i += win) {
    let s = 0, c = 0;
    for (let k = i; k < i + win; k += 2) { const x = data.readInt16LE(k * 2); s += x * x; c++; }
    env.push(Math.sqrt(s / c));
  }
  return { env, dur: data.length / 2 / sr };
}

function silences({ env }, thr = 300, minLen = 0.15) {
  const runs = [];
  let st = -1;
  for (let i = 0; i <= env.length; i++) {
    const v = i < env.length ? env[i] : Infinity;
    if (v < thr && st < 0) st = i;
    else if (v >= thr && st >= 0) { if ((i - st) / 100 >= minLen) runs.push([st / 100, i / 100]); st = -1; }
  }
  return runs;
}

// ---------------------------------------------------------------- alignment

const D = ['không', 'một', 'hai', 'ba', 'bốn', 'năm', 'sáu', 'bảy', 'tám', 'chín'];
const under100 = (n) => (n < 10 ? D[n] : n < 20 ? `mười ${n % 10 ? D[n % 10] : ''}` : `${D[Math.floor(n / 10)]} mươi ${n % 10 ? D[n % 10] : ''}`);
const under1000 = (n, full) => (n >= 100 || full ? `${D[Math.floor(n / 100)]} trăm ${n % 100 ? (n % 100 < 10 ? 'lẻ ' : '') + under100(n % 100) : ''}` : under100(n));
const numWords = (n) =>
  n >= 1e6 ? `${numWords(Math.floor(n / 1e6))} triệu ${n % 1e6 ? numWords(n % 1e6) : ''}`
  : n >= 1000 ? `${under1000(Math.floor(n / 1000))} nghìn ${n % 1000 ? under1000(n % 1000, true) : ''}`
  : under1000(n);
/// How many letters the voice says: numbers count as the words they are read as
/// ("1986" is "một nghìn chín trăm tám mươi sáu"), not as four digits.
const spokenLen = (s) => s.replace(/\d+/g, (d) => (d.length > 9 ? [...d].map((c) => D[+c]).join(' ') : numWords(+d))).replace(/[^\p{L}]/gu, '').length;

/// Places in the script where the voice may pause, with how surely it does.
function breaks(text) {
  const out = [];
  const re = /([.!?…]?\n\n)|([.!?…])\s|([;:])\s|(,)\s/g;
  for (let m; (m = re.exec(text));) out.push({ pos: m.index + m[0].length, kind: m[1] ? 'para' : m[2] ? 'sent' : m[3] ? 'semi' : 'comma' });
  return out;
}

const SKIP_BREAK = { para: 60, sent: 8, semi: 2.5, comma: 0.6 };
const skipPause = (len) => (len >= 0.8 ? 12 : len >= 0.5 ? 4 : len >= 0.3 ? 1.2 : 0.4);
const matchCost = (kind, len) => (kind === 'para' ? (len < 0.45 ? 6 : 0) : kind === 'comma' ? (len >= 0.8 ? 4 : 0) : 0);

/// Dynamic-programming match of script breaks to pauses: each stretch of
/// speech between two matched pauses should last about its letter count over
/// the clip's speaking rate. Returns, per break index, the pause it matched.
function align(text, runs, dur) {
  const lead = runs[0]?.[0] <= 0.02 ? runs[0][1] : 0;
  const tail = runs.at(-1)?.[1] >= dur - 0.05 ? runs.at(-1)[0] : dur;
  const sil = runs.filter((r) => r[0] > lead && r[1] < tail);
  const bs = breaks(text);
  const pos = [0, ...bs.map((b) => b.pos), text.length];
  const chars = pos.map((p) => spokenLen(text.slice(0, p)));
  const P = [{ s: lead, e: lead }, ...sil.map(([s, e]) => ({ s, e })), { s: tail, e: tail }];
  const rate = spokenLen(text) / (tail - lead - sil.reduce((n, r) => n + r[1] - r[0], 0));
  const m = bs.length, n = sil.length;
  const cost = Array.from({ length: m + 2 }, () => new Float64Array(n + 2).fill(Infinity));
  const from = Array.from({ length: m + 2 }, () => new Int32Array((n + 2) * 2));
  cost[0][0] = 0;
  for (let i = 0; i <= m; i++) for (let j = 0; j <= n; j++) {
    if (cost[i][j] === Infinity) continue;
    let skipB = 0;
    for (let i2 = i + 1; i2 <= m + 1 && i2 - i <= 10; i2++) {
      let skipP = 0, gaps = 0;
      for (let j2 = j + 1; j2 <= n + 1 && j2 - j <= 10; j2++) {
        const len = P[j2].e - P[j2].s;
        if ((i2 === m + 1) === (j2 === n + 1)) {
          const actual = P[j2].s - P[j].e - gaps, pred = (chars[i2] - chars[i]) / rate;
          const c = cost[i][j] + ((actual - pred) / (0.15 * pred + 0.35)) ** 2 + skipB + skipP + (i2 <= m ? matchCost(bs[i2 - 1].kind, len) : 0);
          if (c < cost[i2][j2]) { cost[i2][j2] = c; from[i2][j2 * 2] = i; from[i2][j2 * 2 + 1] = j; }
        }
        if (j2 <= n) { skipP += skipPause(len); gaps += len; }
      }
      if (i2 <= m) skipB += SKIP_BREAK[bs[i2 - 1].kind];
    }
  }
  const match = new Map();
  for (let i = m + 1, j = n + 1; i > 0;) {
    const pi = from[i][j * 2], pj = from[i][j * 2 + 1];
    if (i <= m) match.set(i - 1, P[j]);
    i = pi; j = pj;
  }
  return { breaks: bs, match, costPerBreak: cost[m + 1][n + 1] / Math.max(1, m) };
}

// ---------------------------------------------------------------- mp3 frames

const BITRATE = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320];
const RATE = [44100, 48000, 32000];

/// CRC-16/ARC, as the LAME tag uses for its music and tag checksums.
function crc16(buf, crc = 0) {
  for (const x of buf) { crc ^= x; for (let k = 0; k < 8; k++) crc = crc & 1 ? (crc >>> 1) ^ 0xa001 : crc >>> 1; }
  return crc;
}

/// Splits an MPEG-1 Layer III mono CBR file into its ID3 tag, Info frame and audio frames.
function parseMp3(d) {
  let p = d.toString('latin1', 0, 3) === 'ID3' ? 10 + ((d[6] << 21) | (d[7] << 14) | (d[8] << 7) | d[9]) : 0;
  const frames = [];
  while (p + 4 <= d.length) {
    if (d[p] !== 0xff || (d[p + 1] & 0xfe) !== 0xfa) throw new Error(`not an MPEG-1 Layer III frame at byte ${p}`);
    if ((d[p + 3] & 0xc0) !== 0xc0) throw new Error('expected a mono stream');
    const br = BITRATE[d[p + 2] >> 4], sr = RATE[(d[p + 2] >> 2) & 3], pad = (d[p + 2] >> 1) & 1;
    const len = Math.floor((144000 * br) / sr) + pad;
    frames.push(d.subarray(p, p + len));
    p += len;
  }
  const sideInfo = 4 + 17 + ((frames[0][1] & 1) ? 0 : 2); // +2 when the frame carries a CRC
  const info = frames[0].indexOf('Info') === sideInfo || frames[0].indexOf('Xing') === sideInfo ? frames.shift() : null;
  const sr = RATE[(frames[0][2] >> 2) & 3];
  let delay = 0;
  if (info) { const t = sideInfo + 120; delay = info.readUIntBE(t + 21, 3) >> 12; }
  return { info, frames, sr, delay, sideInfo };
}

/// Keeps audio frames [0, headEnd) and [tailStart, end). Frames just after the
/// splice whose bit reservoir reaches back into cut frames get an all-zero
/// side info, which decodes as silence (they sit inside a pause); their bytes
/// stay so later frames can still borrow from them.
function splice({ info, frames, sideInfo }, headEnd, tailStart) {
  const mainBytes = frames.map((f) => f.length - sideInfo);
  const before = [0];
  for (const n of mainBytes) before.push(before.at(-1) + n);
  const tail = [];
  for (let k = tailStart; k < frames.length; k++) {
    const f = Buffer.from(frames[k]);
    const mdb = (f[sideInfo - 17] << 1) | (f[sideInfo - 16] >> 7); // main_data_begin, 9 bits
    if (before[k] - mdb < before[tailStart]) f.fill(0, sideInfo - 17, sideInfo);
    tail.push(f);
  }
  const audio = [...frames.slice(0, headEnd), ...tail];
  if (!info) return Buffer.concat(audio);
  // Rewrite the Info header: frame count, byte count, seek table, music length and CRCs.
  const inf = Buffer.from(info), t = sideInfo, total = info.length + audio.reduce((n, f) => n + f.length, 0);
  inf.writeUInt32BE(audio.length, t + 8);
  inf.writeUInt32BE(total, t + 12);
  const offsets = [0];
  for (const f of audio) offsets.push(offsets.at(-1) + f.length);
  for (let i = 0; i < 100; i++) inf[t + 16 + i] = Math.min(255, Math.floor(((info.length + offsets[Math.floor((i / 100) * audio.length)]) / total) * 256));
  const lame = t + 120;
  inf.writeUInt32BE(total, lame + 28);
  inf.writeUInt16BE(crc16(Buffer.concat(audio)), lame + 32);
  inf.writeUInt16BE(crc16(inf.subarray(0, lame + 34)), lame + 34);
  return Buffer.concat([inf, ...audio]);
}

// ---------------------------------------------------------------- main

const jobs = JSON.parse(readFileSync(JOBS, 'utf8')).jobs;
const events = new Map(JSON.parse(readFileSync('content/events.json', 'utf8')).events.map((e) => [e.id, e]));
const vi = (lt) => (lt && typeof lt === 'object' ? lt.vi ?? '' : '').trim();
const tmp = mkdtempSync(join(tmpdir(), 'trim-narration-'));
const trimmed = new Map(), skipped = [];
let saved = 0;

try {
  for (const j of jobs) {
    if (j.type !== 'events' || j.status !== 'done' || (only && j.slug !== only)) continue;
    const ev = events.get(j.slug);
    const parts = j.text.split('\n\n');
    // Only clips whose script is still head + body + details, with the same body
    // and details the content has now.
    if (!vi(ev?.details) || parts.length < 3 || parts.at(-1) !== speakable(vi(ev.details)) || parts.at(-2) !== speakable(vi(ev.body))) continue;
    const file = `${DIR}/${j.slug}.mp3`;
    const audio = decode(file, tmp);

    // The year→body and body→details pauses, at three loudness thresholds.
    const cuts = [200, 300, 450].map((thr) => {
      const r = align(j.text, silences(audio, thr), audio.dur);
      const paras = r.breaks.map((b, i) => [b, i]).filter(([b]) => b.kind === 'para').slice(-2);
      return paras.length === 2 ? paras.map(([, i]) => r.match.get(i)) : [];
    });
    const [a, b] = cuts[1];
    const mid = (p) => (p ? (p.s + p.e) / 2 : NaN);
    const agreeing = cuts.filter(([x, y]) => Math.abs(mid(x) - mid(a)) < 0.3 && Math.abs(mid(y) - mid(b)) < 0.3).length;
    if (!a || !b || agreeing < 2 || a.e - a.s < 0.3 || b.e - b.s < 0.3) {
      skipped.push(`${j.slug}: unsure where the body starts or ends`);
      continue;
    }

    const mp3 = parseMp3(readFileSync(file));
    const frameAt = (t) => Math.round((t * mp3.sr + mp3.delay) / 1152);
    const out = splice(mp3, frameAt(mid(a)), frameAt(mid(b)));

    // Check: the trimmed clip must line up with the new script, every sentence
    // break on a pause, and run about as long as the head plus the details.
    const newText = [...parts.slice(0, -2), parts.at(-1)].join('\n\n');
    const outFile = join(tmp, 'out.mp3');
    writeFileSync(outFile, out);
    const check = decode(outFile, tmp);
    const r = align(newText, silences(check), check.dur);
    const missed = r.breaks.filter((x, i) => (x.kind === 'para' || x.kind === 'sent') && !r.match.has(i));
    const expected = audio.dur - (mid(b) - mid(a));
    if (missed.length || r.costPerBreak > 2.5 || Math.abs(check.dur - expected) > 0.1) {
      skipped.push(`${j.slug}: trimmed clip failed the check (missed ${missed.length}, cost ${r.costPerBreak.toFixed(2)}, ${check.dur.toFixed(2)}s vs ${expected.toFixed(2)}s)`);
      continue;
    }
    saved += audio.dur - check.dur;
    trimmed.set(j.slug, { text: newText, durationSecs: Math.round(check.dur * 100) / 100 });
    console.log(`${j.slug}: ${audio.dur.toFixed(1)}s → ${check.dur.toFixed(1)}s (cut ${mid(a).toFixed(2)}–${mid(b).toFixed(2)})`);
    if (!dryRun) writeFileSync(file, out);
  }
} finally {
  rmSync(tmp, { recursive: true, force: true });
}

console.log(`\n${trimmed.size} clips trimmed${dryRun ? ' (dry run, nothing written)' : ''}, ${(saved / 60).toFixed(1)} min of audio removed`);
for (const s of skipped) console.log(`skipped ${s}`);
if (dryRun || !trimmed.size) process.exit(0);

// Rebuild the jobs with the new script rule, then mark the trimmed clips done.
const rebuilt = spawnSync('node', ['tool/narration_jobs.mjs'], { stdio: 'inherit' });
if (rebuilt.status !== 0) process.exit(rebuilt.status ?? 1);
const file = JSON.parse(readFileSync(JOBS, 'utf8'));
let marked = 0;
for (const j of file.jobs) {
  const t = j.type === 'events' && trimmed.get(j.slug);
  if (!t) continue;
  if (j.text !== t.text) { console.log(`! ${j.slug}: new script differs from the trimmed clip; left pending`); continue; }
  j.status = 'done';
  j.durationSecs = t.durationSecs;
  marked++;
}
writeFileSync(JOBS, JSON.stringify(file, null, 2) + '\n');
console.log(`${marked} trimmed jobs marked done`);
