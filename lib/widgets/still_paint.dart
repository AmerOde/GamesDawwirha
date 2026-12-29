import 'dart:async';
import 'dart:collection';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A painter whose work a [StillPaint] can keep: two with the same [traits]
/// paint the same on the same size.
abstract class StillPainter extends CustomPainter {
  const StillPainter();

  /// All that its work depends on, but for the size.
  Object get traits;

  /// How far it paints outside of a box of [size].
  double over(Size size) => 8;

  @override
  bool shouldRepaint(StillPainter old) => old.traits != traits;
}

/// Paints something that stays as it is behind its [child].
///
/// In a browser all of a screen is drawn anew for every frame in which
/// anything on it moves, and a slab alone is eight things to draw. So there a
/// picture is made of it: that is one thing to draw, and serves all that look
/// the same. When it changes it is drawn again, until it has come to rest.
class StillPaint extends SingleChildRenderObjectWidget {
  const StillPaint({super.key, required this.painter, this.size = Size.zero, super.child});
  final StillPainter painter;

  /// Its size without a [child].
  final Size size;

  /// Whether pictures are made. Phones draw next to the game, not in between.
  static bool on = kIsWeb;

  /// How long nothing about it may have changed, once it did.
  static const rest = Duration(milliseconds: 500);

  /// The pixels of the glass to one unit, or 0 if no picture may be made.
  static double _sharp(BuildContext context) => !on || context.dependOnInheritedWidgetOfExactType<DrawnLive>() != null
      ? 0
      : MediaQuery.maybeDevicePixelRatioOf(context) ?? View.of(context).devicePixelRatio;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderStillPaint(painter, size, _sharp(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderStillPaint).set(painter, size, _sharp(context));
}

/// Nothing in it is kept as a picture: it is all on one already, or somebody
/// takes one that is sharper than the screen.
class DrawnLive extends InheritedWidget {
  const DrawnLive({super.key, required super.child});

  @override
  bool updateShouldNotify(DrawnLive old) => false;
}

/// A thing made of many pieces that stays as it is, like a photo on a board:
/// once it has come to rest, one picture of all of it takes its place, and is
/// made together with those of the others that do. It is drawn again as soon as
/// anything on it changes. With something on it that never stops moving there is
/// no picture. On a phone it only has a layer of its own.
class StillCard extends SingleChildRenderObjectWidget {
  const StillCard({super.key, this.over = 10, super.child});

  /// How far it paints outside of its box.
  final double over;

  /// How long nothing about it may have changed, or have been scrolled.
  static const rest = Duration(seconds: 1);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderStillCard(over, StillPaint._sharp(context), Scrollable.maybeOf(context)?.position);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderStillCard).set(over, StillPaint._sharp(context), Scrollable.maybeOf(context)?.position);
}

typedef _Key = (Type, Object, Size, double);

/// Something a picture can be made of.
mixin _Model on RenderBox {
  StillPainter get _painter;
  double get _sharp;

  /// How far its corner is into a pixel of the screen, in pixels.
  Offset get _into => Offset.zero;

  _Key get _key => (_painter.runtimeType, _painter.traits, size, _sharp);
  bool get _kept => StillPaint.on && _sharp > 0 && !size.isEmpty;
}

class _RenderStillPaint extends RenderProxyBox with _Model {
  _RenderStillPaint(this._painter, this._room, this._sharp);
  @override
  StillPainter _painter;
  Size _room;

  @override
  double _sharp;

  /// The picture of it, as it is now.
  _Still? _still;
  Timer? _timer;

  /// It has just come onto the screen, and has not changed since.
  bool _fresh = true;

  void set(StillPainter painter, Size room, double sharp) {
    if (painter.runtimeType != _painter.runtimeType || painter.shouldRepaint(_painter) || sharp != _sharp) {
      _changed();
      markNeedsPaint();
    }
    _painter = painter;
    _sharp = sharp;
    if (room == _room) return;
    _room = room;
    markNeedsLayout();
  }

  void _changed() {
    _still?.release();
    _still = null;
    _timer?.cancel();
    _timer = null;
    _Still.waiting.remove(this);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _fresh = true;
  }

  @override
  void detach() {
    _changed();
    super.detach();
  }

  @override
  double computeMinIntrinsicWidth(double height) => child == null ? _wide : super.computeMinIntrinsicWidth(height);
  @override
  double computeMaxIntrinsicWidth(double height) => child == null ? _wide : super.computeMaxIntrinsicWidth(height);
  @override
  double computeMinIntrinsicHeight(double width) => child == null ? _high : super.computeMinIntrinsicHeight(width);
  @override
  double computeMaxIntrinsicHeight(double width) => child == null ? _high : super.computeMaxIntrinsicHeight(width);
  double get _wide => _room.width.isFinite ? _room.width : 0;
  double get _high => _room.height.isFinite ? _room.height : 0;

  @override
  Size computeSizeForNoChild(BoxConstraints constraints) => constraints.constrain(_room);

  @override
  void performLayout() {
    final before = hasSize ? size : null;
    super.performLayout();
    if (size != before) _changed();
    if (_fresh && _kept) _Still.waiting.fresh.add(this);
  }

  @override
  bool hitTestSelf(Offset position) => _painter.hitTest(position) ?? true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    if (_kept) {
      _still ??= _Still.of(_key);
      if (_still == null && _fresh) {
        // All that is new on the screen gets its picture now.
        _Still.waiting
          ..fresh.add(this)
          ..serve();
        _still = _Still.of(_key);
      }
    }
    _fresh = false;
    if ((_kept ? _still : null) case final still?) {
      // From one whole pixel on: its lines stay as thin as they were painted.
      final corner = (offset + still.from) * _sharp;
      still.draw(canvas, Offset(corner.dx.roundToDouble(), corner.dy.roundToDouble()) / _sharp);
    } else if (!size.isEmpty) {
      canvas
        ..save()
        ..translate(offset.dx, offset.dy);
      _painter.paint(canvas, size);
      canvas.restore();
      if (_kept) _timer ??= Timer(StillPaint.rest, () => _Still.waiting.add(this));
    }
    super.paint(context, offset);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty('painter', _painter))
      ..add(DiagnosticsProperty('picture', _still?._place))
      ..add(DiagnosticsProperty('sheet', _still?._sheet.image));
  }
}

class _RenderStillCard extends RenderProxyBox with _Model {
  _RenderStillCard(this._over, this._sharp, this._scroll);
  double _over;
  @override
  double _sharp;

  /// Of the list it is in.
  ScrollPosition? _scroll;

  /// The picture of it, and whether it is not like that any more.
  _Still? _still;
  bool _changed = true;
  Timer? _timer;

  /// All that have come to rest and have no picture yet.
  static final _due = LinkedHashSet<_RenderStillCard>.identity();

  @override
  late final _painter = _CardPainter(this);

  @override
  Offset get _into {
    final m = getTransformTo(null);
    // Turned, or of another size: it doesn't lie on the pixels anyway.
    if (m != Matrix4.translation(m.getTranslation())) return Offset.zero;
    return Offset(m[12] * _sharp % 1, m[13] * _sharp % 1);
  }

  void set(double over, double sharp, ScrollPosition? scroll) {
    _scroll = scroll;
    if (over == _over && sharp == _sharp) return;
    _over = over;
    _sharp = sharp;
    markNeedsPaint();
  }

  /// What is on it says so here when it has changed.
  @override
  bool get isRepaintBoundary => true;

  @override
  void markNeedsPaint() {
    _changed = true;
    super.markNeedsPaint();
  }

  @override
  void detach() {
    _forget();
    super.detach();
  }

  void _forget() {
    _due.remove(this);
    _timer?.cancel();
    _timer = null;
    _still?.release(forGood: true);
    _still = null;
    _changed = true;
  }

  void _wait([Duration time = StillCard.rest]) => _timer = Timer(time, () {
    if ((_scroll?.isScrollingNotifier.value ?? false) || !hasPictures(this)) return _wait();
    _due.add(this);
    super.markNeedsPaint();
  });

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_due.contains(this)) {
      for (final card in _Waiting._make(_due)) {
        _due.remove(card);
        card
          .._still = _Still.of(card._key)
          .._changed = false;
      }
    }
    if (_still case final still? when !_changed) return still.draw(context.canvas, offset + still.from);
    final due = _due.contains(this);
    _forget();
    super.paint(context, offset);
    // What is on layers of its own may move, and nothing would be heard of it.
    if (!_kept || (child?.needsCompositing ?? true)) return;
    if (!due) return _wait();
    // There was no room for it on the sheet.
    _wait(const Duration(milliseconds: 100));
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty('picture', _still?._place))
      ..add(DiagnosticsProperty('sheet', _still?._sheet.image));
  }
}

/// Whether all the pictures in [o] have been read.
bool hasPictures(RenderObject o) {
  if (o is RenderImage && o.image == null) return false;
  var all = true;
  o.visitChildren((child) => all = all && hasPictures(child));
  return all;
}

/// Paints what is on a [StillCard]: only while the screen is painted.
class _CardPainter extends StillPainter {
  const _CardPainter(this.card);
  final _RenderStillCard card;

  @override
  void paint(Canvas canvas, Size size) => _OnCanvas(canvas, size).paintChild(card.child!, Offset.zero);

  /// There are no two like it.
  @override
  Object get traits => card;

  @override
  double over(Size size) => card._over;
}

/// Lets widgets paint on a [canvas], as long as none has a layer of its own.
class _OnCanvas extends PaintingContext {
  _OnCanvas(this.canvas, Size size) : super(ContainerLayer(), Offset.zero & size);

  @override
  final Canvas canvas;

  @override
  void setIsComplexHint() {}
  @override
  void setWillChangeHint() {}
}

/// A picture of what a [StillPainter] paints: its place on a [_Sheet].
class _Still {
  _Still(this._sheet, this._place, this.from, this._sharp);
  final _Sheet _sheet;
  final Rect _place;

  /// Where it begins, from the corner of the box, and how many of its pixels
  /// there are to one unit.
  final Offset from;
  final double _sharp;
  int _users = 0;

  double get _pixels => _place.width * _place.height;

  static final _paint = Paint()..filterQuality = FilterQuality.low;

  void draw(Canvas canvas, Offset corner) => canvas.drawImageRect(_sheet.image, _place, corner & _place.size / _sharp, _paint);

  /// All there are, those that have not been used for the longest time first.
  static final _all = <_Key, _Still>{};

  static _Still? of(_Key key) {
    final still = _all.remove(key);
    if (still == null) return null;
    still._users++;
    return _all[key] = still;
  }

  /// How many pixels are kept of pictures that nobody shows.
  static const _spare = 4e6;

  /// It isn't shown there any more. Unless it is gone [forGood] it is kept for
  /// a while: the same may be shown again.
  void release({bool forGood = false}) {
    if (--_users > 0) return;
    if (forGood) {
      _all.removeWhere((_, still) => still == this);
      return _sheet.leaves();
    }
    var spare = _all.values.fold(0.0, (sum, s) => s._users > 0 ? sum : sum + s._pixels);
    _all.removeWhere((_, still) {
      if (still._users > 0 || spare <= _spare) return false;
      spare -= still._pixels;
      still._sheet.leaves();
      return true;
    });
  }

  static final waiting = _Waiting();
}

/// Pictures that were made at the same time. To make one takes nearly as long
/// as to make all of them, and they are drawn faster if they are on one image.
class _Sheet {
  _Sheet(this.image, this._count);
  final ui.Image image;
  int _count;

  /// One of them is not kept any longer.
  void leaves() {
    if (--_count == 0) image.dispose();
  }
}

/// Those that want a picture.
class _Waiting {
  /// They came with this frame: they do not have to wait.
  final fresh = LinkedHashSet<_RenderStillPaint>.identity();

  final _boxes = LinkedHashSet<_RenderStillPaint>.identity();
  Timer? _turn;

  /// How many pixels there are on a sheet, and between two pictures on it.
  static const _big = 1.6e6, _gap = 2;

  void add(_RenderStillPaint box) {
    _boxes.add(box);
    // The rest of the screen will ask for theirs any moment.
    _turn ??= Timer(const Duration(milliseconds: 100), _next);
  }

  void remove(_RenderStillPaint box) {
    fresh.remove(box);
    _boxes.remove(box);
    if (_boxes.isNotEmpty) return;
    _turn?.cancel();
    _turn = null;
  }

  void serve() {
    while (fresh.isNotEmpty) {
      fresh.removeAll(_make(fresh));
    }
  }

  void _next() {
    final clock = Stopwatch()..start();
    for (final box in _make(_boxes)) {
      _boxes.remove(box);
      box
        .._timer = null
        ..markNeedsPaint();
    }
    // Four fifths of the time are for all the rest.
    _turn = _boxes.isEmpty ? null : Timer(Duration(milliseconds: max(32, clock.elapsedMilliseconds * 4)), _next);
  }

  /// Makes a sheet for as many [boxes] as there is room for on it.
  static List<T> _make<T extends _Model>(Iterable<T> boxes) {
    final pieces = <_Key, _Piece>{}, served = <T>[];
    var pixels = 0.0;
    for (final box in boxes) {
      final key = box._key;
      if (!_Still._all.containsKey(key) && !pieces.containsKey(key)) {
        final piece = _Piece(box._painter, box.size, box._sharp, box._into);
        if (pixels > 0 && pixels + piece.pixels > _big) continue;
        pixels += piece.pixels;
        pieces[key] = piece;
      }
      served.add(box);
    }
    if (pieces.isNotEmpty) _paint(pieces, pixels);
    return served;
  }

  static void _paint(Map<_Key, _Piece> pieces, double pixels) {
    // In rows, the high ones first.
    final all = pieces.entries.toList()..sort((a, b) => b.value.high - a.value.high);
    final wide = all.fold(sqrt(pixels).ceil(), (wide, p) => max(wide, p.value.wide));
    final recorder = ui.PictureRecorder(), canvas = Canvas(recorder), places = <Rect>[];
    var x = 0, y = 0, row = 0;
    for (final MapEntry(value: piece) in all) {
      if (x + piece.wide > wide) {
        y += row + _gap;
        x = row = 0;
      }
      canvas
        ..save()
        ..clipRect(Rect.fromLTWH(x * 1.0, y * 1.0, piece.wide * 1.0, piece.high * 1.0))
        ..translate(x + piece.into.dx, y + piece.into.dy)
        ..scale(piece.sharp)
        ..translate(piece.over, piece.over);
      piece.painter.paint(canvas, piece.size);
      canvas.restore();
      places.add(Rect.fromLTWH(x * 1.0, y * 1.0, piece.wide * 1.0, piece.high * 1.0));
      x += piece.wide + _gap;
      row = max(row, piece.high);
    }
    final picture = recorder.endRecording();
    final _Sheet sheet;
    try {
      sheet = _Sheet(picture.toImageSync(wide, y + row), all.length);
    } catch (_) {
      // A browser with no room left for pictures: all of it goes on being drawn.
      StillPaint.on = false;
      return;
    } finally {
      picture.dispose();
    }
    for (final (i, MapEntry(:key, value: piece)) in all.indexed) {
      _Still._all[key] = _Still(sheet, places[i], -Offset(piece.over, piece.over) - piece.into / piece.sharp, piece.sharp);
    }
  }
}

/// What is to be on a sheet.
class _Piece {
  _Piece(this.painter, this.size, double sharp, this.into) {
    final out = painter.over(size);
    // A whole wall of it does not have to be that sharp.
    this.sharp = min(sharp, sqrt(_Waiting._big / ((size.width + 2 * out) * (size.height + 2 * out))));
    over = (out * this.sharp).ceil() / this.sharp;
  }
  final StillPainter painter;
  final Size size;
  final Offset into;
  late final double sharp, over;

  /// In pixels.
  late final wide = ((size.width + 2 * over) * sharp + into.dx).ceil(), high = ((size.height + 2 * over) * sharp + into.dy).ceil();
  double get pixels => 1.0 * wide * high;
}
