import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/art_image.dart';
import '../../widgets/juice.dart';
import '../../widgets/slab.dart';
import '../../widgets/still_paint.dart';
import '../scene/prop.dart';
import '../scene/scene_view.dart';

/// Reads and turns the dials of a [SafeDoor], and writes on its little screen.
class SafeDoorController {
  _SafeDoorState? _state;

  /// What the dials say now, from the left.
  List<int> get code => [...?_state?._now];

  /// Turns the dial at [place] to [n].
  void set(int place, int n) => _state?._turn(place, n);

  /// Turns all of them.
  void show(List<int> code) {
    for (final (i, n) in code.indexed) {
      set(i, n);
    }
  }

  /// Says something for a moment.
  void say(String text) => _state?._say(text);
}

/// The door of a safe: a dial for each place of its combination, a wheel to
/// try them with, and what is behind it.
class SafeDoor extends StatefulWidget {
  const SafeDoor({
    super.key,
    required this.controller,
    required this.length,
    required this.count,
    this.signs,
    required this.loot,
    required this.open,
    required this.over,
    this.fixed,
    required this.left,
    required this.of,
    required this.onTry,
  });
  final SafeDoorController controller;

  /// How many dials there are, and how much there is on each of them.
  final int length, count;

  /// Pictures in place of digits.
  final List<Prop>? signs;

  /// What is in it.
  final Prop loot;
  final bool open;

  /// Nothing can be turned any more.
  final bool over;

  /// The dial that is right for sure.
  final int? fixed;

  /// Tries that are left, out of so many.
  final int left, of;
  final VoidCallback onTry;

  @override
  State<SafeDoor> createState() => _SafeDoorState();
}

class _SafeDoorState extends State<SafeDoor> with TickerProviderStateMixin {
  late final _dials = [for (var i = 0; i < widget.length; i++) FixedExtentScrollController(initialItem: i)];
  late final _now = [for (var i = 0; i < widget.length; i++) i];

  /// The wheel turns a little and falls back, or goes all the way round.
  late final _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final _swing = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
  String? _said;
  Timer? _quiet;

  @override
  void initState() {
    super.initState();
    widget.controller._state = this;
  }

  @override
  void didUpdateWidget(SafeDoor old) {
    super.didUpdateWidget(old);
    widget.controller._state = this;
    if (widget.open && !old.open) _openUp();
    if (!widget.open && widget.left < old.left) _spin.forward(from: 0);
  }

  Future<void> _openUp() async {
    await _spin.animateTo(1, duration: const Duration(milliseconds: 620), curve: Curves.easeInOutCubic);
    if (!mounted) return;
    await _swing.animateTo(1, curve: Curves.easeInOutCubic);
  }

  @override
  void dispose() {
    if (widget.controller._state == this) widget.controller._state = null;
    _quiet?.cancel();
    for (final d in _dials) {
      d.dispose();
    }
    _spin.dispose();
    _swing.dispose();
    super.dispose();
  }

  void _turn(int place, int n) {
    final d = _dials[place];
    if (!d.hasClients) return;
    final at = d.selectedItem, turn = (n - at) % widget.count;
    d.animateToItem(at + (turn > widget.count / 2 ? turn - widget.count : turn), duration: const Duration(milliseconds: 550), curve: Curves.easeOutCubic);
  }

  void _say(String text) {
    _quiet?.cancel();
    setState(() => _said = text);
    _quiet = Timer(const Duration(milliseconds: 1900), () => setState(() => _said = null));
  }

  static const high = 186.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: high + 8,
    child: Stack(
      children: [
        Positioned.fill(
          child: _Inside(loot: widget.loot, open: widget.open),
        ),
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _swing,
            builder: (_, door) => _swing.value == 0
                ? door!
                : Transform(
                    alignment: Alignment.centerLeft,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, .0011)
                      ..rotateY(-1.82 * _swing.value),
                    child: door,
                  ),
            child: StillPaint(
              painter: const _DoorPainter(),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 13, 18, 19),
                child: Column(
                  children: [
                    _screen(),
                    const SizedBox(height: 7),
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          children: [
                            for (var i = 0; i < widget.length; i++) ...[Expanded(child: _dial(i)), SizedBox(width: widget.length > 3 ? 4 : 6)],
                            const SizedBox(width: 4),
                            _wheel(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _screen() {
    final said = _said ?? (widget.open ? 'انفتحت!' : (widget.over ? 'هذا هو الرقم' : 'دوّر الأقراص واضغط على العجلة'));
    final color = widget.open ? const Color(0xFF6BFFD3) : (_said != null ? const Color(0xFFFF8A8F) : const Color(0xFF7DE8FF));
    return Container(
      height: 27,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0D0820),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0xFF6A4BA8), width: 1.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(said, style: AppText.small.copyWith(fontSize: 14.5, height: 1.3, color: color)),
            ),
          ),
          const SizedBox(width: 8),
          // The tries that are left.
          for (var i = 0; i < widget.of; i++)
            Container(
              width: 11,
              height: 11,
              margin: const EdgeInsetsDirectional.only(start: 5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < widget.left ? const Color(0xFF39E6B4) : const Color(0xFF4A2338),
                border: Border.all(color: i < widget.left ? const Color(0xFFB9FFE9) : const Color(0xFFE93F52), width: 1.4),
              ),
            ),
        ],
      ),
    );
  }

  Widget _dial(int i) {
    final locked = widget.over || widget.fixed == i;
    Widget arrow(IconData icon, int by) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: locked ? null : () => _dials[i].animateToItem(_dials[i].selectedItem + by, duration: const Duration(milliseconds: 170), curve: Curves.easeOut),
      child: SizedBox(
        height: 21,
        width: double.infinity,
        child: Icon(icon, size: 27, color: locked ? const Color(0xFF6A5A92) : const Color(0xFFFFD667)),
      ),
    );
    return Column(
      children: [
        arrow(Icons.keyboard_arrow_up_rounded, -1),
        Expanded(
          child: StillPaint(
            painter: _WindowPainter(rim: widget.fixed == i || widget.open ? SlabLook.right.face : null),
            child: Padding(
              padding: const EdgeInsets.all(_WindowPainter.edge),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final item = box.maxHeight * .74;
                    return ScrollConfiguration(
                      behavior: const _AnyPointer(),
                      child: ListWheelScrollView.useDelegate(
                        controller: _dials[i],
                        itemExtent: item,
                        diameterRatio: 1.15,
                        perspective: .004,
                        physics: locked ? const NeverScrollableScrollPhysics() : const FixedExtentScrollPhysics(),
                        onSelectedItemChanged: (n) {
                          _now[i] = n % widget.count;
                          Sfx.instance
                            ..play(Sound.peg)
                            ..tap();
                        },
                        childDelegate: ListWheelChildLoopingListDelegate(
                          children: [
                            for (var n = 0; n < widget.count; n++)
                              Center(
                                child: widget.signs == null
                                    ? Text(
                                        '$n',
                                        textScaler: TextScaler.noScaling,
                                        style: AppText.logo.copyWith(fontSize: item * .92, height: 1.22, color: AppColors.ink),
                                      )
                                    : _sign(widget.signs![n], item * .86),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        arrow(Icons.keyboard_arrow_down_rounded, 1),
      ],
    );
  }

  /// A picture on a dial. Not as an [Image]: that asks the wheel it is on how
  /// fast it turns, and the wheel cannot tell before it is laid out.
  Widget _sign(Prop p, double size) => SizedBox.square(
    dimension: size,
    child: DecoratedBox(
      decoration: BoxDecoration(
        image: DecorationImage(
          image: artFor(context, p.asset, wide: size, high: size),
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        ),
      ),
    ),
  );

  Widget _wheel() => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: widget.over ? null : widget.onTry,
    child: SizedBox.square(
      dimension: widget.length > 3 ? 92 : 104,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _spin,
              builder: (_, wheel) =>
                  Transform.rotate(angle: widget.open ? 2 * pi * _spin.value : .62 * sin(pi * Curves.easeOut.transform(_spin.value)), child: wheel),
              child: const StillPaint(painter: _WheelPainter()),
            ),
          ),
          Text('افتح', style: AppText.big.copyWith(fontSize: 22, height: 1.4, color: AppColors.ink)),
        ],
      ),
    ),
  );
}

/// A mouse can turn the dials, too.
class _AnyPointer extends ScrollBehavior {
  const _AnyPointer();
  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;
  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) => child;
}

/// What is behind the door: light, and what was taken.
class _Inside extends StatelessWidget {
  const _Inside({required this.loot, required this.open});
  final Prop loot;
  final bool open;

  @override
  Widget build(BuildContext context) => StillPaint(
    painter: const _HolePainter(),
    child: !open
        ? null
        : Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                const SizedBox.square(dimension: 170, child: SunRays()),
                PropPicture(loot, size: 118)
                    .animate(delay: 900.ms)
                    .scale(begin: const Offset(.4, .4), end: const Offset(1, 1), duration: 520.ms, curve: Curves.easeOutBack)
                    .then()
                    .shimmer(duration: 900.ms, color: Colors.white54),
              ],
            ),
          ),
  );
}

const _line = Slab.line;

/// The dark room behind the door, in its golden frame.
class _HolePainter extends StillPainter {
  const _HolePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final all = RRect.fromLTRBR(0, 0, size.width, size.height - 3, const Radius.circular(26)), hole = all.deflate(10);
    canvas
      ..drawRRect(all.shift(const Offset(0, 5)), Paint()..color = const Color(0x47000000))
      ..drawRRect(all, Paint()..color = Slab.ink)
      ..drawRRect(
        all.deflate(_line),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFF0B8), AppColors.gold, Color(0xFFE48D14), Color(0xFFFFD65C), Color(0xFFB8680C)],
            stops: [0, .22, .52, .78, 1],
          ).createShader(all.outerRect),
      )
      ..drawRRect(hole.inflate(2), Paint()..color = const Color(0xFF3A1206))
      ..drawRRect(
        hole,
        Paint()
          ..shader = const RadialGradient(
            radius: .8,
            colors: [Color(0xFF8A4B12), Color(0xFF3D1B2E), Color(0xFF150A26)],
            stops: [0, .5, 1],
          ).createShader(hole.outerRect),
      );
  }

  @override
  Object get traits => 0;
}

/// The door: violet steel with rivets, on two hinges at its left edge.
class _DoorPainter extends StillPainter {
  const _DoorPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final all = RRect.fromLTRBR(0, 0, size.width, size.height - 5, const Radius.circular(26));
    canvas
      ..drawRRect(all.shift(const Offset(0, 6)), Paint()..color = const Color(0x55000000))
      ..drawRRect(all, Paint()..color = Slab.ink)
      ..drawRRect(
        all.deflate(_line),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFF0B8), AppColors.gold, Color(0xFFE48D14), Color(0xFFFFD65C), Color(0xFFB8680C)],
            stops: [0, .22, .52, .78, 1],
          ).createShader(all.outerRect),
      );
    final plate = all.deflate(9);
    canvas
      ..drawRRect(plate.inflate(1.6), Paint()..color = const Color(0xFF3A1206))
      ..drawRRect(
        plate,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF8C7BC6), Color(0xFF5A479B), Color(0xFF3A2A74), Color(0xFF2B1C5B)],
            stops: [0, .12, .6, 1],
          ).createShader(plate.outerRect),
      );
    // Brushed steel: light that lies across it.
    final light = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x00FFFFFF), Color(0x24FFFFFF), Color(0x00FFFFFF), Color(0x18FFFFFF), Color(0x00FFFFFF)],
        stops: [.1, .3, .44, .6, .74],
      ).createShader(plate.outerRect);
    canvas
      ..drawRRect(plate, light)
      ..drawRRect(
        plate.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Colors.white.withValues(alpha: .22),
      );
    for (final at in [
      Offset(plate.left + 9, plate.top + 9),
      Offset(plate.right - 9, plate.top + 9),
      Offset(plate.left + 9, plate.bottom - 9),
      Offset(plate.right - 9, plate.bottom - 9),
    ]) {
      canvas
        ..drawCircle(at + const Offset(0, 1), 4.4, Paint()..color = const Color(0x80140A2C))
        ..drawCircle(at, 3.8, Paint()..color = const Color(0xFFE9A72A))
        ..drawCircle(at - const Offset(1, 1.2), 1.4, Paint()..color = const Color(0xFFFFF3C4));
    }
    for (final y in [size.height * .26, size.height * .7]) {
      final hinge = RRect.fromLTRBR(-3, y - 14, 8, y + 14, const Radius.circular(5));
      canvas
        ..drawRRect(hinge.inflate(1.8), Paint()..color = Slab.ink)
        ..drawRRect(
          hinge,
          Paint()..shader = const LinearGradient(colors: [Color(0xFFFFF0B8), Color(0xFFE48D14), Color(0xFF9A5208)]).createShader(hinge.outerRect),
        );
    }
  }

  @override
  Object get traits => 0;
}

/// The window of a dial: a drum of cream enamel behind it.
class _WindowPainter extends StillPainter {
  const _WindowPainter({this.rim});
  final Color? rim;

  static const edge = 5.0;

  @override
  void paint(Canvas canvas, Size size) {
    final all = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)), hole = all.deflate(edge);
    canvas
      ..drawRRect(all, Paint()..color = Slab.ink)
      ..drawRRect(
        all.deflate(1.8),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: rim == null ? const [Color(0xFFFFE9A0), Color(0xFFE9A72A), Color(0xFFA35A08)] : [SlabLook.right.light, rim!, SlabLook.right.side],
          ).createShader(all.outerRect),
      )
      ..drawRRect(hole.inflate(1.4), Paint()..color = const Color(0xFF2A1206))
      ..drawRRect(
        hole,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF9C7B4E), Color(0xFFF6E3BE), Color(0xFFFFFBF0), Color(0xFFF6E3BE), Color(0xFF8A6A40)],
            stops: [0, .24, .5, .76, 1],
          ).createShader(hole.outerRect),
      );
  }

  @override
  Object get traits => rim ?? 0;
}

/// The wheel that opens it: five spokes in a golden ring, and a hub.
class _WheelPainter extends StillPainter {
  const _WheelPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final at = size.center(Offset.zero), r = size.shortestSide / 2 - 4, box = Rect.fromCircle(center: at, radius: r);
    const gold = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFFF3C4), AppColors.gold, Color(0xFFD9820F), Color(0xFFFFD65C), Color(0xFFB8680C)],
      stops: [0, .25, .55, .78, 1],
    );
    final face = Paint()..shader = gold.createShader(box);
    Paint stroke(double wide, {Color? color}) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = wide
      ..color = color ?? Slab.ink
      ..shader = color == null ? null : gold.createShader(box);
    canvas.drawCircle(at + const Offset(0, 4), r, Paint()..color = const Color(0x50000000));
    final ends = [for (var i = 0; i < 5; i++) at + Offset.fromDirection(-pi / 2 + i * 2 * pi / 5, r - 3)];
    for (final e in ends) {
      canvas.drawLine(at, e, stroke(15));
    }
    canvas.drawCircle(at, r - 6, stroke(13));
    for (final e in ends) {
      canvas.drawLine(at, e, stroke(10, color: AppColors.gold));
    }
    canvas.drawCircle(at, r - 6, stroke(8.4, color: AppColors.gold));
    for (final e in ends) {
      canvas
        ..drawCircle(e, 7.4, Paint()..color = Slab.ink)
        ..drawCircle(e, 5.6, face)
        ..drawCircle(e - const Offset(1.4, 1.8), 1.7, Paint()..color = const Color(0xCCFFFFFF));
    }
    final hub = r * .5;
    canvas
      ..drawCircle(at, hub + 2.4, Paint()..color = Slab.ink)
      ..drawCircle(at, hub, Paint()..color = const Color(0xFFA35A08))
      ..drawCircle(at - const Offset(0, 1.6), hub - 1.8, face)
      ..drawCircle(
        at - const Offset(0, 1.6),
        hub - 3.2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0x8CFFFFFF),
      );
  }

  @override
  Object get traits => 0;
}
