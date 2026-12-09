// Generates the prototype's original sound effects as WAV files.
// Run: dart run tool/gen_sfx.dart
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const sr = 22050;
final rnd = Random(7);

List<double> silence(double s) => List.filled((s * sr).round(), 0);

/// A tone with exponential decay; [f1] lets the pitch glide.
List<double> tone(double f0, double dur,
    {double f1 = -1, double decay = 6, double vol = .6, bool square = false}) {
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

void main() {
  Directory('assets/sfx').createSync(recursive: true);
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
  write('win', mix([
    tone(523, .2, decay: 8), tone(659, .2, decay: 8), tone(784, .2, decay: 8),
    tone(1047, .9, decay: 3, vol: .5), tone(784, .9, decay: 3, vol: .35), tone(659, .9, decay: 3, vol: .3),
  ], [0, .12, .24, .38, .38, .38]));
  write('whoosh', noise(.4, vol: .7, sweep: true));
}
