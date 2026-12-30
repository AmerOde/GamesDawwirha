// Generates the game's own sound effects as WAV files.
// Run: dart run tool/gen_sfx.dart        the prototype's
//      dart run tool/gen_sfx.dart show   the vote count of «مين فينا» and its newspaper
//      dart run tool/gen_sfx.dart wheel  عجلة الحكم
//      dart run tool/gen_sfx.dart duel   الثأر
//      dart run tool/gen_sfx.dart wipe   the wheel between two parts of a night
//      dart run tool/gen_sfx.dart world  the games of عالم حربوق
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const sr = 22050;
final rnd = Random(7);

List<double> silence(double s) => List.filled((s * sr).round(), 0);

/// A tone with exponential decay; [f1] lets the pitch glide.
List<double> tone(double f0, double dur, {double f1 = -1, double decay = 6, double vol = .6, bool square = false}) {
  final n = (dur * sr).round();
  final out = List<double>.filled(n, 0);
  var phase = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / sr;
    final f = f1 < 0 ? f0 : f0 + (f1 - f0) * (i / n);
    phase += 2 * pi * f / sr;
    var s = sin(phase) + .25 * sin(2 * phase) + .1 * sin(3 * phase);
    if (square) s = s >= 0 ? .7 : -.7;
    final attack = min(1.0, t / .004);
    out[i] = s * vol * attack * exp(-decay * t);
  }
  return out;
}

List<double> noise(double dur, {double vol = .5, double decay = 10, bool sweep = false}) {
  final n = (dur * sr).round();
  final out = List<double>.filled(n, 0);
  var lp = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / sr;
    // simple one-pole low-pass, opened up over time for a "whoosh"
    final a = sweep ? .05 + .5 * (i / n) : .5;
    lp += a * ((rnd.nextDouble() * 2 - 1) - lp);
    final env = sweep ? sin(pi * i / n) : exp(-decay * t);
    out[i] = lp * vol * env;
  }
  return out;
}

List<double> mix(List<List<double>> parts, [List<double>? offsets]) {
  var len = 0;
  for (var i = 0; i < parts.length; i++) {
    final off = ((offsets?[i] ?? 0) * sr).round();
    len = max(len, off + parts[i].length);
  }
  final out = List<double>.filled(len, 0);
  for (var i = 0; i < parts.length; i++) {
    final off = ((offsets?[i] ?? 0) * sr).round();
    for (var j = 0; j < parts[i].length; j++) {
      out[off + j] += parts[i][j];
    }
  }
  return out;
}

void write(String name, List<double> s) {
  final data = ByteData(44 + s.length * 2);
  void str(int o, String v) {
    for (var i = 0; i < v.length; i++) {
      data.setUint8(o + i, v.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  data.setUint32(4, 36 + s.length * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, sr, Endian.little);
  data.setUint32(28, sr * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  str(36, 'data');
  data.setUint32(40, s.length * 2, Endian.little);
  for (var i = 0; i < s.length; i++) {
    data.setInt16(44 + i * 2, (s[i].clamp(-1.0, 1.0) * 32000).round(), Endian.little);
  }
  File('assets/sfx/$name.wav').writeAsBytesSync(data.buffer.asUint8List());
  stdout.writeln('assets/sfx/$name.wav');
}

/// What is sharp in a noise: a click, a rustle, a cymbal.
List<double> hiss(double dur, {double vol = .5, double decay = 30, double cut = .5, bool swell = false}) {
  final n = (dur * sr).round();
  var low = 0.0;
  return [
    for (var i = 0; i < n; i++)
      () {
        final s = rnd.nextDouble() * 2 - 1;
        low += cut * (s - low);
        return (s - low) * vol * (swell ? sin(pi * i / n) : exp(-decay * i / sr));
      }(),
  ];
}

/// Trumpets and trombones on one chord: many bright overtones that dull as it fades.
List<double> brass(List<double> notes, double dur, {double vol = .5, double decay = 3}) {
  final n = (dur * sr).round();
  return [
    for (var i = 0; i < n; i++)
      () {
        final t = i / sr, bright = 9 * exp(-2.2 * t) + 2;
        var s = 0.0;
        for (final f in notes) {
          final p = 2 * pi * f * t * (1 + .0015 * sin(2 * pi * 5.5 * t));
          for (var h = 1; h <= 9; h++) {
            s += sin(h * p) / h * exp(-h / bright);
          }
        }
        return s / notes.length * vol * min(1.0, t / .012) * exp(-decay * t);
      }(),
  ];
}

void main(List<String> args) {
  Directory('assets/sfx').createSync(recursive: true);
  args.contains('show')
      ? show()
      : args.contains('wheel')
      ? wheel()
      : args.contains('duel')
      ? duel()
      : args.contains('wipe')
      ? wipe()
      : args.contains('world')
      ? world()
      : prototype();
}

void world() {
  // The bolts of a safe go back one after the other, the heavy door gives way, and there is a shine behind it.
  write(
    'unlock',
    mix(
      [
        for (var i = 0; i < 4; i++) tone(520 - 40.0 * i, .07, f1: 300, decay: 55, vol: .5),
        for (var i = 0; i < 4; i++) noise(.03, vol: .8, decay: 170),
        tone(92, .5, f1: 52, decay: 8, vol: .95),
        noise(.16, vol: .9, decay: 28),
        // Its hinges.
        [for (final (i, v) in tone(310, .42, f1: 390, decay: 3, vol: .16).indexed) v * (.4 + .6 * sin(2 * pi * 23 * i / sr))],
        for (final (i, f) in const [784.0, 988.0, 1175.0, 1568.0].indexed) tone(f, .7 - .08 * i, decay: 6, vol: .3),
      ],
      [0, .085, .17, .255, 0, .085, .17, .255, .36, .36, .42, .62, .7, .78, .86],
    ),
  );
  // Its wheel does not move: metal on metal.
  write(
    'clank',
    mix([
      tone(185, .3, f1: 160, decay: 16, vol: .8),
      tone(1210, .18, decay: 30, vol: .22),
      tone(1630, .14, decay: 36, vol: .14),
      noise(.07, vol: .9, decay: 60),
    ]),
  );
  // A sign turns into a letter: the type of an old machine, and a small bell.
  write(
    'decode',
    mix(
      [
        noise(.025, vol: 1, decay: 190),
        tone(1650, .03, f1: 900, decay: 110, vol: .4),
        tone(1319, .22, decay: 18, vol: .3),
        tone(1976, .2, decay: 20, vol: .16),
      ],
      [0, 0, .035, .05],
    ),
  );
  // Somebody turns off the lights: the switch, and the hum that dies away.
  write(
    'dark',
    mix(
      [
        tone(900, .03, f1: 500, decay: 120, vol: .6),
        noise(.03, vol: .9, decay: 160),
        tone(240, .55, f1: 60, decay: 5, vol: .5),
        noise(.4, vol: .3, sweep: true),
      ],
      [0, 0, .03, .03],
    ),
  );
  // A red thread is pulled tight between two pins.
  write(
    'link',
    mix([tone(420, .16, f1: 940, decay: 14, vol: .42), hiss(.1, vol: .3, cut: .35, swell: true), tone(1175, .24, decay: 13, vol: .3)], [0, 0, .11]),
  );
}

void wipe() {
  // The wheel closes over the screen with ever faster pegs, shuts with two
  // notes under the name of the game, and opens again.
  const pegs = [0.0, .078, .146, .203, .249, .285, .312];
  write(
    'wipe',
    mix(
      [
        for (final (i, _) in pegs.indexed) tone(880 + 60.0 * i, .05, f1: 600, decay: 85, vol: .14 + .04 * i),
        noise(.37, vol: .55, sweep: true),
        tone(160, .26, f1: 64, decay: 15, vol: .8),
        noise(.06, vol: .7, decay: 70),
        tone(587, .3, decay: 13, vol: .3),
        tone(880, .42, decay: 9, vol: .3),
        noise(.36, vol: .5, sweep: true),
      ],
      [...pegs, 0, .33, .33, .35, .45, .52],
    ),
  );
}

void duel() {
  // Lightning: the crack, the sparks that sizzle after it, and the thunder that rolls away.
  final sizzle = hiss(.5, vol: .75, decay: 7, cut: .7), roll = noise(1.1, vol: 1, decay: 3.4);
  var low = 0.0;
  write(
    'thunder',
    mix(
      [
        hiss(.12, vol: 1, decay: 34, cut: .35),
        noise(.3, vol: 1, decay: 15),
        // It spits: on and off, faster than one can count.
        [for (var i = 0; i < sizzle.length; i++) sizzle[i] * (rnd.nextInt(1000) < 6 || sin(2 * pi * 47 * i / sr) + sin(2 * pi * 31 * i / sr) > .2 ? 1 : .12)],
        [for (var i = 0; i < roll.length; i++) (low += .09 * (roll[i] - low)) * 2.6 * (.75 + .25 * sin(2 * pi * 9 * i / sr))],
        tone(74, .8, f1: 36, decay: 5, vol: .8),
      ],
      [0, 0, .03, .02, 0],
    ),
  );
}

void wheel() {
  // A peg of the wheel gets past the pointer: wood on metal.
  write('peg', mix([tone(1180, .055, f1: 760, decay: 80, vol: .55), noise(.02, vol: .8, decay: 230), tone(2750, .03, decay: 140, vol: .14)]));
  // The scroll rolls out: thick paper, and the knock of the lower rod.
  final paper = hiss(.5, vol: .8, cut: .3, swell: true), low = noise(.5, vol: .5, sweep: true);
  write(
    'scroll',
    mix(
      [
        [for (var i = 0; i < paper.length; i++) (paper[i] + low[i] * .6) * (.62 + .38 * sin(2 * pi * (18 + 14 * i / paper.length) * i / sr))],
        tone(240, .12, f1: 150, decay: 30, vol: .55),
        noise(.04, vol: .5, decay: 90),
      ],
      [0, .46, .46],
    ),
  );
}

void show() {
  // A big stage light goes on: the clunk of its switch.
  write('spot', mix([tone(150, .22, f1: 85, decay: 20, vol: .8), noise(.09, vol: .9, decay: 55), tone(2350, .16, decay: 34, vol: .12)]));
  // A vote leaves the box.
  write('paper', mix([hiss(.17, vol: .55, cut: .35, swell: true), tone(420, .12, f1: 900, decay: 22, vol: .22)]));
  // A heart: lub-dub.
  write('heart', mix([tone(98, .2, f1: 58, decay: 15, vol: .95), tone(86, .2, f1: 52, decay: 17, vol: .7)], [0, .21]));
  // The newsreel: three quick notes while the page spins closer, and it lands on the big one.
  write(
    'news',
    mix(
      [
        brass([196, 294, 392], .13, vol: .5, decay: 9),
        brass([196, 294, 392], .13, vol: .55, decay: 9),
        brass([196, 294, 392], .13, vol: .6, decay: 9),
        brass([131, 196, 262, 311, 392], 1.5, vol: .78, decay: 2.3),
        tone(82, .7, f1: 46, decay: 5, vol: .5),
        hiss(1.3, vol: .28, decay: 3.6, cut: .6),
      ],
      [0, .14, .28, .46, .46, .46],
    ),
  );
  // The red stamp comes down on the paper.
  write('stamp', mix([tone(125, .22, f1: 62, decay: 17, vol: .95), noise(.12, vol: 1, decay: 42), hiss(.05, vol: .4, decay: 90)]));
  // A camera: up and down goes the shutter.
  write('shutter', mix([hiss(.05, vol: .7, decay: 110), hiss(.07, vol: .55, decay: 80), tone(3100, .03, decay: 140, vol: .12)], [0, .065, .065]));
}

void prototype() {
  write('tick', mix([tone(1400, .05, decay: 60, vol: .5), noise(.02, vol: .3, decay: 200)]));
  write('tick_urgent', mix([tone(1900, .07, decay: 45, vol: .6), tone(950, .07, decay: 45, vol: .3)]));
  write('flip', noise(.28, vol: .9, sweep: true));
  write('pop', tone(600, .09, f1: 1100, decay: 25, vol: .5));
  write('correct', mix([tone(784, .18, decay: 10), tone(1175, .35, decay: 7)], [0, .1]));
  write('wrong', mix([tone(220, .35, f1: 150, decay: 5, vol: .45, square: true), tone(233, .35, f1: 160, decay: 5, vol: .3)]));
  write('timeup', mix([tone(523, .15, decay: 12, square: true, vol: .35), tone(392, .45, decay: 5, square: true, vol: .35)], [0, .16]));
  // Drum roll: dense noise hits building in volume, then a boom.
  final roll = <List<double>>[];
  final offs = <double>[];
  for (var i = 0; i < 28; i++) {
    roll.add(noise(.06, vol: .15 + .35 * i / 28, decay: 40));
    offs.add(i * .045);
  }
  roll.add(mix([tone(70, .6, decay: 5, vol: .9), noise(.3, vol: .6, decay: 12)]));
  offs.add(28 * .045);
  write('drumroll', mix(roll, offs));
  // Win fanfare: a rising major arpeggio + a held chord.
  write(
    'win',
    mix(
      [
        tone(523, .2, decay: 8),
        tone(659, .2, decay: 8),
        tone(784, .2, decay: 8),
        tone(1047, .9, decay: 3, vol: .5),
        tone(784, .9, decay: 3, vol: .35),
        tone(659, .9, decay: 3, vol: .3),
      ],
      [0, .12, .24, .38, .38, .38],
    ),
  );
  write('whoosh', noise(.4, vol: .7, sweep: true));
}
