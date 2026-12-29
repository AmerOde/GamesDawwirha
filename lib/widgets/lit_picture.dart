import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// A picture with its light [on], or grey and in the dark when it is off.
class LitPicture extends StatelessWidget {
  const LitPicture({super.key, required this.on, required this.child});
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: on ? 1 : 0),
    duration: const Duration(milliseconds: 260),
    child: child,
    builder: (_, light, child) => _Filtered(filter: light == 1 ? null : filter(.12 + .88 * light, .42 + .58 * light), child: child),
  );

  /// [color] of 0 is grey, [light] of 0 is black.
  static ColorFilter filter(double color, double light) {
    const r = .2126, g = .7152, b = .0722;
    List<double> row(double pr, double pg, double pb) => [
      light * (r * (1 - color) + pr * color),
      light * (g * (1 - color) + pg * color),
      light * (b * (1 - color) + pb * color),
      0,
      0,
    ];
    return ColorFilter.matrix([...row(1, 0, 0), ...row(0, 1, 0), ...row(0, 0, 1), 0, 0, 0, 1, 0]);
  }
}

/// A `ColorFiltered` that costs nothing while there is no [filter]: with one,
/// the child is drawn on a layer of its own in every frame.
class _Filtered extends SingleChildRenderObjectWidget {
  const _Filtered({required this.filter, super.child});
  final ColorFilter? filter;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFiltered(filter);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderFiltered).filter = filter;
}

class _RenderFiltered extends RenderProxyBox {
  _RenderFiltered(this._filter);
  ColorFilter? _filter;

  set filter(ColorFilter? f) {
    if (f == _filter) return;
    final layered = alwaysNeedsCompositing;
    _filter = f;
    if (alwaysNeedsCompositing != layered) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => child != null && _filter != null;

  @override
  void paint(PaintingContext context, Offset offset) {
    final f = _filter;
    if (f == null) {
      layer = null;
      return super.paint(context, offset);
    }
    final on = (layer as ColorFilterLayer?) ?? ColorFilterLayer();
    on.colorFilter = f;
    context.pushLayer(on, super.paint, offset);
    layer = on;
  }
}
