// Cuts the game's own emoji font out of Google's Noto Color Emoji: only the
// signs the game writes. In a browser Flutter has no emoji of its own. It used
// to fetch them from the net in the middle of the evening, a few hundred to a
// file, and every time a file came all the texts on the screen were set anew.
//
//   node tool/emoji_font.mjs <Noto-COLRv1.ttf>
//     ->  assets/fonts/Emoji.ttf      the signs; comes after the first picture
//     ->  assets/fonts/EmojiGaps.ttf  an empty place for each, to wait in
//
// Run it again when test/emoji_font_test.dart says that a sign is missing.
// The font it needs (OFL, see assets/fonts/OFL-Emoji.txt), about 5 MB:
// github.com/googlefonts/noto-emoji, tag v2.047, fonts/Noto-COLRv1.ttf
//
// Signs made by joining others (flags, families, skin tones) come out as their
// parts: the game has pictures for those.
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';

const source = process.argv[2];
if (!source) {
  console.error('node tool/emoji_font.mjs <Noto-COLRv1.ttf>');
  process.exit(1);
}

// ---------- a font, read ----------
const tablesOf = (font) => {
  const tables = {};
  for (let i = 0; i < font.readUInt16BE(4); i++) {
    const at = 12 + i * 16, from = font.readUInt32BE(at + 8);
    tables[font.toString('latin1', at, at + 4)] = font.subarray(from, from + font.readUInt32BE(at + 12));
  }
  return tables;
};

/** Which glyph stands for which sign. */
const glyphsOf = (cmap) => {
  const glyphs = new Map();
  for (let i = 0; i < cmap.readUInt16BE(2); i++) {
    const t = cmap.subarray(cmap.readUInt32BE(8 + i * 8));
    if (t.readUInt16BE(0) === 12) {
      for (let k = 0; k < t.readUInt32BE(12); k++) {
        const at = 16 + k * 12, first = t.readUInt32BE(at), last = t.readUInt32BE(at + 4), glyph = t.readUInt32BE(at + 8);
        for (let c = first; c <= last; c++) glyphs.set(c, glyph + c - first);
      }
    } else if (t.readUInt16BE(0) === 4) {
      const n = t.readUInt16BE(6) / 2;
      for (let k = 0; k < n; k++) {
        const last = t.readUInt16BE(14 + k * 2), first = t.readUInt16BE(16 + (n + k) * 2), delta = t.readUInt16BE(16 + (2 * n + k) * 2);
        const at = 16 + (3 * n + k) * 2, range = t.readUInt16BE(at);
        for (let c = first; c <= last && c < 0xffff; c++) {
          const g = range ? t.readUInt16BE(at + range + (c - first) * 2) : c;
          if (g) glyphs.set(c, (g + delta) & 0xffff);
        }
      }
    }
  }
  return glyphs;
};

const font = tablesOf(fs.readFileSync(source));
const inFont = glyphsOf(font.cmap);
const inOurs = glyphsOf(tablesOf(fs.readFileSync('assets/fonts/Lalezar-Regular.ttf')).cmap); // it is asked last, see AppFonts.rest

// ---------- the signs ----------
const isTone = (c) => c >= 0x1f3fb && c <= 0x1f3ff, isFlag = (c) => c >= 0x1f1e6 && c <= 0x1f1ff;
const unseen = (c) => c === 0xfe0f || /\p{Cf}|\p{Zl}|\p{Zp}/u.test(String.fromCodePoint(c)); // steers the text around it
const written = new Set([0xfe0f, 0x200d]);
const read = (dir, kind) => {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const at = path.posix.join(dir, e.name);
    if (at === 'lib/admin') continue;
    if (e.isDirectory()) read(at, kind);
    else if (at.endsWith(kind)) {
      const text = fs.readFileSync(at, 'utf8').replace(/^\s*\/\/.*$/gm, '').replace(/\\u([0-9a-fA-F]{4})/g, (_, hex) => String.fromCharCode(parseInt(hex, 16)));
      for (const sign of text) written.add(sign.codePointAt(0));
    }
  }
};
read('lib', '.dart');
read('assets/content', '.json');
const lacking = [...written].filter((c) => c >= 0xa0 && !inOurs.has(c) && !isTone(c) && !isFlag(c)).sort((a, b) => a - b);
const hidden = lacking.filter(unseen), wanted = lacking.filter((c) => !unseen(c));
const signs = wanted.filter((c) => inFont.has(c)), nowhere = wanted.filter((c) => !inFont.has(c));

// ---------- what they are drawn with ----------
// Glyph 0 is the one for "missing", glyph 1 the empty one, then the signs, then
// the shapes they are made of.
const NOTHING = 1, kept = [0, null], numberOf = new Map([[0, 0]]);
const keep = (glyph) => {
  if (!numberOf.has(glyph)) numberOf.set(glyph, kept.push(glyph) - 1);
  return numberOf.get(glyph);
};
for (const c of signs) keep(inFont.get(c));

const colr = font.COLR;
if (colr.readUInt16BE(0) !== 1 || colr.readUInt16BE(2)) throw new Error('Not a COLR v1 font');
const baseList = colr.readUInt32BE(14), layerList = colr.readUInt32BE(18), clipList = colr.readUInt32BE(22);
const paintOf = new Map(), clipOf = new Map();
for (let i = 0; i < colr.readUInt32BE(baseList); i++) {
  const at = baseList + 4 + i * 6;
  paintOf.set(colr.readUInt16BE(at), baseList + colr.readUInt32BE(at + 2));
}
for (let i = 0; i < colr.readUInt32BE(clipList + 1); i++) {
  const at = clipList + 5 + i * 7, box = clipList + colr.readUIntBE(at + 4, 3);
  if (colr[box] !== 1) throw new Error(`Clip box of format ${colr[box]}`);
  for (let g = colr.readUInt16BE(at); g <= colr.readUInt16BE(at + 2); g++) clipOf.set(g, colr.subarray(box, box + 9));
}

const colours = [], colourAt = new Map();
const colour = (i) => {
  if (i === 0xffff) return i; // the colour of the text
  if (!colourAt.has(i)) colourAt.set(i, colours.push(i) - 1);
  return colourAt.get(i);
};

/** Everything a sign is painted with, each piece once: [refs] are the places in its [bytes] where the way to another piece stands. */
const pieces = new Map();
const piece = (bytes, refs = []) => {
  const key = bytes.toString('latin1') + refs.map((r) => `|${r.at}>${r.to.id}`).join('');
  if (!pieces.has(key)) pieces.set(key, { id: pieces.size, bytes, refs });
  return pieces.get(key);
};
const line = (at) => {
  const stops = colr.readUInt16BE(at + 1), bytes = Buffer.from(colr.subarray(at, at + 3 + stops * 6));
  for (let i = 0; i < stops; i++) bytes.writeUInt16BE(colour(bytes.readUInt16BE(5 + i * 6)), 5 + i * 6);
  return piece(bytes);
};
// By format: how long it is, and where in it other paints stand.
const SIZE = { 2: 5, 4: 16, 6: 16, 8: 12, 10: 6, 11: 3, 12: 7, 14: 8, 16: 8, 18: 12, 20: 6, 22: 10, 24: 6, 26: 10, 28: 8, 30: 12, 32: 8 };
const layers = [], layersAt = new Map(), paints = new Map();
const paint = (at) => {
  if (!paints.has(at)) paints.set(at, readPaint(at));
  return paints.get(at);
};
const readPaint = (at) => {
  const format = colr[at];
  if (format === 1) {
    const n = colr[at + 1], first = colr.readUInt32BE(at + 2);
    const of = Array.from({ length: n }, (_, i) => paint(layerList + colr.readUInt32BE(layerList + 4 + (first + i) * 4)));
    const key = of.map((p) => p.id).join();
    if (!layersAt.has(key)) layersAt.set(key, layers.push(...of) - n);
    const bytes = Buffer.from([1, n, 0, 0, 0, 0]);
    bytes.writeUInt32BE(layersAt.get(key), 2);
    return piece(bytes);
  }
  if (!SIZE[format]) throw new Error(`Paint of format ${format}`);
  const bytes = Buffer.from(colr.subarray(at, at + SIZE[format])), refs = [];
  const ref = (where, to) => {
    refs.push({ at: where, to: to(at + bytes.readUIntBE(where, 3)) });
    bytes.writeUIntBE(0, where, 3);
  };
  if (format === 2) bytes.writeUInt16BE(colour(bytes.readUInt16BE(1)), 1);
  else if (format === 11) bytes.writeUInt16BE(keep(bytes.readUInt16BE(1)), 1);
  else ref(1, format < 10 ? line : paint);
  if (format === 10) bytes.writeUInt16BE(keep(bytes.readUInt16BE(4)), 4);
  if (format === 12) ref(4, (t) => piece(Buffer.from(colr.subarray(t, t + 24))));
  if (format === 32) ref(5, paint);
  return piece(bytes, refs);
};

// The shapes themselves. What is found on the way is kept as well.
const longLoca = font.head.readInt16BE(50) === 1, metrics = font.hhea.readUInt16BE(34);
const loca = (g) => (longLoca ? font.loca.readUInt32BE(g * 4) : font.loca.readUInt16BE(g * 2) * 2);
const bases = [], shapes = [];
for (let i = 0; i < kept.length; i++) {
  const g = kept[i];
  if (g === null) {
    shapes.push(Buffer.alloc(0));
    continue;
  }
  if (paintOf.has(g)) bases.push({ number: i, paint: paint(paintOf.get(g)), clip: clipOf.get(g) });
  const shape = Buffer.from(font.glyf.subarray(loca(g), loca(g + 1)));
  if (shape.length && shape.readInt16BE(0) < 0) {
    for (let at = 10, more = true; more; ) {
      const flags = shape.readUInt16BE(at);
      shape.writeUInt16BE(keep(shape.readUInt16BE(at + 2)), at + 2);
      at += 4 + (flags & 1 ? 4 : 2) + (flags & 8 ? 2 : flags & 0x40 ? 4 : flags & 0x80 ? 8 : 0);
      more = (flags & 0x20) !== 0;
    }
  }
  shapes.push(shape);
}

// ---------- the fonts, written ----------
const u16 = (...v) => Buffer.concat(v.map((x) => { const b = Buffer.alloc(2); b.writeUInt16BE(x & 0xffff); return b; }));
const u24 = (x) => { const b = Buffer.alloc(3); b.writeUIntBE(x, 0, 3); return b; };
const u32 = (...v) => Buffer.concat(v.map((x) => { const b = Buffer.alloc(4); b.writeUInt32BE(x >>> 0); return b; }));
const changed = (table, edits) => { const b = Buffer.from(table); for (const [at, v] of edits) b.writeUInt16BE(v, at); return b; };

const writeColr = () => {
  // A way leads only forward, so nothing may stand before what it is part of.
  const order = [], seen = new Set();
  const visit = (p) => {
    if (seen.has(p)) return;
    seen.add(p);
    [...p.refs].reverse().forEach((r) => visit(r.to));
    order.push(p);
  };
  [...bases.map((b) => b.paint), ...layers].reverse().forEach(visit);
  order.reverse();
  let at = 0;
  for (const p of order) at = (p.at = at) + p.bytes.length;
  for (const p of order) for (const r of p.refs) p.bytes.writeUIntBE(r.to.at - p.at, r.at, 3);

  const clips = bases.filter((b) => b.clip), boxes = [...new Set(clips.map((b) => b.clip.toString('hex')))];
  const clipPart = Buffer.concat([
    Buffer.from([1]), u32(clips.length),
    ...clips.flatMap((b) => [u16(b.number, b.number), u24(5 + clips.length * 7 + boxes.indexOf(b.clip.toString('hex')) * 9)]),
    ...boxes.map((b) => Buffer.from(b, 'hex')),
  ]);
  const baseAt = 34, layerAt = baseAt + 4 + bases.length * 6, clipAt = layerAt + 4 + layers.length * 4, paintAt = clipAt + clipPart.length;
  return Buffer.concat([
    u16(1, 0), u32(0, 0), u16(0), u32(baseAt, layerAt, clipAt, 0, 0),
    u32(bases.length), ...bases.flatMap((b) => [u16(b.number), u32(paintAt + b.paint.at - baseAt)]),
    u32(layers.length, ...layers.map((p) => paintAt + p.at - layerAt)),
    clipPart, ...order.map((p) => p.bytes),
  ]);
};

const writeCpal = () => {
  const all = font.CPAL.readUInt32BE(8);
  return Buffer.concat([u16(0, colours.length, 1, colours.length), u32(14), u16(0), ...colours.map((i) => font.CPAL.subarray(all + i * 4, all + i * 4 + 4))]);
};

/** [glyph] says which one stands for a sign. */
const writeCmap = (glyph) => {
  const groups = [];
  for (const [c, g] of [...hidden.map((c) => [c, NOTHING]), ...signs.map((c) => [c, glyph(c)])].sort((a, b) => a[0] - b[0])) {
    const last = groups.at(-1);
    if (last && c === last[1] + 1 && g === last[2] + c - last[0]) last[1] = c;
    else groups.push([c, c, g]);
  }
  return Buffer.concat([u16(0, 1, 3, 10), u32(12), u16(12, 0), u32(16 + groups.length * 12, 0, groups.length), ...groups.map((g) => u32(...g))]);
};

const advance = (g) => font.hmtx.readUInt16BE(Math.min(g, metrics - 1) * 4);
const bearing = (g) => (g < metrics ? font.hmtx.readUInt16BE(g * 4 + 2) : font.hmtx.readUInt16BE(metrics * 4 + (g - metrics) * 2));
/** What every font needs: its [shapes], and how wide each is and where it begins. */
const usual = (shapes, widths, cmap) => {
  const outlines = shapes.map((s) => Buffer.concat([s, Buffer.alloc(-s.length & 3)]));
  let end = 0;
  return {
    'OS/2': changed(font['OS/2'], [[64, Math.min(signs[0], 0xffff)], [66, 0xffff]]),
    cmap,
    glyf: Buffer.concat(outlines),
    head: changed(font.head, [[8, 0], [10, 0], [50, 1]]),
    hhea: changed(font.hhea, [[34, shapes.length]]),
    hmtx: Buffer.concat(widths.map((w) => u16(...w))),
    loca: u32(0, ...outlines.map((s) => (end += s.length))),
    maxp: changed(font.maxp, [[4, shapes.length]]),
    name: font.name,
    post: changed(font.post.subarray(0, 32), [[0, 3], [2, 0]]),
  };
};

const sum = (b) => {
  const whole = Buffer.concat([b, Buffer.alloc(-b.length & 3)]);
  let s = 0;
  for (let i = 0; i < whole.length; i += 4) s = (s + whole.readUInt32BE(i)) >>> 0;
  return s;
};
const write = (file, tables) => {
  const names = Object.keys(tables).sort((a, b) => (a < b ? -1 : 1)), power = Math.floor(Math.log2(names.length));
  const head = [u32(0x00010000), u16(names.length, 16 << power, power, (names.length - (1 << power)) * 16)], body = [];
  let at = 12 + names.length * 16, headAt = 0;
  for (const name of names) {
    const t = tables[name];
    if (name === 'head') headAt = at;
    head.push(Buffer.from(name, 'latin1'), u32(sum(t), at, t.length));
    body.push(t, Buffer.alloc(-t.length & 3));
    at += t.length + (-t.length & 3);
  }
  const out = Buffer.concat([...head, ...body]);
  out.writeUInt32BE((0xb1b0afba - sum(out)) >>> 0, headAt + 8);
  fs.writeFileSync(file, out);
  const way = zlib.brotliCompressSync(out, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 11 } }).length, kb = (n) => `${(n / 1024).toFixed(1)} KB`;
  console.log(`${file}: ${kb(out.length)}, ${kb(way)} on the way to a browser`);
};

write('assets/fonts/Emoji.ttf', {
  ...usual(shapes, kept.map((g) => (g === null ? [0, 0] : [advance(g), bearing(g)])), writeCmap((c) => numberOf.get(inFont.get(c)))),
  CPAL: writeCpal(),
  COLR: writeColr(),
});
// They are all as wide, so nothing moves when the pictures come.
const wide = [...new Set(signs.map((c) => advance(inFont.get(c))))];
if (wide.length !== 1) throw new Error(`Signs of several widths: ${wide}`);
write('assets/fonts/EmojiGaps.ttf', usual([shapes[0], Buffer.alloc(0), Buffer.alloc(0)], [[advance(0), bearing(0)], [0, 0], [wide[0], 0]], writeCmap(() => 2)));

console.log(`${signs.length} signs, ${kept.length} shapes, ${colours.length} colours`);
if (nowhere.length) console.log('In no font of ours:', nowhere.map((c) => `${String.fromCodePoint(c)} U+${c.toString(16).toUpperCase().padStart(4, '0')}`).join('  '));
