// The smaller files that lie beside the big pictures, in small/ and tiny/: for all
// the places where those are small on the screen. They are there sooner, and
// nothing has to be made smaller while the game runs. Needs ffmpeg.
//
//   node tool/small_pictures.mjs            all that are missing or older
//   node tool/small_pictures.mjs --all      every one of them
//
// How high they are is also written down in lib/widgets/art_image.dart.
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readdirSync, statSync } from 'node:fs';

const high = {
  avatars: { small: 204, tiny: 102 },
  salloum: { small: 336 },
  harbouq: { small: 300 },
  'harbouq/thief': { small: 300 },
  covers: { small: 400 },
  objects: { small: 240, tiny: 120 },
  'harbouq/eye': { tiny: 120 },
  rounds: { tiny: 96 },
  awards: { tiny: 72 },
};
/// Only shown from head to toe, over all of the screen.
const never = ['salloum_welcome.webp'];
const all = process.argv.includes('--all');

const files = Object.entries(high).flatMap(([folder, sizes]) => Object.entries(sizes).map(([size, pixels]) => [folder, size, pixels]));
for (const [folder, size, pixels] of files) {
  const from = `assets/images/${folder}`, to = `${from}/${size}`;
  mkdirSync(to, { recursive: true });
  let before = 0, after = 0;
  for (const name of readdirSync(from).filter((n) => n.endsWith('.webp') && !never.includes(n))) {
    const big = `${from}/${name}`, small = `${to}/${name}`;
    if (all || !existsSync(small) || statSync(small).mtimeMs < statSync(big).mtimeMs) {
      // What can be seen through does not lend its color to the edges.
      const scale = `format=gbrap,premultiply=inplace=1,scale=-1:${pixels}:flags=lanczos,unpremultiply=inplace=1,format=bgra`;
      execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', big, '-vf', scale, '-c:v', 'libwebp', '-quality', '82', '-compression_level', '6', '-preset', 'picture', small]);
    }
    before += statSync(big).size;
    after += statSync(small).size;
  }
  console.log(`${folder}: ${Math.round(before / 1024)} KB, ${size} ${Math.round(after / 1024)} KB`);
}
