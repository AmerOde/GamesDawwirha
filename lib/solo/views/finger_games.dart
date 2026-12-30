import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/numbers.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart';
import '../../features/rounds/fingers/finger_board.dart';
import '../../widgets/art_image.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/ink_stamp.dart';
import '../../widgets/juice.dart';
import '../../widgets/medal.dart';
import '../../widgets/pause_scope.dart';
import '../../widgets/player_avatar.dart';
import '../../widgets/slab.dart';
import '../../widgets/still_paint.dart';
import '../solo_game.dart';
import '../solo_widgets.dart';

/// The four things one finger can do against another one.
enum SoloFinger {
  quick('أسرع إصبع', '⚡', 'ارفع إصبعك أول ما تخضرّ اللوحة', Color(0xFF2B78D6)),
  ring('وين الخاتم؟', '💍', 'الخاتم تحت قبعة. لا ترمش!', Color(0xFF7B3FC4)),
  five('خمس ثواني', '⏱️', 'وقّف العدّاد على 5 بالضبط، وهو مخفي', Color(0xFF2E9A44)),
  bomb('القنبلة', '💣', 'آخر واحد يرفع قبل الانفجار يفوز', Color(0xFFCB3A3F));

  const SoloFinger(this.label, this.emoji, this.rule, this.color);
  final String label, emoji, rule;
  final Color color;

  /// Where on the board what came out is stamped: over the words, and beside
  /// what there is to see.
  Alignment get verdict => switch (this) {
    SoloFinger.quick || SoloFinger.bomb => const Alignment(0, -.52),
    SoloFinger.ring || SoloFinger.five => const Alignment(0, -.95),
  };

  String? get art => switch (this) {
    SoloFinger.quick => GameArt.lightning,
    SoloFinger.ring => GameArt.topHat,
    SoloFinger.five => GameArt.alarm,
    SoloFinger.bomb => null,
  };
}

/// What a game of the finger tells the round around it.
class FingerTable {
  const FingerTable({required this.game, required this.solo, required this.say, required this.onEnd, required this.shake});
  final SoloState game;
  final SoloController solo;

  /// Something for سلّوم to say while it goes on.
  final void Function(String words, HostMood look) say;

  /// Called once: who won, or nobody.
  final ValueChanged<Side?> onEnd;
  final void Function([double strength]) shake;
}

const _idle = SlabLook(light: Color(0xFF6D47C2), face: Color(0xFF3C2180), side: Color(0xFF1B0A40));
const _red = SlabLook(light: Color(0xFFB53257), face: Color(0xFF7A1E3A), side: Color(0xFF3F0A1B));
const _green = SlabLook(light: Color(0xFF6CF5B4), face: Color(0xFF1FB873), side: Color(0xFF0B6B40));
const _fire = SlabLook(light: Color(0xFFFFA04A), face: Color(0xFFE5532F), side: Color(0xFF7E1F0C));

/// The board, in the light of what happens on it.
class _Board extends StatelessWidget {
  const _Board({required this.look, required this.child, this.quickly = 180});
  final SlabLook look;
  final int quickly;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<SlabLook>(
    tween: SlabLookTween(end: look),
    duration: Duration(milliseconds: quickly),
    child: child,
    builder: (_, now, child) => Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        FingerBoard(look: now),
        Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 18), child: child),
      ],
    ),
  );
}

/// The two places side by side, as both stand in the scores above, and [child]
/// in the room over them.
class _FaceToFace extends StatelessWidget {
  const _FaceToFace({required this.me, required this.him, required this.child});
  final _Place me, him;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(child: Center(child: child)),
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [me, him]),
    ],
  );
}

/// Where one of the two has the finger: the place lights up while it is down.
class _Place extends StatelessWidget {
  const _Place({required this.game, required this.side, required this.down, this.out = false, this.said, this.hint = false});
  final SoloState game;
  final Side side;
  final bool down;

  /// It is over for this one, and not well.
  final bool out;

  /// What came out, written under it.
  final String? said;

  /// Nobody is here yet: asks for a finger.
  final bool hint;

  static const size = 92.0;

  @override
  Widget build(BuildContext context) {
    final p = game.playerOf(side), color = out ? const Color(0xFF6A6183) : side.color;
    Widget medal = Medal(
      size: size,
      look: SlabLook.of(color, text: Colors.white),
      core: FingerSpot.under(color),
      child: PlayerAvatar(
        emoji: p.emoji,
        avatar: side == Side.him && out ? HostMood.facepalm.asset : p.avatar,
        color: side == Side.me ? p.color : side.color,
        size: size * .66,
      ),
    );
    if (hint) medal = medal.restless((a) => a.scaleXY(begin: .96, end: 1.08, duration: 480.ms, curve: Curves.easeInOut));
    return SizedBox(
      width: 142,
      height: 121,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (down)
            Positioned(
              top: 46 - FingerSpot.light / 2,
              child: IgnorePointer(
                child: FingerSpot(color: color, child: const SizedBox.shrink()),
              ),
            ),
          Positioned(
            top: 0,
            child: AnimatedScale(scale: down ? .92 : 1, duration: const Duration(milliseconds: 90), child: medal),
          ),
          if (said case final said?)
            Positioned(
              bottom: 0,
              child: Slab(
                look: out ? SlabLook.off : SlabLook.of(side.color, text: Colors.white),
                radius: 14,
                depth: 3,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                child: Text(said, style: AppText.big.copyWith(fontSize: 20, height: 1.35, color: Colors.white)),
              ).animate(key: ValueKey(said)).scale(begin: const Offset(.4, .4), curve: Curves.easeOutBack, duration: 300.ms),
            ),
        ],
      ),
    );
  }
}

/// Big words in the middle of the board.
class _Shout extends StatelessWidget {
  const _Shout(this.words, {this.size = 40});
  final String words;
  final double size;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      words,
      style: AppText.logo.copyWith(
        fontSize: size,
        height: 1.3,
        color: AppColors.cream,
        shadows: const [Shadow(color: Color(0xC0120430), offset: Offset(0, 3), blurRadius: 5)],
      ),
    ),
  ).animate(key: ValueKey(words)).scale(begin: const Offset(.7, .7), curve: Curves.easeOutBack, duration: 260.ms).fadeIn(duration: 100.ms);
}

/// Something that takes some time and can be stopped in between.
mixin _Later<T extends StatefulWidget> on State<T> {
  final _timers = <Timer>{};
  void later(int ms, VoidCallback then) {
    late final Timer t;
    t = Timer(Duration(milliseconds: ms), () {
      _timers.remove(t);
      if (mounted) then();
    });
    _timers.add(t);
  }

  void noMore() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  @override
  void dispose() {
    noMore();
    super.dispose();
  }
}

// ⚡ ---------------------------------------------------------------------

enum _Quick { gather, armed, go, done }

/// Both fingers lie on the board. It turns green, and the first one off wins;
/// one that comes off before that loses.
class QuickFinger extends StatefulWidget {
  const QuickFinger(this.table, {super.key, required this.onMs});
  final FingerTable table;

  /// How long the player took, when it was not too early.
  final ValueChanged<int> onMs;

  @override
  State<QuickFinger> createState() => _QuickFingerState();
}

class _QuickFingerState extends State<QuickFinger> with _Later {
  _Quick _at = _Quick.gather;
  final _watch = Stopwatch();
  bool _early = false, _hisEarly = false, _hisOff = false;
  int? _mine, _his;
  int? _pointer;

  void _press(PointerDownEvent e) {
    if (_at != _Quick.gather) return;
    _pointer = e.pointer;
    Sfx.instance
      ..play(Sound.pop)
      ..medium();
    setState(() => _at = _Quick.armed);
    widget.table.say('لا ترفع… لا ترفع… 🤫', HostMood.thinking);
    final rnd = widget.table.solo.mind.rnd, wait = 1900 + rnd.nextInt(2900);
    _his = widget.table.solo.mind.reaction();
    if (_his == null) {
      later(700 + rnd.nextInt(wait - 900), () {
        setState(() {
          _hisEarly = _hisOff = true;
        });
        _end(Side.me);
      });
    }
    later(wait, () {
      if (_at != _Quick.armed) return;
      setState(() => _at = _Quick.go);
      // From when the green is there to be seen.
      SchedulerBinding.instance.addPostFrameCallback((_) => _watch.start());
      Sfx.instance
        ..play(Sound.whoosh)
        ..heavy();
      later(_his!, () => setState(() => _hisOff = true));
      later(2600, _asleep);
    });
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    if (_at == _Quick.armed) {
      setState(() => _early = true);
      widget.table.shake();
      return _end(Side.him);
    }
    if (_at != _Quick.go) return;
    final ms = _watch.elapsedMilliseconds;
    setState(() => _mine = ms);
    widget.onMs(ms);
    _end(ms == _his ? null : (ms < _his! ? Side.me : Side.him));
  }

  void _asleep() {
    if (_at == _Quick.go) _end(Side.him);
  }

  void _end(Side? winner) {
    if (_at == _Quick.done) return;
    noMore();
    setState(() {
      _at = _Quick.done;
      _hisOff = true;
    });
    // A moment to read the times.
    later(650, () => widget.table.onEnd(winner));
  }

  static String _seconds(int ms) => '${(ms / 1000).toStringAsFixed(2)} ث';

  @override
  Widget build(BuildContext context) {
    final done = _at == _Quick.done, down = _pointer != null;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _press,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: _Board(
        quickly: _at == _Quick.go ? 0 : 180,
        look: switch (_at) {
          _Quick.armed => _red,
          _Quick.go => _green,
          _Quick.done when _mine != null => _green,
          _ => _idle,
        },
        child: _FaceToFace(
          him: _Place(
            game: widget.table.game,
            side: Side.him,
            down: _at != _Quick.gather && !_hisOff,
            out: _hisEarly,
            said: _hisEarly
                ? 'رفع بدري!'
                : done && _mine != null
                ? _seconds(_his!)
                : null,
          ),
          me: _Place(
            game: widget.table.game,
            side: Side.me,
            down: down,
            out: _early,
            hint: _at == _Quick.gather,
            said: _early
                ? 'رفعت بدري!'
                : _mine != null
                ? _seconds(_mine!)
                : _at == _Quick.gather
                ? 'حطّ إصبعك'
                : null,
          ),
          child: _Shout(switch (_at) {
            _Quick.gather => 'جاهز؟',
            _Quick.armed => 'استنّى الأخضر…',
            _Quick.go => 'ارفع!',
            _Quick.done when _early => 'بدري!',
            _Quick.done when _hisEarly => 'سلّوم استعجل!',
            _Quick.done when _mine == null => 'نمت؟',
            _Quick.done => _mine! < _his! ? 'أنت أسرع!' : 'سلّوم أسرع!',
          }, size: _at == _Quick.go ? 74 : 40),
        ),
      ),
    );
  }
}

// 💍 ---------------------------------------------------------------------

/// A ring lies under one of three hats, and سلّوم moves them about.
class RingHats extends StatefulWidget {
  const RingHats(this.table, {super.key, required this.again});
  final FingerTable table;

  /// How often it was played this evening.
  final int again;

  @override
  State<RingHats> createState() => _RingHatsState();
}

enum _Hats { shown, moving, asked, done }

class _RingHatsState extends State<RingHats> with SingleTickerProviderStateMixin, PausableState, _Later {
  late final _rnd = widget.table.solo.mind.rnd;
  late final _plan = widget.table.solo.mind.shuffle(again: widget.again);
  late final AnimationController _c =
      AnimationController(
        vsync: this,
        duration: Duration(milliseconds: _plan.ms),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _moved();
      });

  /// Which place every hat is at, and the one the ring is under.
  final _place = [0, 1, 2];
  late final _ring = _rnd.nextInt(3);

  /// The two hats that change places now: the first one passes in front.
  (int, int)? _swap;
  int _left = 0;
  _Hats _at = _Hats.shown;

  /// The hats that are up.
  final _up = <int>{};
  int? _picked;

  @override
  void initState() {
    super.initState();
    _left = _plan.moves;
    later(500, () => setState(() => _up.add(_ring)));
    later(1750, () => setState(_up.clear));
    later(2350, () {
      setState(() => _at = _Hats.moving);
      widget.table.say('ركّز… ركّز… 👀', HostMood.cheeky);
      _move();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  bool get running => _c.isAnimating;
  @override
  void hold() => _c.stop();
  @override
  void release() => _c.forward();

  void _move() {
    final last = _swap,
        pairs = [
          for (var a = 0; a < 3; a++)
            for (var b = a + 1; b < 3; b++) (a, b),
        ];
    // Not the same two again, most of the time.
    final next = [
      for (final p in pairs)
        if (last == null || {p.$1, p.$2}.difference({last.$1, last.$2}).isNotEmpty || _rnd.nextInt(5) == 0) p,
    ];
    final (a, b) = next[_rnd.nextInt(next.length)];
    setState(() => _swap = _rnd.nextBool() ? (a, b) : (b, a));
    Sfx.instance.play(Sound.peg);
    _c.forward(from: 0);
  }

  void _moved() {
    final (a, b) = _swap!;
    final t = _place[a];
    _place[a] = _place[b];
    _place[b] = t;
    _left--;
    if (_left > 0) return _move();
    setState(() {
      _swap = null;
      _at = _Hats.asked;
    });
    widget.table.say('يلا… وين الخاتم؟ 😏', HostMood.cool);
  }

  void _pick(int hat) {
    if (_at != _Hats.asked) return;
    Sfx.instance
      ..play(Sound.whoosh)
      ..medium();
    setState(() {
      _picked = hat;
      _at = _Hats.done;
      _up.add(hat);
    });
    if (hat != _ring) {
      later(650, () => setState(() => _up.add(_ring)));
    }
    later(hat == _ring ? 550 : 1150, () => widget.table.onEnd(hat == _ring ? Side.me : Side.him));
  }

  static const _wide = 104.0;

  @override
  Widget build(BuildContext context) => _Board(
    look: _at == _Hats.done ? (_picked == _ring ? _green : _red) : _idle,
    child: Column(
      children: [
        const SizedBox(height: 4),
        SizedBox(
          height: 52,
          child: _Shout(switch (_at) {
            _Hats.shown => 'شوف زين…',
            _Hats.moving => 'لا ترمش!',
            _Hats.asked => 'وين الخاتم؟',
            _Hats.done => _picked == _ring ? 'لقيته!' : 'مو هنا!',
          }, size: 36),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (_, room) => AnimatedBuilder(
              animation: _c,
              builder: (_, _) {
                final t = Curves.easeInOut.transform(_c.value), at = _swap;
                double x(int place) => room.maxWidth / 2 + (place - 1) * min(room.maxWidth / 3, _wide + 16);
                final floor = room.maxHeight * .62;
                (double, double, double) where(int hat) {
                  final from = x(_place[hat]);
                  if (at == null || hat != at.$1 && hat != at.$2) return (from, 0, 1);
                  final other = hat == at.$1 ? at.$2 : at.$1, front = hat == at.$1 ? 1 : -1, arc = sin(pi * t);
                  return (from + (x(_place[other]) - from) * t, 34.0 * front * arc, 1 + .13 * front * arc);
                }

                final order = [0, 1, 2]..sort((a, b) => where(a).$2.compareTo(where(b).$2));
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final hat in order)
                      () {
                        final (cx, dy, k) = where(hat);
                        return Positioned(
                          key: ValueKey(hat),
                          left: cx - _wide / 2,
                          top: floor - _wide * .62 + dy,
                          width: _wide,
                          height: _wide,
                          child: Transform.scale(scale: k, child: _hat(hat)),
                        );
                      }(),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    ),
  );

  Widget _hat(int hat) {
    final up = _up.contains(hat);
    final picture = ArtImage(GameArt.topHat, height: _wide);
    return Semantics(
      button: true,
      enabled: _at == _Hats.asked,
      label: const ['القبعة اليسار', 'القبعة الوسطى', 'القبعة اليمين'][_place[hat]],
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _pick(hat),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // Its shadow stays on the board.
            Positioned(
              bottom: 12,
              child: Container(
                width: _wide * .92,
                height: 20,
                decoration: const BoxDecoration(color: Color(0x47000000), borderRadius: BorderRadius.all(Radius.elliptical(60, 14))),
              ),
            ),
            if (hat == _ring && (up || _at == _Hats.shown || _at == _Hats.done)) const Positioned(bottom: 14, child: _Ring()),
            AnimatedSlide(
              offset: Offset(0, up ? -.62 : 0),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              child: AnimatedRotation(
                turns: up ? -.06 : 0,
                duration: const Duration(milliseconds: 300),
                child: _at == _Hats.asked
                    ? picture.restless(
                        (a) => a.scaleXY(begin: 1, end: 1.06, duration: 420.ms, curve: Curves.easeInOut),
                        delay: (120 * hat).ms,
                      )
                    : picture,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A golden ring with a stone.
class _Ring extends StatelessWidget {
  const _Ring();
  @override
  Widget build(BuildContext context) => const StillPaint(size: Size(46, 50), painter: _RingPainter());
}

class _RingPainter extends StillPainter {
  const _RingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * .64), r = size.width * .33;
    Paint pen(double wide, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = wide
      ..color = color;
    canvas
      ..drawCircle(c, r, pen(12, Slab.ink))
      ..drawCircle(c, r, pen(7.5, const Color(0xFFE48D14)))
      ..drawCircle(c.translate(0, -.8), r, pen(4, AppColors.gold))
      ..drawArc(Rect.fromCircle(center: c, radius: r), pi * 1.05, .8, false, pen(2.4, const Color(0xFFFFF6D0)));
    final top = Offset(c.dx, c.dy - r - 4);
    Path gem(double w, double h) => Path()
      ..moveTo(top.dx - w, top.dy - h * .25)
      ..lineTo(top.dx - w * .55, top.dy - h)
      ..lineTo(top.dx + w * .55, top.dy - h)
      ..lineTo(top.dx + w, top.dy - h * .25)
      ..lineTo(top.dx, top.dy + h)
      ..close();
    canvas
      ..drawPath(gem(13, 11), pen(5, Slab.ink)..strokeJoin = StrokeJoin.round)
      ..drawPath(gem(13, 11), Paint()..color = const Color(0xFF38E1C6))
      ..drawPath(
        Path()
          ..moveTo(top.dx - 13, top.dy - 2.75)
          ..lineTo(top.dx - 7.2, top.dy - 11)
          ..lineTo(top.dx + 1, top.dy - 11)
          ..lineTo(top.dx - 4, top.dy - 2.75)
          ..close(),
        Paint()..color = const Color(0xFFD6FFF7),
      );
  }

  @override
  Object get traits => 1;
}

// ⏱️ ---------------------------------------------------------------------

/// A clock runs and hides after two seconds: whoever stops it closer to five
/// has them in the head.
class FiveSeconds extends StatefulWidget {
  const FiveSeconds(this.table, {super.key});
  final FingerTable table;

  @override
  State<FiveSeconds> createState() => _FiveSecondsState();
}

class _FiveSecondsState extends State<FiveSeconds> with SingleTickerProviderStateMixin, PausableState, _Later {
  static const _goal = SoloNumbers.stopAt * 1000, _seen = 2000, _all = _goal + 4500;
  late final AnimationController _c =
      AnimationController(
        vsync: this,
        upperBound: _all.toDouble(),
        duration: const Duration(milliseconds: _all),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _stop();
      });
  late final int _his = _goal + widget.table.solo.mind.misses();
  int? _mine;
  bool _going = false, _hisShown = false;

  @override
  void initState() {
    super.initState();
    // Made here: the first use must not be when it goes away.
    _c;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  bool get running => _c.isAnimating;
  @override
  void hold() => _c.stop();
  @override
  void release() => _c.forward();

  void _start() {
    Sfx.instance
      ..play(Sound.tick)
      ..medium();
    widget.table.say('عدّ براسك… واحد… اثنين… 🤫', HostMood.thinking);
    setState(() => _going = true);
    _c.forward();
  }

  void _stop() {
    if (_mine != null || !_going) return;
    _c.stop();
    Sfx.instance
      ..play(Sound.stamp)
      ..heavy();
    setState(() => _mine = _c.value.round());
    later(900, () {
      Sfx.instance.play(Sound.flip);
      setState(() => _hisShown = true);
      final me = (_shown(_mine!) - _goal).abs(), him = (_shown(_his) - _goal).abs();
      later(700, () => widget.table.onEnd(me == him ? null : (me < him ? Side.me : Side.him)));
    });
  }

  /// As it is written: in hundredths.
  static int _shown(int ms) => (ms / 10).round() * 10;
  static String _digits(int ms) => (ms / 1000).toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final mine = _mine;
    return _Board(
      look: _idle,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 10,
            children: [
              const _Shout('الهدف', size: 27),
              Slab(
                look: SlabLook.gold,
                radius: 15,
                depth: 3,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text('${SoloNumbers.stopAt}.00', style: AppText.big.copyWith(fontSize: 28, height: 1.3, color: AppColors.ink)),
              ),
            ],
          ),
          AnimatedBuilder(
            animation: _c,
            builder: (_, _) {
              final ms = _c.value.round(), hidden = ms > _seen && mine == null;
              return SizedBox(
                width: 232,
                height: 108,
                child: Slab(
                  look: SlabLook.night,
                  radius: 28,
                  depth: 6,
                  rim: hidden ? AppColors.orange : AppColors.turquoise,
                  child: Center(
                    child: Text(
                      hidden ? '؟.؟؟' : _digits(mine ?? ms),
                      textDirection: TextDirection.ltr,
                      style: AppText.logo.copyWith(
                        fontSize: 66,
                        height: 1.2,
                        color: hidden ? AppColors.orange : (mine == null ? const Color(0xFF7DF3CF) : AppColors.gold),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          if (mine == null)
            SizedBox(
              width: 210,
              child: !_going
                  ? BigButton(key: const ValueKey('start'), label: 'ابدأ', icon: Icons.play_arrow_rounded, onPressed: _start)
                  : BigButton(
                      key: const ValueKey('stop'),
                      label: 'وقّف!',
                      color: AppColors.coral,
                      textColor: Colors.white,
                      icon: Icons.pan_tool_rounded,
                      onPressed: _stop,
                    ),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [_Stopped(widget.table.game, Side.me, _shown(mine)), _Stopped(widget.table.game, Side.him, _hisShown ? _shown(_his) : null)],
            ),
        ],
      ),
    );
  }
}

/// Where one of the two stopped it.
class _Stopped extends StatelessWidget {
  const _Stopped(this.game, this.side, this.at);
  final SoloState game;
  final Side side;

  /// Null until it is shown.
  final int? at;

  @override
  Widget build(BuildContext context) {
    final at = this.at;
    return Slab(
      look: side.look,
      radius: 22,
      depth: 5,
      padding: const EdgeInsetsDirectional.fromSTEB(5, 5, 10, 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          SideFace(game, side, size: 46),
          SizedBox(
            width: 66,
            height: 46,
            child: FittedBox(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    at == null ? '؟' : _FiveSecondsState._digits(at),
                    style: AppText.big.copyWith(fontSize: 27, height: 1.2, color: Colors.white),
                  ).animate(key: ValueKey(at)).scale(begin: const Offset(1.5, 1.5), curve: Curves.easeOutBack, duration: 320.ms),
                  Text(
                    at == null ? '' : 'فرق ${_FiveSecondsState._digits((at - _FiveSecondsState._goal).abs())}',
                    maxLines: 1,
                    style: AppText.small.copyWith(fontSize: 13, height: 1.3, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// 💣 ---------------------------------------------------------------------

/// Both hold on to a bomb that nobody knows the time of. Whoever lets go last
/// before it goes off wins.
class HoldBomb extends StatefulWidget {
  const HoldBomb(this.table, {super.key});
  final FingerTable table;

  @override
  State<HoldBomb> createState() => _HoldBombState();
}

enum _Bomb { gather, lit, boom, done }

class _HoldBombState extends State<HoldBomb> with SingleTickerProviderStateMixin, PausableState, _Later {
  late final int _fuse = 4500 + widget.table.solo.mind.rnd.nextInt(5500);
  late final int _holds = (widget.table.solo.mind.holds() * 1000).round();
  late final AnimationController _c = AnimationController(
    vsync: this,
    upperBound: _fuse.toDouble(),
    duration: Duration(milliseconds: _fuse),
  )..addListener(_burn);

  _Bomb _at = _Bomb.gather;
  int? _pointer;

  /// When each let go, or null while they hold on.
  int? _mine, _his;
  int _nextTick = 0;

  @override
  void initState() {
    super.initState();
    _c;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  bool get running => _c.isAnimating;
  @override
  void hold() => _c.stop();
  @override
  void release() => _burnOn();

  void _press(PointerDownEvent e) {
    if (_at != _Bomb.gather) return;
    _pointer = e.pointer;
    Sfx.instance
      ..play(Sound.pop)
      ..medium();
    setState(() => _at = _Bomb.lit);
    widget.table.say('ولّعت! 💣 مين يخاف أول؟', HostMood.cheeky);
    _burnOn();
  }

  /// When nothing is left to do but to see how he fares, it goes quicker.
  void _burnOn() => _c.animateTo(_fuse.toDouble(), duration: Duration(milliseconds: ((_fuse - _c.value) / (_mine == null ? 1 : 2.4)).round()));

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    if (_at != _Bomb.lit) return;
    Sfx.instance
      ..play(Sound.whoosh)
      ..medium();
    setState(() => _mine = _c.value.round());
    if (_his != null) return _end(Side.me);
    widget.table.say('هربت؟ 😂 أنا لسّا ماسك…', HostMood.laughing);
    _burnOn();
  }

  void _burn() {
    final ms = _c.value.round();
    if (_at != _Bomb.lit) return;
    if (ms >= _nextTick) {
      Sfx.instance.play(ms > _fuse * .7 ? Sound.tickUrgent : Sound.tick);
      _nextTick = ms + max(150, 640 - ms ~/ 15);
    }
    if (ms >= _fuse) return _boom();
    if (_his == null && ms >= _holds) {
      Sfx.instance.play(Sound.whoosh);
      setState(() => _his = ms);
      if (_mine != null) return _end(Side.him);
      widget.table.say('خلاص خلاص! 😱 ارفع يا مجنون!', HostMood.shocked);
    }
  }

  void _boom() {
    Sfx.instance
      ..play(Sound.thunder)
      ..heavy();
    widget.table.shake(1.6);
    setState(() => _at = _Bomb.boom);
    // Whoever let go was not there any more.
    final winner = switch ((_mine, _his)) {
      (null, null) => null,
      (null, _) => Side.him,
      _ => Side.me,
    };
    later(900, () => widget.table.onEnd(winner));
  }

  void _end(Side winner) {
    _c.stop();
    setState(() => _at = _Bomb.done);
    later(600, () => widget.table.onEnd(winner));
  }

  static String _held(int ms) => 'صمد ${(ms / 1000).toStringAsFixed(1)} ث';

  @override
  Widget build(BuildContext context) {
    final boom = _at == _Bomb.boom;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _press,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          final hot = _at == _Bomb.gather ? 0.0 : _c.value / 10000;
          return _Board(
            quickly: boom ? 0 : 120,
            look: boom ? _fire : SlabLook.lerp(_idle, _red, min(1, hot * 1.2)),
            child: _FaceToFace(
              him: _Place(
                game: widget.table.game,
                side: Side.him,
                down: _at == _Bomb.lit && _his == null,
                out: boom && _his == null,
                said: boom && _his == null
                    ? 'انحرق!'
                    : _his == null
                    ? null
                    : _held(_his!),
              ),
              me: _Place(
                game: widget.table.game,
                side: Side.me,
                down: _pointer != null && _at == _Bomb.lit,
                hint: _at == _Bomb.gather,
                out: boom && _mine == null,
                said: boom && _mine == null
                    ? 'انحرقت!'
                    : _mine == null
                    ? (_at == _Bomb.gather ? 'حطّ إصبعك' : null)
                    : _held(_mine!).replaceFirst('صمد', 'صمدت'),
              ),
              child: boom
                  ? Transform.rotate(
                      angle: -.09,
                      child: const InkStamp('بوووم!', size: 50),
                    ).animate().scale(begin: const Offset(.2, .2), curve: Curves.elasticOut, duration: 800.ms)
                  : Transform.scale(
                      scale: 1 + .12 * hot + .05 * sin(_c.value / max(24, 90 - 60 * hot)) * (hot > 0 ? 1 : 0),
                      child: Transform.rotate(
                        angle: .06 * hot * sin(_c.value / 21),
                        child: SizedBox.square(
                          dimension: 150,
                          child: FittedBox(
                            child: _BombPicture(burnt: min(1, hot * 1.05), lit: _at == _Bomb.lit),
                          ),
                        ),
                      ),
                    ),
            ),
          );
        },
      ),
    );
  }
}

/// A round bomb whose fuse burns down: [burnt] is how much of it is gone.
class _BombPicture extends StatelessWidget {
  const _BombPicture({required this.burnt, required this.lit});
  final double burnt;
  final bool lit;

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size(112, 112), painter: _BombPainter((burnt * 40).round() / 40, lit));
}

class _BombPainter extends CustomPainter {
  const _BombPainter(this.burnt, this.lit);
  final double burnt;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width * .46, size.height * .62), r = size.width * .345;
    final box = Rect.fromCircle(center: c, radius: r);
    canvas
      ..drawOval(Rect.fromCenter(center: c.translate(0, r + 3), width: r * 1.7, height: 14), Paint()..color = const Color(0x4D000000))
      ..drawCircle(c, r + 4, Paint()..color = Slab.ink);
    // The neck, and the fuse out of it.
    canvas
      ..save()
      ..translate(c.dx + r * .62, c.dy - r * .74)
      ..rotate(.72);
    canvas
      ..drawRRect(RRect.fromLTRBR(-14, -14, 14, 9, const Radius.circular(5)), Paint()..color = Slab.ink)
      ..drawRRect(RRect.fromLTRBR(-10.5, -10.5, 10.5, 7, const Radius.circular(3)), Paint()..color = const Color(0xFF6B5A8E))
      ..drawRRect(RRect.fromLTRBR(-10.5, -10.5, -3, 7, const Radius.circular(3)), Paint()..color = const Color(0xFF9685BC))
      ..restore();
    final start = c + Offset(r * .8, -r * .95);
    final fuse = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(start.dx + 10, start.dy - 20, start.dx + 22, start.dy - 6, start.dx + 25, start.dy - 26);
    final way = fuse.computeMetrics().first, left = way.extractPath(0, way.length * (1 - burnt * .92));
    Paint pen(double wide, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = wide
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas
      ..drawPath(left, pen(9, Slab.ink))
      ..drawPath(left, pen(4.5, const Color(0xFFE9C98C)))
      ..drawCircle(
        c,
        r,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-.38, -.45),
            radius: 1.05,
            colors: [Color(0xFF7A6BA0), Color(0xFF35284F), Color(0xFF160B28)],
            stops: [0, .42, 1],
          ).createShader(box),
      )
      ..drawOval(Rect.fromCenter(center: c.translate(-r * .38, -r * .46), width: r * .5, height: r * .3), Paint()..color = const Color(0x8CFFFFFF));
    if (!lit) return;
    final tip = way.getTangentForOffset(way.length * (1 - burnt * .92))!.position;
    canvas.drawCircle(
      tip,
      19,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFE36A), Color(0x80FF8A1F), Color(0x00FF5A1F)],
        ).createShader(Rect.fromCircle(center: tip, radius: 19)),
    );
    final star = Path();
    for (var i = 0; i < 16; i++) {
      final p = tip + Offset.fromDirection(i * pi / 8 + burnt * 9, i.isEven ? 12 : 5);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    canvas
      ..drawPath(star..close(), Paint()..color = const Color(0xFFFFB02E))
      ..drawCircle(tip, 5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_BombPainter old) => old.burnt != burnt || old.lit != lit;
}
