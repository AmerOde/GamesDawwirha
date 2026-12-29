import 'package:flutter/material.dart';

/// What scrolls goes into the shade at an edge behind which there is more of
/// it: nothing is cut off flat, and it shows that there is something to scroll.
class ScrollShade extends StatefulWidget {
  const ScrollShade({super.key, required this.child, this.high = 26, this.color = const Color(0xFF160C30)});

  /// Something that scrolls down.
  final Widget child;
  final double high;

  /// Of the shade: that of what is around the list.
  final Color color;

  /// The shade begins this far outside, so that there is no line where it does.
  static const _outside = 10.0;

  @override
  State<ScrollShade> createState() => _ScrollShadeState();
}

class _ScrollShadeState extends State<ScrollShade> {
  bool _above = false, _below = false;

  bool _look(ScrollMetrics m) {
    if (m.axis != Axis.vertical) return false;
    final above = m.extentBefore > 2, below = m.extentAfter > 2;
    if (above != _above || below != _below) {
      setState(() {
        _above = above;
        _below = below;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
    onNotification: (n) => _look(n.metrics),
    child: NotificationListener<ScrollUpdateNotification>(
      onNotification: (n) => _look(n.metrics),
      child: Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          widget.child,
          Positioned(
            top: -ScrollShade._outside,
            left: 0,
            right: 0,
            height: ScrollShade._outside + widget.high,
            child: _Shade(on: _above, down: true, color: widget.color),
          ),
          Positioned(
            bottom: -ScrollShade._outside,
            left: 0,
            right: 0,
            height: ScrollShade._outside + widget.high,
            child: _Shade(on: _below, down: false, color: widget.color),
          ),
        ],
      ),
    ),
  );
}

class _Shade extends StatelessWidget {
  const _Shade({required this.on, required this.down, required this.color});
  final bool on, down;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedOpacity(
      opacity: on ? 1 : 0,
      duration: const Duration(milliseconds: 200),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: down ? Alignment.topCenter : Alignment.bottomCenter,
            end: down ? Alignment.bottomCenter : Alignment.topCenter,
            colors: [
              for (final a in const [0.0, .92, .52, 0.0]) color.withValues(alpha: a),
            ],
            stops: const [0, .28, .55, 1],
          ),
        ),
      ),
    ),
  );
}
