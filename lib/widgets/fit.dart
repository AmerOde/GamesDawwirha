import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// How the screens fit every phone, in two steps:
///
/// * [FitPhone], once around the whole app: no screen ever has less room than
///   [FitPhone.least]. A smaller phone shows the same screens drawn smaller.
/// * [Middle] and [ShrinkToFit], around the part of a screen that holds a text
///   of any length: it gets smaller when it has to, so the buttons under it
///   stay. [FitText] is for a text alone in a small box.

/// Lays the app out for a phone with at least [least] of room, and draws it
/// smaller, as a whole, on a phone with less.
///
/// Room is what the phone's own bars leave. The keyboard does not count: it
/// comes and goes, and nothing should change size while someone types.
class FitPhone extends StatelessWidget {
  const FitPhone({super.key, required this.child});
  final Widget child;

  static const least = Size(360, 730);

  /// Where a phone starts to be a tall one, and [fitted] sizes stop growing.
  static const _tall = 800.0;

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.of(context);
    final room = phone.viewPadding.deflateSize(phone.size);
    final k = room.isEmpty ? 1.0 : min(1.0, min(room.width / least.width, room.height / least.height));
    // The same widgets at any size: another tree would start the app over.
    return FittedBox(
      child: SizedBox.fromSize(
        size: phone.size / k,
        child: MediaQuery(
          data: phone.copyWith(
            size: phone.size / k,
            devicePixelRatio: phone.devicePixelRatio * k,
            padding: phone.padding / k,
            viewPadding: phone.viewPadding / k,
            viewInsets: phone.viewInsets / k,
          ),
          child: _Room(room.height / k, child: child),
        ),
      ),
    );
  }
}

/// How high the room of the phone is. A [SafeArea] tells what is inside it that
/// there are no bars, so nobody there could work it out.
class _Room extends InheritedWidget {
  const _Room(this.high, {required super.child});
  final double high;

  static double of(BuildContext context) {
    if (context.dependOnInheritedWidgetOfExactType<_Room>() case final room?) return room.high;
    final phone = MediaQuery.of(context);
    return phone.size.height - phone.viewPadding.vertical;
  }

  @override
  bool updateShouldNotify(_Room old) => old.high != high;
}

/// A size for this phone: [snug] where there is just enough room, [roomy] on a
/// tall one, and in between on those between.
double fitted(BuildContext context, double snug, double roomy) {
  final t = (_Room.of(context) - FitPhone.least.height) / (FitPhone._tall - FitPhone.least.height);
  return lerpDouble(snug, roomy, t.clamp(0, 1))!;
}

/// The middle of a screen, in the room that what is above it and below it
/// leaves: at its own size, and smaller when that is too tall.
class Middle extends StatelessWidget {
  const Middle({super.key, required this.children, this.alignment = Alignment.center});
  final List<Widget> children;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Align(
    alignment: alignment,
    child: ShrinkToFit(
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    ),
  );
}

/// Shows [child] at its own size and, when that is too tall for the room it
/// gets, smaller as a whole: with more words to a line, so it still takes all
/// of the width. The child must not ask for all the height it can get.
class ShrinkToFit extends SingleChildRenderObjectWidget {
  const ShrinkToFit({super.key, required Widget super.child}) : _wholeWords = false, _line = 1;
  const ShrinkToFit._text({required Text super.child, required this._line}) : _wholeWords = true;

  /// Narrow boxes would break a long word in two: then it gets smaller too.
  final bool _wholeWords;

  /// See [FitText.line].
  final double _line;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderShrinkToFit(_wholeWords, _line);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderShrinkToFit).line = _line;
}

/// Shows [child] at its own size and, when that is higher than [high], drawn
/// smaller as a whole: nothing in it changes its place. Never under [least] of
/// its size, though: then it is higher after all, and can be scrolled.
class Squeeze extends SingleChildRenderObjectWidget {
  const Squeeze({super.key, required this.high, this.least = .75, required Widget super.child});
  final double high, least;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSqueeze(high, least);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderSqueeze).set(high, least);
}

/// A text that gets as big as its box allows, on as many lines as that takes.
class FitText extends StatelessWidget {
  const FitText(this.text, {super.key, required this.style, this.line = 1});
  final String text;
  final TextStyle style;

  /// How big it is at the most, of its size, on more than one line.
  final double line;

  @override
  Widget build(BuildContext context) => ShrinkToFit._text(
    line: line,
    child: Text(text, style: style, textAlign: TextAlign.center, textWidthBasis: TextWidthBasis.longestLine),
  );
}

/// Draws its child at [_k] of its size.
abstract class _RenderSmaller extends RenderProxyBox {
  double _k = 1;

  /// Where the child begins, when it does not take all of the width.
  double get _left => 0;
  Matrix4 get _transform => Matrix4.translationValues(_left, 0, 0)..scaleByDouble(_k, _k, 1, 1);

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) => transform.multiply(_transform);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => result.addWithPaintTransform(
    transform: _transform,
    position: position,
    hitTest: (r, p) => super.hitTestChildren(r, position: p),
  );

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_k == 1) {
      layer = null;
      return super.paint(context, offset);
    }
    layer = context.pushTransform(needsCompositing, offset, _transform, super.paint, oldLayer: layer as TransformLayer?);
  }
}

class _RenderSqueeze extends _RenderSmaller {
  _RenderSqueeze(this._high, this._least);
  double _high, _least;

  void set(double high, double least) {
    if (high == _high && least == _least) return;
    _high = high;
    _least = least;
    markNeedsLayout();
  }

  @override
  double get _left => (size.width - child!.size.width * _k) / 2;

  double _smaller(Size full) => full.height <= _high ? 1 : max(_high / full.height, _least);

  @override
  void performLayout() {
    child!.layout(constraints.copyWith(minHeight: 0, maxHeight: double.infinity), parentUsesSize: true);
    final full = child!.size;
    _k = _smaller(full);
    size = constraints.constrain(Size(full.width, full.height * _k));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final full = child!.getDryLayout(constraints.copyWith(minHeight: 0, maxHeight: double.infinity));
    return constraints.constrain(Size(full.width, full.height * _smaller(full)));
  }
}

class _RenderShrinkToFit extends _RenderSmaller {
  _RenderShrinkToFit(this._wholeWords, this._line);
  final bool _wholeWords;
  double _line;

  set line(double line) {
    if (line == _line) return;
    _line = line;
    markNeedsLayout();
  }

  /// The biggest it can be, down to half its size: below that nobody could read it.
  (Size, double) _fit(BoxConstraints room, ChildLayouter layout) {
    final word = _wholeWords ? child!.getMinIntrinsicWidth(double.infinity) : 0;
    final all = _line < 1 ? child!.getMaxIntrinsicWidth(double.infinity) : 0;
    for (var percent = 100; ; percent -= 2) {
      final k = percent / 100;
      final full = layout(child!, BoxConstraints(minWidth: room.minWidth / k, maxWidth: room.maxWidth / k));
      final fits = full.height * k <= room.maxHeight && word * k <= room.maxWidth && (k <= _line || all * k <= room.maxWidth);
      if (fits || percent == 50) return (room.constrain(full * k), k);
    }
  }

  @override
  void performLayout() {
    final (room, k) = _fit(constraints, ChildLayoutHelper.layoutChild);
    size = room;
    _k = k;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _fit(constraints, ChildLayoutHelper.dryLayoutChild).$1;
}
