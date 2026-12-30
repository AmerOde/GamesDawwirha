import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../content/content_file.dart';
import 'place.dart';
import 'prop.dart';

/// Something that stands (or hangs) somewhere in a scene. [x] is its middle and
/// [y] where its feet are; of a thing in the sky, [y] is its middle too. Both
/// are shares of the scene, 0 to 1.
@immutable
class Placed {
  const Placed(this.what, this.x, this.y, {this.size = 1, this.flip = false, this.tilt = 0, this.tint = 0});

  factory Placed.fromJson(Map<String, dynamic> j) => Placed(
    Prop.read(j, 't'),
    _share(j, 'x'),
    _share(j, 'y'),
    size: (j['s'] as num? ?? 1).toDouble(),
    flip: j['flip'] as bool? ?? false,
    tint: j['tint'] as int? ?? 0,
  );

  static double _share(Map<String, dynamic> j, String key) {
    final v = j[key];
    must(v is num && v >= 0 && v <= 1, '"$key" لازم يكون بين 0 و1');
    return (v as num).toDouble();
  }

  final Prop what;
  final double x, y;

  /// How big it is, next to what it usually is there.
  final double size;

  /// It faces the other way.
  final bool flip;

  /// How far it leans over, in degrees.
  final int tilt;

  /// How far its colors are turned on the wheel, in degrees.
  final int tint;

  Map<String, dynamic> toJson() => {'t': what.id, 'x': x, 'y': y, if (size != 1) 's': size, if (flip) 'flip': true, if (tint != 0) 'tint': tint};

  Placed but({Prop? what, double? x, double? y, double? size, bool? flip, int? tilt, int? tint}) =>
      Placed(what ?? this.what, x ?? this.x, y ?? this.y, size: size ?? this.size, flip: flip ?? this.flip, tilt: tilt ?? this.tilt, tint: tint ?? this.tint);

  @override
  bool operator ==(Object other) =>
      other is Placed &&
      other.what == what &&
      other.x == x &&
      other.y == y &&
      other.size == size &&
      other.flip == flip &&
      other.tilt == tilt &&
      other.tint == tint;

  @override
  int get hashCode => Object.hash(what, x, y, size, flip, tilt, tint);
}

/// A place with things in it.
@immutable
class Scene {
  const Scene(this.place, this.things);

  factory Scene.fromJson(Map<String, dynamic> j) => Scene(ScenePlace.of(j.text('place')), [for (final t in j.objects('things')) Placed.fromJson(t)]);

  final ScenePlace place;
  final List<Placed> things;

  Map<String, dynamic> toJson() => {
    'place': place.name,
    'things': [for (final t in things) t.toJson()],
  };

  /// Everything is this much bigger than its size says: a finger has to hit it.
  static const _all = 1.12;

  /// Where the whole picture of [t] goes: in shares of the scene's width, both
  /// across and down.
  Rect squareOf(Placed t) {
    const high = 1 / ScenePlace.aspect;
    final sky = t.what.home == Home.sky, side = _all * t.what.size * t.size * (sky ? 1 : place.nearness(t.y)), box = t.what.box;
    final middle = t.flip ? 1 - box.center.dx : box.center.dx;
    // Its feet are on the line, not the lower edge of its picture.
    final top = t.y * high - side * (sky ? .5 : box.bottom);
    return Rect.fromLTWH(t.x - side * middle, top, side, side);
  }

  /// The part of that there is something on.
  Rect bodyOf(Placed t) {
    final all = squareOf(t), box = t.what.box;
    return Rect.fromLTRB(
      all.left + all.width * (t.flip ? 1 - box.right : box.left),
      all.top + all.height * box.top,
      all.left + all.width * (t.flip ? 1 - box.left : box.right),
      all.top + all.height * box.bottom,
    );
  }

  /// The same, as shares of the scene.
  Rect shareOf(Placed t) {
    final b = bodyOf(t);
    return Rect.fromLTRB(b.left, b.top * ScenePlace.aspect, b.right, b.bottom * ScenePlace.aspect);
  }

  /// How much of the smaller of two is behind the other, 0 to 1.
  double overlap(Placed a, Placed b) {
    final ra = bodyOf(a), rb = bodyOf(b), both = ra.intersect(rb);
    if (both.width <= 0 || both.height <= 0) return 0;
    return both.width * both.height / min(ra.width * ra.height, rb.width * rb.height);
  }

  /// Whether all of [t] is in the picture.
  bool holds(Placed t) {
    final b = shareOf(t);
    return b.left >= .005 && b.right <= .995 && b.top >= .01 && b.bottom <= 1.0;
  }
}

/// How something is not the same any more in the second picture.
enum ChangeKind {
  gone('اختفى', 'اختفت'),
  swap('تبدّل', 'تبدّلت'),
  big('كبر', 'كبرت'),
  small('صغر', 'صغرت'),
  flip('لفّ وجهه', 'لفّت وجهها'),
  tilt('مال', 'مالت'),
  tint('تغيّر لونه', 'تغيّر لونها'),
  move('تحرّك من مكانه', 'تحرّكت من مكانها'),
  extra('زاد', 'زادت');

  const ChangeKind(this._he, this._she);
  final String _he, _she;

  String of(Prop p) => p.she ? _she : _he;
}

/// One difference. [thing] is the place of what it happens to among the things
/// of the scene; for something [ChangeKind.extra] that is only in the second
/// picture, although it is listed there too.
@immutable
class SceneChange {
  const SceneChange(this.thing, this.kind, {this.to, this.x, this.y, this.turn});

  factory SceneChange.fromJson(Map<String, dynamic> j) => SceneChange(
    j['i'] as int,
    ChangeKind.values.asNameMap()[j.text('kind')] ?? (throw FormatException('ما في فرق اسمه "${j['kind']}"')),
    to: j['to'] == null ? null : Prop.read(j, 'to'),
    x: (j['x'] as num?)?.toDouble(),
    y: (j['y'] as num?)?.toDouble(),
    turn: j['turn'] as int?,
  );

  final int thing;
  final ChangeKind kind;

  /// What stands there now, for a [ChangeKind.swap].
  final Prop? to;

  /// Where it stands now, for a [ChangeKind.move].
  final double? x, y;

  /// How far its colors turn, for a [ChangeKind.tint].
  final int? turn;

  Map<String, dynamic> toJson() => {'i': thing, 'kind': kind.name, if (to != null) 'to': to!.id, 'x': ?x, 'y': ?y, 'turn': ?turn};

  /// What becomes of [t], or null when it is not there any more.
  Placed? apply(Placed t) => switch (kind) {
    ChangeKind.gone => null,
    ChangeKind.swap => t.but(what: to, flip: false, tint: 0),
    ChangeKind.big => t.but(size: t.size * 1.34),
    ChangeKind.small => t.but(size: t.size * .7),
    ChangeKind.flip => t.but(flip: !t.flip),
    ChangeKind.tilt => t.but(tilt: 32),
    ChangeKind.tint => t.but(tint: turn ?? 150),
    ChangeKind.move => t.but(x: x, y: y),
    ChangeKind.extra => t,
  };
}
