import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../widgets/art_image.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_logo.dart';
import '../../widgets/show_time.dart';
import '../../widgets/wheel_ring.dart';
import '../host/salloum.dart';

/// The top of the home: سلّوم with open arms before the wheel with all the
/// games, and the name of the game. It comes on when the app starts.
class HomeStage extends StatefulWidget {
  const HomeStage({super.key, required this.line, required this.clock, required this.onReady, this.mood, this.hop, this.onTap});

  /// What he says.
  final String line;

  /// Of the entrance, in milliseconds.
  final Animation<double> clock;

  /// The pictures have been read: from now on it can start.
  final VoidCallback onReady;

  /// How he looks while nobody can play. He is there down to his chest then,
  /// and the wheel stands still. Null when all is well.
  final HostMood? mood;

  /// He jumps.
  final Animation<double>? hop;
  final VoidCallback? onTap;

  /// When he comes up, when the word is hammered on, and when he speaks.
  static const comes = 260.0, _logo = 560.0, hit = _logo + GameLogo.hits, crowned = _logo + GameLogo.crowned, speaks = 1250.0;

  @override
  State<HomeStage> createState() => _HomeStageState();
}

class _HomeStageState extends State<HomeStage> with SingleTickerProviderStateMixin {
  final _motion = WheelMotion()..turned = .2;
  late final Ticker _ticker = createTicker(_tick);
  Duration _before = Duration.zero;
  List<ImageProvider> _pictures = const [];

  static const _games = [GameArt.act, GameArt.who, GameArt.fingers, GameArt.trivia, GameArt.chat, GameArt.proverb, GameArt.duel, GameArt.wheel];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.wait([for (final p in _pictures) precacheImage(p, context, onError: (_, _) {})]);
      if (mounted) widget.onReady();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _live();
  }

  @override
  void didUpdateWidget(HomeStage old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood) _live();
  }

  void _live() {
    final still = MediaQuery.disableAnimationsOf(context) || widget.mood != null;
    _motion.lights = widget.mood == null ? WheelLights.waiting : WheelLights.low;
    if (still) {
      _ticker.stop();
      // As it looks once all the bulbs are on.
      _motion.clock += 2;
    } else if (!_ticker.isActive) {
      _before = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = min((now - _before).inMicroseconds / 1e6, .1);
    _before = now;
    // It is thrown on, and then it goes on slowly.
    _motion
      ..speed = .14 + 11 * exp(-3.4 * widget.clock.value / 1000) * span(widget.clock.value, 0, 60)
      ..clock += dt
      ..turned += _motion.speed * dt
      ..show();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  /// This much always fits. What a screen has more of is above it, or on its
  /// sides.
  static const _least = Size(372, 452);
  static const _logoWide = 308.0;

  /// A picture for the wheel. The page asks for them before the game is there,
  /// so they are the same files on every phone.
  static ImageProvider _onWheel(String game) => artOf(game, high: 180);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final k = min(box.maxWidth / _least.width, box.maxHeight / _least.height);
      if (k <= 0) return const SizedBox();
      final size = Size(box.maxWidth / k, box.maxHeight / k), phone = MediaQuery.of(context);
      // Every picture is read as big as it is seen here, but not once more for
      // each step of a window that changes its size.
      final glass = (4 * k * phone.devicePixelRatio).ceil() / 4;
      return MediaQuery(
        data: phone.copyWith(devicePixelRatio: glass),
        child: Builder(builder: (context) => _show(context, size, glass, (.75 / k).clamp(1, 1.35))),
      );
    },
  );

  /// All of it, in a box of [size]. There are [glass] pixels to a unit. Where
  /// all of it is small, what he says is [louder], to be read all the same.
  Widget _show(BuildContext context, Size size, double glass, double louder) {
    final more = size.height - _least.height, middle = size.width / 2;
    final tall = min(400 + .55 * more, 480.0), top = size.height - 118 - .535 * tall, wide = tall * _Welcome.aspect;
    const wheel = 384.0;
    final hub = Offset(middle, top + 122 + .1 * more);
    final body = artFor(context, GameArt.welcome, wide: wide);
    _pictures = [
      body,
      WheelArt.picture(context, GameArt.wheelFrame, wide: WheelRing.size.width, wheel: wheel),
      ...GameLogo.pictures(context, _logoWide),
      for (final game in _games) _onWheel(game),
    ];
    return FittedBox(
      child: SizedBox.fromSize(
        size: size,
        child: AnimatedBuilder(
          animation: widget.clock,
          // The word hits all of it.
          builder: (_, child) => Transform.translate(offset: Offset(0, 5 * swing(widget.clock.value, HomeStage.hit, fast: 40)), child: child),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: hub.dx - WheelRing.hub.dx / WheelRing.size.width * wheel,
                top: hub.dy - WheelRing.hub.dy / WheelRing.size.width * wheel,
                child: _wheel(wheel),
              ),
              if (widget.mood case final mood?)
                Positioned(
                  left: middle - 125,
                  bottom: 118,
                  child: Salloum(mood: mood, size: 250),
                )
              else
                Positioned(
                  left: middle - wide / 2,
                  top: top,
                  width: wide,
                  height: tall,
                  child: _salloum(_Welcome(picture: body, motion: _motion)),
                ),
              // His feet and those of the wheel are in the dark.
              Positioned(
                left: -400,
                right: -400,
                bottom: -130,
                height: 330,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          BackgroundTheme.overlay.withValues(alpha: 0),
                          BackgroundTheme.overlay.withValues(alpha: .92),
                          BackgroundTheme.overlay.withValues(alpha: .92),
                          BackgroundTheme.overlay.withValues(alpha: 0),
                        ],
                        stops: const [0, .5, .76, 1],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: middle - _logoWide / 2,
                bottom: 0,
                child: IgnorePointer(
                  child: GameLogo(width: _logoWide, clock: widget.clock, starts: HomeStage._logo),
                ),
              ),
              Positioned(
                left: middle - 176,
                top: top - 58,
                width: 160,
                height: 98,
                child: IgnorePointer(
                  child: Transform.scale(scale: louder, alignment: Alignment.bottomRight, child: _bubble()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _wheel(double wide) => AnimatedBuilder(
    animation: widget.clock,
    child: WheelRing(
      width: wide,
      motion: _motion,
      after: widget.clock,
      pictures: [for (final game in _games) Image(image: _onWheel(game), fit: BoxFit.contain, filterQuality: FilterQuality.medium)],
    ),
    builder: (_, child) {
      final t = widget.clock.value;
      return Opacity(
        opacity: span(t, 0, 160),
        child: Transform.scale(
          scale: .5 + .5 * Curves.easeOutBack.transform(span(t, 0, 520)),
          alignment: Alignment(0, 2 * WheelRing.hub.dy / WheelRing.size.height - 1),
          child: child,
        ),
      );
    },
  );

  Widget _salloum(Widget child) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: widget.onTap,
    child: AnimatedBuilder(
      animation: Listenable.merge([widget.clock, widget.hop]),
      child: child,
      builder: (_, child) {
        final t = widget.clock.value, up = Curves.easeOutBack.transform(span(t, HomeStage.comes, HomeStage.comes + 420)), hop = widget.hop?.value ?? 0;
        final land = swing(t, HomeStage.comes + 330, fast: 20, calm: 7) + (hop > .55 ? swing(hop * 620, 341, fast: 22, calm: 9) : 0);
        return Opacity(
          opacity: span(t, HomeStage.comes, HomeStage.comes + 90),
          child: FractionalTranslation(
            translation: Offset(0, .55 * (1 - up) - .085 * sin(pi * span(hop, 0, .55))),
            child: Transform.scale(alignment: Alignment.bottomCenter, scaleX: 1 + .025 * land, scaleY: 1 - .04 * land, child: child),
          ),
        );
      },
    ),
  );

  Widget _bubble() => AnimatedBuilder(
    animation: widget.clock,
    child: SpeechBubble(text: widget.line, maxWidth: 160),
    builder: (_, child) {
      final t = span(widget.clock.value, HomeStage.speaks, HomeStage.speaks + 420);
      return t <= 0
          ? const SizedBox()
          : Transform.scale(
              scale: Curves.easeOutBack.transform(t),
              alignment: const Alignment(.8, 1),
              child: Align(alignment: Alignment.bottomRight, child: child),
            );
    },
  );
}

/// All of him. He breathes, and he blinks.
class _Welcome extends StatelessWidget {
  const _Welcome({required this.picture, required this.motion});
  final ImageProvider picture;
  final WheelMotion motion;

  /// His picture, as it was painted.
  static const size = Size(933, 1400), aspect = 933 / 1400;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: motion,
    builder: (_, child) {
      final t = motion.clock;
      return Transform.rotate(
        angle: .008 * sin(t * 1.3),
        alignment: Alignment.bottomCenter,
        child: Transform.scale(scaleY: 1 + .007 * sin(t * 2.1), alignment: Alignment.bottomCenter, child: child),
      );
    },
    child: CustomPaint(
      foregroundPainter: _Lids(motion),
      child: Image(
        image: picture,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => const FittedBox(child: Salloum(mood: HostMood.happy)),
      ),
    ),
  );
}

/// His eyelids. In the picture they are open.
class _Lids extends CustomPainter {
  _Lids(this.motion) : super(repaint: motion);
  final WheelMotion motion;

  static const _eyes = [(Offset(462, 205.3), 32.5, 33.0), (Offset(563.7, 192.7), 23.5, 30.0)];

  /// How far they are shut. Now and then he does it twice.
  static double _shut(double t) {
    const every = 3.6;
    final n = (t / every).floor(), s = t - n * every - 1.1 * Random(n).nextDouble();
    double once(double s) => s < 0 || s > .19 ? 0 : min(1, 1.35 * sin(pi * s / .19));
    return max(once(s), n % 3 == 1 ? once(s - .28) : 0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final shut = _shut(motion.clock);
    if (shut == 0) return;
    canvas.scale(size.width / _Welcome.size.width, size.height / _Welcome.size.height);
    for (final (at, wide, high) in _eyes) {
      final eye = Rect.fromCenter(center: at, width: 2 * wide + 11, height: 2 * high + 11);
      final edge = eye.top + eye.height * (.12 + .7 * shut);
      Path lash(double down) => Path()
        ..moveTo(eye.left - 4, edge - 6)
        ..quadraticBezierTo(at.dx, edge + down, eye.right + 4, edge - 6);
      canvas
        ..save()
        ..clipPath(Path()..addOval(eye))
        ..drawPath(
          lash(20 * shut)
            ..lineTo(eye.right + 4, eye.top - 4)
            ..lineTo(eye.left - 4, eye.top - 4)
            ..close(),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF0A263), Color(0xFFFDB475)],
            ).createShader(eye),
        )
        ..drawPath(
          lash(20 * shut),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7
            ..color = const Color(0xFF1B0E14),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_Lids old) => old.motion != motion;
}
