// Makes the game's own background music: an oud in the evening, with a soft
// darbuka in the khaleeji 3-3-2, in D Hijaz. Every sound is computed here:
// no samples and nobody else's tune.
//
//   node tool/gen_music.mjs   ->  assets/music/majlis.mp3
//
// Needs ffmpeg on the PATH. The piece ends and breathes before it begins again,
// so a player that takes a moment to go back to the start is not heard.
import fs from 'node:fs';
import { execFileSync } from 'node:child_process';

const SR = 44100, BPM = 88, STEP = 60 / BPM / 4, BARS = 32, TAIL = 2.6;
const N = Math.round((BARS * 16 * STEP + TAIL) * SR), TAU = Math.PI * 2;

// ---------- a tiny kit ----------
let seed = 4021;
const rnd = () => ((seed = (seed * 48271) % 2147483647) / 2147483647) * 2 - 1;
const ex = (t, tau) => Math.exp(-t / tau);
const svf = () => { // a filter that may be swept, m: 0 low, 1 band, 2 high
  let i1 = 0, i2 = 0;
  return (x, fc, q = 0.707, m = 0) => {
    const g = Math.tan((Math.PI * Math.min(fc, 20000)) / SR), k = 1 / q, a1 = 1 / (1 + g * (g + k)), a2 = g * a1, a3 = g * a2, v3 = x - i2, v1 = a1 * i1 + a2 * v3, v2 = i2 + a2 * i1 + a3 * v3;
    i1 = 2 * v1 - i1; i2 = 2 * v2 - i2;
    return m === 0 ? v2 : m === 1 ? v1 * k : x - k * v1 - v2;
  };
};
const nz = (fc, q = 1, m = 1) => { const f = svf(); return () => f(rnd(), fc, q, m); };
const gen = (dur, fn) => { const n = Math.round(dur * SR), a = new Float32Array(n), o = Math.min(n, 300); for (let i = 0; i < n; i++) a[i] = fn(i / SR); for (let i = 0; i < o; i++) a[n - 1 - i] *= i / o; return a; };
const norm = (s) => { let m = 0; for (const v of s) m = Math.max(m, Math.abs(v)); return s.map((v) => v / (m || 1)); };
const few = (n, fn) => { const v = [...Array(n)].map((_, i) => fn(i)); let k = 0; return () => v[k++ % n]; };

const bus = () => ({ L: new Float32Array(N), R: new Float32Array(N) });
const DRY = bus(), ROOM = bus(), HALL = bus();
const put = (at, s, { g = 1, pan = 0, room = 0, hall = 0 } = {}) => {
  const i0 = Math.max(0, Math.round(at * SR)), l = g * Math.cos(((pan + 1) * Math.PI) / 4) * Math.SQRT2, r = g * Math.sin(((pan + 1) * Math.PI) / 4) * Math.SQRT2;
  for (let i = 0; i < s.length && i0 + i < N; i++) {
    const a = s[i] * l, b = s[i] * r;
    DRY.L[i0 + i] += a; DRY.R[i0 + i] += b;
    if (room) { ROOM.L[i0 + i] += a * room; ROOM.R[i0 + i] += b * room; }
    if (hall) { HALL.L[i0 + i] += a * hall; HALL.R[i0 + i] += b * hall; }
  }
};

// ---------- the instruments ----------
const hz = (semi, oct = 4) => 293.6648 * 2 ** (semi / 12 + oct - 4); // above D

// A double course of strings (Karplus-Strong) over a small wooden body.
const strings = {};
// It is bright under the pick and turns warm at once: `dark` and `open` in Hz.
const pluck = (h, { t60 = 1.6, bright = 0.36, pick = 0.17, b = 0.36, body = 1, dark = 1250, open = 2300 } = {}) => {
  const key = [h.toFixed(2), t60, bright, pick, b, body, dark].join();
  if (strings[key]) return strings[key];
  const n = Math.round(Math.min(2.6, t60 * 1.25) * SR), out = new Float32Array(n);
  for (const cents of [-3, 3]) {
    const f = h * 2 ** (cents / 1200), per = SR / f - b, len = Math.floor(per - 0.3), fr = per - len, a = (1 - fr) / (1 + fr), rho = 10 ** (-3 / (f * t60)), d = new Float32Array(len), e = new Float32Array(len);
    let lp = 0, mean = 0;
    for (let i = 0; i < len; i++) { lp += (rnd() - lp) * bright; e[i] = lp; mean += lp / len; }
    const pk = Math.max(1, Math.round(pick * len));
    for (let i = 0; i < len; i++) d[i] = e[i] - mean - 0.9 * (e[(i - pk + len) % len] - mean);
    let p = 0, x1 = 0, ax = 0, ay = 0;
    for (let i = 0; i < n; i++) { const x = d[p], l = (1 - b) * x + b * x1; x1 = x; const y = a * l + ax - a * ay; ax = l; ay = y; d[p] = y * rho; p = (p + 1) % len; out[i] += x; }
  }
  const b1 = svf(), b2 = svf(), b3 = svf(), hp = svf(), tone = svf(), c = nz(2400, 1);
  for (let i = 0; i < n; i++) { const t = i / SR, x = tone(out[i], dark + open * ex(t, 0.07), 0.6); out[i] = hp(0.6 * x + body * (0.7 * b1(x, 215, 1, 1) + 0.8 * b2(x, 500, 0.9, 1)) + 0.3 * b3(x, 1500, 0.7, 1), 90, 0.7, 2) * Math.min(1, t / 0.0025) + 0.02 * c() * ex(t, 0.005); }
  for (let i = 0; i < 2000; i++) out[n - 1 - i] *= i / 2000;
  return (strings[key] = norm(out));
};
const oud = (h) => pluck(h);
const qanun = (h) => pluck(h, { t60: 1.9, bright: 0.55, pick: 0.11, b: 0.24, body: 0.4, dark: 2100, open: 2900 });
const dum = few(4, (v) => { const n = nz(480, 0.9, 0), k = 1 + (v - 1.5) * 0.01; return norm(gen(0.55, (t) => { const b = 1 + 0.2 * ex(t, 0.02); return Math.sin(TAU * 88 * k * b * t) * ex(t, 0.17) + 0.4 * Math.sin(TAU * 146 * k * b * t) * ex(t, 0.08) + 0.2 * Math.sin(TAU * 214 * k * t) * ex(t, 0.05) + 0.6 * n() * ex(t, 0.012); })); });
const tek = few(4, (v) => { const n = nz(3400, 1.1), k = 1 + (v - 1.5) * 0.02; return norm(gen(0.16, (t) => 0.55 * Math.sin(TAU * 720 * k * t) * ex(t, 0.03) + 0.4 * Math.sin(TAU * 1260 * k * t) * ex(t, 0.022) + 0.2 * Math.sin(TAU * 1980 * k * t) * ex(t, 0.014) + 0.9 * n() * ex(t, 0.012))); });
const ka = few(4, (v) => { const n = nz(2500, 1.2), k = 0.92 + v * 0.02; return norm(gen(0.1, (t) => 0.6 * Math.sin(TAU * 640 * k * t) * ex(t, 0.018) + 0.4 * Math.sin(TAU * 1100 * k * t) * ex(t, 0.013) + 0.8 * n() * ex(t, 0.008))); });
const riq = few(5, () => { const n = nz(7600, 0.9, 2), p = [...Array(5)].map(() => [5200 + 4600 * Math.abs(rnd()), rnd() * 3]); return norm(gen(0.12, (t) => 0.7 * n() * Math.min(1, t / 0.003) * ex(t, 0.024) + 0.12 * p.reduce((s, [h, q]) => s + Math.sin(TAU * h * t + q), 0) * ex(t, 0.03))); });
const bass = (h, dur) => { let p = 0; return norm(gen(dur, (t) => { p += (TAU * h) / SR; return (Math.sin(p) + 0.28 * Math.sin(2 * p) * ex(t, 0.3) + 0.1 * Math.sin(3 * p) * ex(t, 0.12)) * Math.min(1, t / 0.012) * Math.min(1, (dur - t) / 0.08) * (0.45 + 0.55 * ex(t, 0.35)); })); };

// ---------- the tune: 'step:note' in every bar, notes in semitones above D ----------
const line = (s) => s.trim().split(/\s+/).map((x) => x.split(':').map(Number));
const A = ['0:0 6:4 8:5 10:7', '0:8 2:7 4:5 6:4 12:5 14:4', '0:1 6:4 8:5 10:4 12:1', '0:0 11:-5 14:-2'];
const A2 = ['0:0 6:4 8:5 10:7', '0:10 2:8 4:7 6:8 8:7 10:5 12:4', '0:5 2:7 4:5 6:4 8:1 11:4 14:1', '0:0'];
const B = ['0:12 6:13 8:12 10:10 12:8 14:10', '0:12 8:7 10:8 12:10 14:8', '0:7 4:5 6:7 8:8 10:7 12:5 14:4', '0:5 8:4 11:5 14:7'];
const LOW = ['0:-5 3:0 6:1 8:4 11:1 14:0', null, '0:-5 3:0 6:1 8:4 11:5 14:7', null, '0:0 3:4 6:5 8:7 11:5 14:4', null, '0:7 3:5 6:4 8:5 11:4 14:1', '0:0'];
const HIGH = [null, '0:12 2:10 4:8 6:7 8:8 10:7 12:5 14:4', null, '0:8 2:7 4:5 6:4 8:5 10:4 12:1 14:0', null, '0:7 2:8 4:10 6:12 8:13 10:12 12:10 14:8', null, '0:0 3:4 6:7 8:12'];
const LAST = ['0:0 6:4 8:5 10:7', '0:8 2:7 4:5 6:4 12:5 14:4', '0:1 3:4 6:5 8:4 11:1 14:-2', '0:0'];

const oudBars = [...A, ...A2, ...B, ...A2, ...LOW, ...B, ...LAST].map((b) => (b ? line(b) : []));
const highBars = [...Array(8).fill(null), ...B, null, null, null, null, ...HIGH, ...B, null, null, null, null].map((b) => (b ? line(b) : []));
const roots = [0, 0, -2, 0, 0, 5, -2, 0, 5, 0, 0, 5, 0, 5, -2, 0, 0, 0, 0, 0, 0, 5, -2, 0, 5, 0, 0, 5, 0, 0, -2, 0];

// Nobody plays like a clock: the short steps come a little late, and nothing
// is exactly on time or equally loud.
const when = (bar, step) => 0.03 + (bar * 16 + step) * STEP + (step % 2 ? 0.014 : 0) + rnd() * 0.005;
const loud = (step) => (step === 0 ? 1 : step === 6 || step === 8 ? 0.9 : 0.78) * (1 + rnd() * 0.07);

oudBars.forEach((bar, b) => bar.forEach(([s, q], i) => {
  const long = (bar[i + 1]?.[0] ?? 16) - s, t = when(b, s), g = 0.36 * loud(s);
  // Into a long note the finger slides from its neighbour above.
  if (long >= 4 && b % 2 === 0 && s > 0) put(t - 0.055, oud(hz(q + (q === 0 || q === 7 ? 1 : 2))), { g: g * 0.35, pan: -0.15, room: 0.2 });
  put(t, oud(hz(q)), { g, pan: -0.16, room: 0.2, hall: 0.26 });
  // At the end of a line the lower string answers.
  if (long >= 8) { put(t + 2 * STEP, oud(hz(0, 3)), { g: g * 0.5, pan: 0.05, hall: 0.2 }); put(t + 5 * STEP, oud(hz(q === 0 ? 7 : 0, 3)), { g: g * 0.36, pan: 0.05, hall: 0.2 }); }
}));
highBars.forEach((bar, b) => bar.forEach(([s, q]) => {
  const alone = !oudBars[b].length, t = when(b, s) + 0.008;
  put(t, qanun(hz(q, 5)), { g: (alone ? 0.21 : 0.1) * loud(s), pan: 0.32, room: 0.2, hall: 0.42 });
  if (alone) put(t, qanun(hz(q, 4)), { g: 0.1 * loud(s), pan: 0.2, hall: 0.3 });
}));

// The drums: none at first, then all of them, and they are quiet where the high strings answer.
const DRUMS = [0, 0, 0.35, 0.5, ...Array(4).fill(0.85), ...Array(7).fill(1), 0.8, ...[0.6, 0.6, 0.6, 0.6, 0.8, 0.8, 0.9, 0.7], ...Array(7).fill(1), 0];
DRUMS.forEach((v, b) => {
  for (let s = 0; s < 16; s++) {
    const h = s % 8, t = when(b, s);
    if (v && (h === 0 || h === 3)) put(t, dum(), { g: (h ? 0.16 : 0.24) * v * (s === 8 ? 0.85 : 1), room: 0.1 });
    if (v && h === 6) put(t, tek(), { g: 0.15 * v, pan: 0.16, room: 0.3 });
    if (v > 0.55 && (h === 2 || h === 5 || (h === 7 && s > 8))) put(t, ka(), { g: 0.05 * v * (1 + rnd() * 0.25), pan: -0.25, room: 0.3 });
    if (b < BARS - 1 && s % 2 === 0) put(t, riq(), { g: (h === 4 ? 0.036 : 0.02) * (0.5 + 0.5 * v) * (1 + rnd() * 0.2), pan: 0.4, room: 0.15 });
  }
});

roots.forEach((q, b) => {
  if (b < 4) return;
  for (const [s, d, g] of b === BARS - 1 ? [[0, 7, 1]] : [[0, 3, 1], [6, 2, 0.6], [8, 3, 0.85], [14, 2, 0.55]]) put(when(b, s), bass(hz(q, 2), d * STEP * 1.5), { g: 0.095 * g });
});

// Far away someone hums on D and A.
{
  const f = svf(), f2 = svf(), end = BARS * 16 * STEP, voices = [[hz(0, 3), 1], [hz(7, 3), 0.7], [hz(0, 4), 0.35], [hz(0, 3) * 1.003, 0.8], [hz(7, 3) * 0.997, 0.6]], ph = voices.map(() => rnd() * 3);
  put(0, gen(end + TAIL - 0.1, (t) => {
    let x = 0;
    voices.forEach(([h, a], i) => { ph[i] += (TAU * h) / SR; x += a * (Math.sin(ph[i]) + 0.4 * Math.sin(2 * ph[i]) + 0.22 * Math.sin(3 * ph[i])); });
    return f2(f(x, 420 + 160 * Math.sin(TAU * t / 11), 0.7), 110, 0.7, 2) * (0.75 + 0.25 * Math.sin(TAU * t / 7.3)) * Math.min(1, t / 3) * Math.min(1, Math.max(0, (end + 1.6 - t) / 3));
  }), { g: 0.017, hall: 0.5 });
}

// ---------- the room, and all of it together ----------
const echo = (b, { t60, size, damp, pre }) => {
  const ms = [29.7, 37.1, 41.1, 43.7, 53.3, 61.7, 71.9, 79.3].map((m) => Math.round((m * size * SR) / 1000)), d = ms.map((m) => new Float32Array(m)), p = ms.map(() => 0), z = ms.map(() => 0), g = ms.map((m) => 10 ** ((-3 * m) / SR / t60)), o = bus(), pr = Math.round(pre * SR), x = new Float32Array(8), hl = svf(), hr = svf();
  for (let i = 0; i < N; i++) {
    const il = hl(i >= pr ? b.L[i - pr] : 0, 180, 0.7, 2), ir = hr(i >= pr ? b.R[i - pr] : 0, 180, 0.7, 2);
    let sum = 0;
    for (let q = 0; q < 8; q++) { z[q] += (d[q][p[q]] - z[q]) * (1 - damp); x[q] = z[q]; sum += x[q]; }
    for (let q = 0; q < 8; q++) { d[q][p[q]] = (x[q] - sum / 4) * g[q] + (q % 2 ? ir : il) * 0.5; if (++p[q] >= ms[q]) p[q] = 0; }
    o.L[i] = x[0] - x[2] + x[4] - x[6]; o.R[i] = x[1] - x[3] + x[5] - x[7];
  }
  return o;
};
const room = echo(ROOM, { t60: 0.6, size: 0.6, damp: 0.35, pre: 0.006 }), hall = echo(HALL, { t60: 2.3, size: 1.3, damp: 0.5, pre: 0.024 });
const mixed = ['L', 'R'].map((c) => { const hp = svf(), top = svf(); return DRY[c].map((v, i) => { const x = hp(v + 1.2 * room[c][i] + 1.3 * hall[c][i], 45, 0.7, 2); return Math.tanh(1.1 * (x - 0.25 * top(x, 7000, 0.7, 2))) / 1.1; }); });
let peak = 0;
for (const c of mixed) for (const v of c) peak = Math.max(peak, Math.abs(v));
const k = 0.7 / peak, fade = Math.round(0.5 * SR);

const wav = Buffer.alloc(44 + N * 4), out = process.env.WAV ?? 'majlis.tmp.wav';
wav.write('RIFF', 0); wav.writeUInt32LE(36 + N * 4, 4); wav.write('WAVEfmt ', 8); wav.writeUInt32LE(16, 16); wav.writeUInt16LE(1, 20); wav.writeUInt16LE(2, 22); wav.writeUInt32LE(SR, 24); wav.writeUInt32LE(SR * 4, 28); wav.writeUInt16LE(4, 32); wav.writeUInt16LE(16, 34); wav.write('data', 36); wav.writeUInt32LE(N * 4, 40);
for (let i = 0; i < N; i++) { const f = Math.min(1, (N - 1 - i) / fade); mixed.forEach((c, j) => wav.writeInt16LE(Math.round(c[i] * k * f * 32767), 44 + i * 4 + j * 2)); }
fs.writeFileSync(out, wav);
fs.mkdirSync('assets/music', { recursive: true });
execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', out, '-af', 'loudnorm=I=-24:TP=-3:LRA=11', '-ar', '44100', '-c:a', 'libmp3lame', '-b:a', '80k', '-map_metadata', '-1', 'assets/music/majlis.mp3']);
if (!process.env.WAV) fs.unlinkSync(out);
console.log('assets/music/majlis.mp3', (N / SR).toFixed(1) + ' s');
