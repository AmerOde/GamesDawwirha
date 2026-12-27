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
          child: child,
        ),
      ),
    );
  }
}

/// A size for this phone: [snug] where there is just enough room, [roomy] on a
/// tall one, and in between on those between.
double fitted(BuildContext context, double snug, double roomy) {
  final phone = MediaQuery.of(context);
  final room = phone.size.height - phone.viewPadding.vertical;
  final t = (room - FitPhone.least.height) / (FitPhone._tall - FitPhone.least.height);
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
  const ShrinkToFit({super.key, required Widget super.child}) : _wholeWords = false;
  const ShrinkToFit._text({required Text super.child}) : _wholeWords = true;

  /// Narrow boxes would break a long word in two: then it gets smaller too.
  final bool _wholeWords;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderShrinkToFit(_wholeWords);
}

/// A text that gets as big as its box allows, on as many lines as it takes.
class FitText extends StatelessWidget {
  const FitText(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => ShrinkToFit._text(
    child: Text(text, style: style, textAlign: TextAlign.center),
  );
}

class _RenderShrinkToFit extends RenderProxyBox {
  _RenderShrinkToFit(this._wholeWords);
  final bool _wholeWords;
  double _k = 1;
  Matrix4 get _transform => Matrix4.diagonal3Values(_k, _k, 1);

  /// The biggest it can be, down to half its size: below that nobody could read it.
  (Size, double) _fit(BoxConstraints room, ChildLayouter layout) {
    final word = _wholeWords ? child!.getMinIntrinsicWidth(double.infinity) : 0;
    for (var percent = 100; ; percent -= 2) {
      final k = percent / 100;
      final full = layout(child!, BoxConstraints(minWidth: room.minWidth / k, maxWidth: room.maxWidth / k));
      final fits = full.height * k <= room.maxHeight && word * k <= room.maxWidth;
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
