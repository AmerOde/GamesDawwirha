import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../../../game/models.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/big_button.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/juice.dart';
import '../../../widgets/pause_scope.dart';
import '../../../widgets/player_avatar.dart';
import '../../../widgets/stage_lights.dart';
import '../../host/salloum.dart';
import '../round_widgets.dart';
import 'vote_chest.dart';
import 'who_count.dart';

/// The big moment of مين فينا, on [GameScene.stage]. The box with the votes
/// waits until someone dares to open it. Then the lights go out, searchlights
/// pass over the faces, and the votes fly out one by one, each to its face.
/// The last one hangs in the air, spins away and comes back as [page].
class WhoShow extends StatefulWidget {
  const WhoShow({
    super.key,
    required this.question,
    required this.players,
    required this.line,
    required this.onOpen,
    required this.page,
    required this.inset,
    this.counts,
    this.quick = false,
  });

  final String question;
  final List<Player> players;

  /// What سلّوم says while the box waits.
  final String line;

  /// The button was pressed: [counts] has to come now.
  final VoidCallback onOpen;

  /// Votes per player id. Null while the box is shut.
  final Map<int, int>? counts;
  final WidgetBuilder page;

  /// What is between the edges of the screen and this, on every side but the top.
  final EdgeInsets inset;

  /// See [CountPlan.quick].
  final bool quick;

  @override
  State<WhoShow> createState() => _WhoShowState();
}

/// How far [t] is on its way from [a] to [b]: 0 to 1.
double _span(double t, num a, num b, [Curve curve = Curves.linear]) => curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

/// The swing of something that got a blow at [at], and calms down.
double _swing(double t, num at, {double fast = 27, double calm = 8.5}) {
  final s = (t - at) / 1000;
  return s < 0 || s > .9 ? 0 : exp(-calm * s) * cos(fast * s);
}

class _WhoShowState extends State<WhoShow> with TickerProviderStateMixin, PausableState {
  /// The box can't keep still while it waits.
  late final _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  late final _c = AnimationController(vsync: this)
    ..addListener(_sound)
    ..addStatusListener((s) => s.isCompleted ? setState(() => _over = true) : null);

  CountPlan? _plan;
  bool _over = false;

  /// What is heard and felt, and when. [_heard] of them were.
  var _cues = <(int, VoidCallback)>[];
  int _heard = 0;

  double get _t => _c.value * (_plan?.end ?? 0);

  @override
  void didUpdateWidget(WhoShow old) {
    super.didUpdateWidget(old);
    if (widget.counts != null && _plan == null) _open(widget.counts!);
  }

  void _open(Map<int, int> counts) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _over = true;
      return;
    }
    final plan = _plan = CountPlan.draw(counts, Random(), quick: widget.quick), sfx = Sfx.instance;
    _cues = [
      (0, () => sfx.play(Sound.whoosh)),
      (
        CountPlan.down,
        () => sfx
          ..play(Sound.slam)
          ..heavy(),
      ),
      for (final late in const [0, CountPlan.secondLight])
        (
          CountPlan.search + late,
          () => sfx
            ..play(Sound.spot)
            ..light(),
        ),
      for (var i = 0; i < plan.open; i++) ...[
        (plan.out(i), () => sfx.play(Sound.paper)),
        (
          plan.hit(i),
          () => sfx
            ..play(Sound.pop)
            ..medium(),
        ),
      ],
      for (final late in const [120, 640])
        (
          plan.last + late,
          () => sfx
            ..play(Sound.heart)
            ..heavy(),
        ),
      // The boom at the end of the roll is where the vote spins away.
      (plan.spin - 1260, () => sfx.play(Sound.drumroll)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    _idle.stop();
    _c
      ..duration = Duration(milliseconds: plan.end)
      ..forward();
  }

  void _sound() {
    while (_heard < _cues.length && _cues[_heard].$1 <= _t) {
      _cues[_heard++].$2();
    }
  }

  /// Straight to the last vote, for whoever has seen the show.
  void _hurry() {
    final plan = _plan;
    if (plan == null || !plan.quick || !_c.isAnimating || _t < CountPlan.search || _t >= plan.last) return;
    _heard = _cues.indexWhere((c) => c.$1 >= plan.last);
    _c.forward(from: plan.last / plan.end);
  }

  @override
  bool get running => _c.isAnimating;
  @override
  void hold() {
    _c.stop();
    Sfx.instance.stop(Sound.drumroll);
  }

  @override
  void release() => _c.forward();

  @override
  void dispose() {
    _idle.dispose();
    _c.dispose();
    Sfx.instance.stop(Sound.drumroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_over) return widget.page(context);
    return LayoutBuilder(
      builder: (context, c) {
        final set = _Set(MediaQuery.sizeOf(context), widget.inset, c.biggest, widget.players, _plan);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _hurry,
          child: AnimatedBuilder(
            animation: _c,
            // The floor shakes when the box lands.
            builder: (_, child) => Transform.translate(offset: Offset(0, 7 * _swing(_t, CountPlan.down, fast: 48)), child: child),
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: CustomPaint(painter: _DarkPainter(set, _c))),
                if (_plan == null)
                  Positioned.fromRect(
                    rect: Rect.fromCircle(center: set.waiting - Offset(0, set.chestSize.height * .62), radius: 190),
                    child: const SunRays(size: 380),
                  ),
                if (_plan case final plan?)
                  for (final (i, p) in widget.players.indexed) _Suspect(set: set, plan: plan, index: i, player: p, time: _c),
                _chest(set),
                _question(),
                Positioned.fill(
                  child: IgnorePointer(child: CustomPaint(painter: _VotesPainter(set, _c))),
                ),
                if (_plan case final plan?) ..._captions(set, plan),
                ..._waiting(set),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _chest(_Set set) => Positioned(
    left: set.foot.dx - set.chestSize.width / 2,
    top: 0,
    child: AnimatedBuilder(
      animation: Listenable.merge([_c, _idle]),
      builder: (_, _) {
        final (:foot, :scale, :open, :squash, :lean) = set.chest(_t, _idle.value);
        final plan = _plan, up = plan == null ? 0.0 : _t - plan.last;
        return Transform.translate(
          offset: Offset(0, foot.dy - set.chestSize.height),
          child: Transform.scale(
            scale: scale,
            alignment: Alignment.bottomCenter,
            child: VoteChest(
              width: set.chestSize.width,
              open: open,
              squash: squash,
              lean: lean,
              // The last one comes out slowly: first behind the front of the box.
              inside: up > 0 && up < _Set.rising
                  ? CustomPaint(painter: _LastVote(set.lastVote(_t) - foot + Offset(set.chestSize.width / 2, set.chestSize.height), set.ballot))
                  : null,
            ),
          ),
        );
      },
    ),
  );

  Widget _question() => Positioned(
    left: 0,
    right: 0,
    top: 10,
    height: _Set.plate,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.nightTop.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold.withValues(alpha: .55), width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Center(child: FitText(widget.question, style: AppText.body.copyWith(fontSize: 19, height: 1.3))),
      ),
    ),
  );

  List<Widget> _captions(_Set set, CountPlan plan) => [
    Positioned(
      left: -10,
      right: -10,
      top: set.hover.dy + set.ballot * .95,
      child: AnimatedBuilder(
        animation: _c,
        child: Text(
          'باقي صوت واحد...',
          textAlign: TextAlign.center,
          style: AppText.logo.copyWith(
            fontSize: 40,
            color: AppColors.gold,
            shadows: const [
              Shadow(color: Colors.black, blurRadius: 14),
              Shadow(color: Colors.black, offset: Offset(0, 3), blurRadius: 2),
            ],
          ),
        ),
        builder: (_, child) {
          final t = _t, come = _span(t, plan.last + 260, plan.last + 560), beat = _beat(t - plan.last);
          return Opacity(
            opacity: come * (1 - _span(t, plan.spin, plan.spin + 140)),
            child: Transform.scale(scale: .8 + .2 * Curves.easeOutBack.transform(come) + .07 * beat, child: child),
          );
        },
      ),
    ),
    if (plan.quick)
      Positioned(
        left: 0,
        right: 0,
        bottom: 14,
        child: AnimatedBuilder(
          animation: _c,
          child: Text('مستعجلين؟ المسوا الشاشة', textAlign: TextAlign.center, style: AppText.small),
          builder: (_, child) =>
              Opacity(opacity: .85 * _span(_t, CountPlan.search, CountPlan.search + 300) * (1 - _span(_t, plan.last - 200, plan.last)), child: child),
        ),
      ),
  ];

  /// The words and the button around the box while it is shut. They leave when
  /// the lights go out.
  List<Widget> _waiting(_Set set) {
    Widget leaving(Widget child) => AnimatedBuilder(
      animation: _c,
      child: child,
      builder: (_, child) {
        final gone = _span(_t, 0, 240, Curves.easeIn);
        return Transform.translate(
          offset: Offset(0, 50 * gone),
          child: Opacity(opacity: 1 - gone, child: child),
        );
      },
    );
    return [
      Positioned(
        left: 0,
        right: 0,
        top: set.waiting.dy + 14,
        child: leaving(
          Column(
            children: [
              FittedBox(
                child: Text('كل الأصوات وصلت!', style: AppText.logo.copyWith(fontSize: 46, color: AppColors.gold)),
              ),
              const Text('حطّوا الجوال بالنص… وخلونا نشوف', style: AppText.body, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 18,
        child: IgnorePointer(
          ignoring: _plan != null,
          child: leaving(
            Column(
              children: [
                HostRow(mood: HostMood.shocked, line: widget.line),
                const SizedBox(height: 12),
                BigButton(label: 'اكشف الفضيحة 🥁', color: AppColors.coral, shine: true, onPressed: widget.onOpen),
              ],
            ),
          ),
        ),
      ),
    ];
  }
}

/// The two beats of a heart, twice, [t] milliseconds after the last vote came up.
double _beat(double t) {
  double one(double at) => t > at && t < at + 170 ? sin((t - at) / 170 * pi) : 0;
  return one(120) + .7 * one(330) + one(640) + .7 * one(850);
}

/// Where everything on the stage is, at any moment. All places are in the
/// coordinates of the show, but the stage around it is painted behind the
/// whole screen.
class _Set {
  _Set(this.screen, this.inset, this.size, this.players, this.plan) {
    final n = players.length, room = Rect.fromLTRB(0, plate + 26, size.width, foot.dy - chestSize.height - 14);
    // The faces stand in the rows that let them be biggest.
    var rows = 1;
    for (var r = 1; r <= 3; r++) {
      final across = (n / r).ceil();
      final fits = min(120.0, min((room.width - _gap * (across - 1)) / across, (room.height - 12 * (r - 1)) / r - name));
      if (fits > face + 2) {
        face = fits;
        rows = r;
      }
    }
    final high = face + name, top = room.center.dy - (rows * high + (rows - 1) * 12) / 2;
    for (var r = 0, first = 0; r < rows; r++) {
      final across = (n - first + rows - r - 1) ~/ (rows - r), wide = across * face + (across - 1) * _gap;
      for (var i = 0; i < across; i++) {
        final x = room.center.dx - wide / 2 + face / 2 + i * (face + _gap), out = (x - room.center.dx) / room.width * 2;
        // In Arabic the first one is on the right.
        faces.add(Offset(room.width - x, top + r * (high + 12) + face / 2 + 9 * out * out));
      }
      first += across;
    }
    hover = Offset(size.width / 2, room.top + room.height * .42);
    if (plan case final plan?) _light(plan);
  }

  final Size screen;
  final EdgeInsets inset;
  final Size size;
  final List<Player> players;
  final CountPlan? plan;

  /// How high the question at the top is, and a name under its face.
  static const plate = 62.0, name = 30.0;
  static const _gap = 14.0;

  /// How long the last vote takes to come up.
  static const rising = 700;

  late final _origin = Offset(inset.left, screen.height - inset.bottom - size.height);
  Offset _onStage(double x, double y) => GameScene.stage.on(screen, x, y) - _origin;

  /// The whole glass, and a bit more for when it shakes.
  late final glass = (Offset.zero & screen).shift(-_origin).inflate(60);

  late final chestSize = () {
    final w = min(size.width * .47, 190.0);
    return Size(w, VoteChest.heightFor(w));
  }();

  /// Where the box stands on the podium, and where it waits before that.
  late final foot = Offset(size.width / 2, _onStage(.5, .805).dy);
  late final waiting = Offset(size.width / 2, min(size.height * .49, size.height - 352));

  final faces = <Offset>[];
  double face = 0;
  late final Offset hover;
  double get ballot => 84;

  late final mouth = foot - Offset(0, chestSize.height) + Offset(0, VoteChest.mouth(chestSize.width).dy);

  Offset _faceOf(int id) => faces[players.indexWhere((p) => p.id == id)];

  // The lights ----------------------------------------------------------
  final _ways = <List<(num, num, Offset)>>[[], []];

  void _light(CountPlan plan) {
    final tour = List.of(faces)..shuffle(Random(plan.luck)), steps = ((plan.counting - CountPlan.search) / 340).round();
    for (final (b, way) in _ways.indexed) {
      for (var i = 0; i < steps; i++) {
        final from = CountPlan.search + 340 * i;
        way.add((from, from + 380, tour[(2 * i + b) % tour.length]));
      }
      for (var i = 0; i < plan.open; i++) {
        final ahead = plan.ahead(i);
        way.add((plan.hit(i) - 150, plan.hit(i) + 190, _faceOf(ahead[b % ahead.length])));
      }
      way.add((plan.last, plan.last + 480, hover));
    }
  }

  List<Beam> beams(double t) {
    final plan = this.plan;
    if (plan == null || t < CountPlan.search) return const [];
    return [
      for (final (b, way) in _ways.indexed)
        () {
          var at = Offset(size.width * (b == 0 ? .1 : .9), foot.dy);
          for (final (from, to, place) in way) {
            if (t <= from) break;
            at = Offset.lerp(at, place, _span(t, from, to, Curves.easeInOutSine))!;
          }
          final since = t - CountPlan.search - b * CountPlan.secondLight;
          // It flickers once when it goes on.
          final on = since < 0 || (since > 55 && since < 115) ? 0.0 : 1.0;
          return Beam(
            Offset(b == 0 ? glass.left + 30 : glass.right - 30, glass.top + 20),
            at,
            radius: face * .5 + 22,
            power: on * (1 - _span(t, plan.spin, plan.spin + 160)),
          );
        }(),
    ];
  }

  /// How dark it is around the lights.
  double dark(double t) {
    final plan = this.plan;
    if (plan == null) return 0;
    return .78 * _span(t, 90, CountPlan.down) -
        .12 * _span(t, plan.counting - 200, plan.counting + 200) +
        .20 * _span(t, plan.last, plan.last + 400) -
        .05 * _beat(t - plan.last);
  }

  // The box -------------------------------------------------------------
  ({Offset foot, double scale, double open, double squash, double lean}) chest(double t, double idle) {
    const big = 1.22;
    final plan = this.plan;
    if (plan == null) {
      // A hop, and then something in there wants to get out.
      final hop = _span(idle, .02, .16), rattle = sin(_span(idle, .42, .72) * pi);
      return (
        foot: waiting - Offset(0, 20 * sin(hop * pi)),
        scale: big,
        open: .16 * rattle * (.5 + .5 * sin(idle * 150)).abs(),
        squash: .09 * _swing(idle * 2400, .16 * 2400) - .04 * sin(hop * pi),
        lean: .035 * rattle * sin(idle * 120),
      );
    }
    final fall = _span(t, 110, CountPlan.down);
    var open = 0.0, squash = .13 * sin(_span(t, 0, 130) * pi) + .26 * _swing(t, CountPlan.down);
    for (var i = 0; i < plan.open; i++) {
      final out = plan.out(i);
      open = max(open, .8 * _span(t, out - 90, out) * (1 - _span(t, out + 90, out + 270, Curves.easeIn)));
      squash += .16 * _swing(t, out);
    }
    final last = _span(t, plan.last - 60, plan.last + 380, Curves.easeOutBack);
    return (
      foot: Offset.lerp(waiting, foot, fall * fall)! - Offset(0, 40 * sin(fall * pi)),
      scale: big + (1 - big) * fall,
      open: max(open, last * (.92 + .05 * sin(t / 38))),
      squash: squash,
      lean: .03 * _swing(t, CountPlan.down, fast: 34) + .010 * last * sin(t / 21),
    );
  }

  // The last vote -------------------------------------------------------
  Offset lastVote(double t) {
    final since = t - plan!.last, up = _span(since, 0, rising, Curves.easeOutCubic);
    // It hangs there and trembles, more and more.
    final fear = _span(since, rising, 1900) * 2.6;
    return Offset.lerp(mouth + const Offset(0, 26), hover, up)! + Offset(fear * sin(t / 13), 5 * sin(since / 210) * up + fear * cos(t / 17));
  }
}

/// The dark, the lights in it, and the dust under the box.
class _DarkPainter extends CustomPainter {
  _DarkPainter(this.set, this.time) : super(repaint: time);
  final _Set set;
  final Animation<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final plan = set.plan;
    if (plan == null) return;
    final t = time.value * plan.end;
    canvas.drawRect(set.glass, Paint()..color = const Color(0xFF07041A).withValues(alpha: set.dark(t).clamp(0, 1)));
    // The podium keeps a light of its own, under the box.
    final pool = Rect.fromCenter(center: set.foot, width: set.chestSize.width * 2.1, height: set.chestSize.width * .72);
    canvas.drawOval(
      pool,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            AppColors.gold.withValues(alpha: .5 * _span(t, CountPlan.down, CountPlan.down + 200)),
            AppColors.gold.withValues(alpha: 0),
          ],
        ).createShader(pool),
    );
    for (final b in set.beams(t)) {
      b.paint(canvas);
    }
    final dust = _span(t, CountPlan.down, CountPlan.down + 620);
    if (dust > 0 && dust < 1) {
      final r = Random(3), puff = Paint();
      for (var i = 0; i < 18; i++) {
        final side = i.isEven ? 1 : -1, far = .35 + r.nextDouble() * .75, big = 7 + r.nextDouble() * 12;
        final go = Curves.easeOutCubic.transform(dust);
        canvas.drawCircle(
          set.foot + Offset(side * set.chestSize.width * (.38 + far * .75 * go), -6 - r.nextDouble() * 34 * go),
          big * (.5 + go),
          puff..color = AppColors.sand.withValues(alpha: .36 * (1 - dust)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DarkPainter old) => old.set != set;
}

/// A face in the dark, with the votes it has got so far.
class _Suspect extends StatelessWidget {
  const _Suspect({required this.set, required this.plan, required this.index, required this.player, required this.time});
  final _Set set;
  final CountPlan plan;
  final int index;
  final Player player;
  final Animation<double> time;

  @override
  Widget build(BuildContext context) {
    final at = set.faces[index], face = set.face;
    final portrait = PlayerAvatar(emoji: player.emoji, avatar: player.avatar, color: player.color, size: face);
    final name = Text(
      player.name,
      style: AppText.big.copyWith(
        fontSize: 21,
        height: 1.25,
        shadows: const [
          Shadow(color: Colors.black, blurRadius: 6),
          Shadow(color: Colors.black, offset: Offset(0, 1.5)),
        ],
      ),
    );
    return Positioned(
      left: at.dx - face / 2 - 7,
      top: at.dy - face / 2,
      width: face + 14,
      height: face + _Set.name,
      child: AnimatedBuilder(
        animation: time,
        builder: (_, _) {
          final t = time.value * plan.end;
          final come = _span(t, 230 + index * 55, 640 + index * 55);
          if (come == 0) return const SizedBox.shrink();
          final votes = plan.votes(player.id, t);
          var hit = 0.0, blow = 0.0;
          for (var i = 0; i < plan.open; i++) {
            if (plan.order[i] != player.id) continue;
            blow += _swing(t, plan.hit(i), fast: 22, calm: 7);
            if (t >= plan.hit(i)) hit = max(hit, 1 - _span(t, plan.hit(i), plan.hit(i) + 420));
          }
          final most = plan.order.map((id) => plan.votes(id, t)).reduce(max), ahead = votes > 1 && votes == most;
          final after = _span(t, plan.last, plan.last + 350);
          var light = hit;
          for (final b in set.beams(t)) {
            light = max(light, b.on(at));
          }
          final bright = .24 * (1 - .55 * after) + .76 * light.clamp(0.0, 1.0);
          final size = Curves.easeOutBack.transform(come) * (1 + .035 * min(votes, 4) + .16 * blow);
          return Transform.translate(
            // Nervous as soon as the light is on them.
            offset: Offset(1.3 * light * sin(t / 26 + index), 26 * (1 - come)),
            child: Transform.scale(
              scale: size,
              child: Column(
                children: [
                  SizedBox.square(
                    dimension: face,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        if (ahead)
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.gold.withValues(alpha: .75 * bright),
                                    blurRadius: face * .26,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        portrait,
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF0A0620).withValues(alpha: .86 * (1 - bright)),
                              border: ahead ? Border.all(color: Color.lerp(const Color(0xFF6B4E12), AppColors.gold, bright)!, width: 5) : null,
                            ),
                          ),
                        ),
                        if (votes > 0)
                          PositionedDirectional(
                            top: -6,
                            end: -8,
                            child: _Votes(votes, size: max(30, face * .34), pop: blow, bright: .55 + .45 * bright),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Opacity(
                      opacity: (.38 + .62 * bright).clamp(0, 1),
                      child: FittedBox(fit: BoxFit.scaleDown, child: name),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// How many votes a face has got: a gold coin that jumps with every new one.
class _Votes extends StatelessWidget {
  const _Votes(this.votes, {required this.size, required this.pop, required this.bright});
  final int votes;
  final double size;
  final double pop;
  final double bright;

  @override
  Widget build(BuildContext context) => Transform.scale(
    scale: 1 + .5 * pop,
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(AppColors.ink, const Color(0xFFFFE28A), bright)!, Color.lerp(AppColors.ink, const Color(0xFFFFB020), bright)!],
        ),
        border: Border.all(color: AppColors.ink, width: 2.5),
      ),
      child: Text(
        '$votes',
        style: AppText.big.copyWith(fontSize: size * .62, height: 1.15, color: AppColors.ink),
      ),
    ),
  );
}

/// The votes in the air, the sparks where they land, and at the end the dark
/// that swallows it all but the last one.
class _VotesPainter extends CustomPainter {
  _VotesPainter(this.set, this.time) : super(repaint: time);
  final _Set set;
  final Animation<double> time;

  /// Up first, and then over to its face.
  Offset _way(Offset to, double p) {
    final a = set.mouth, b = Offset(a.dx + (to.dx - a.dx) * .12, a.dy + (to.dy - a.dy) * 1.12), q = 1 - p;
    return a * (q * q) + b * (2 * q * p) + to * (p * p);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final plan = set.plan;
    if (plan == null) return;
    final t = time.value * plan.end, wide = max(34.0, set.face * .46);
    for (var i = 0; i < plan.open; i++) {
      final to = set._faceOf(plan.order[i]), p = (t - plan.out(i)) / CountPlan.flight;
      if (p > 0 && p < 1) {
        double eased(double p) => 1 - pow(1 - p.clamp(0.0, 1.0), 1.5).toDouble();
        for (var k = 7; k > 0; k--) {
          final back = p - k * .035;
          if (back <= 0) continue;
          canvas.drawCircle(_way(to, eased(back)), wide * .19 * (1 - k / 9), Paint()..color = AppColors.gold.withValues(alpha: .5 * (1 - k / 8)));
        }
        final size = (.35 + .65 * _span(p, 0, .2)) * (1 - .35 * _span(p, .75, 1));
        paintBallot(canvas, _way(to, eased(p)), wide * size, turn: (i.isEven ? 1 : -1) * p * 2.6, flip: p * 2 * pi, glow: .5);
      }
      final land = _span(t, plan.hit(i), plan.hit(i) + 460);
      if (land > 0 && land < 1) {
        final go = Curves.easeOutCubic.transform(land), r = set.face * .5;
        canvas.drawCircle(
          to,
          r * (1 + .55 * go),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7 * (1 - land)
            ..color = const Color(0xFFFFE9B8).withValues(alpha: .9 * (1 - land)),
        );
        final spark = Paint()..color = AppColors.gold.withValues(alpha: 1 - land);
        for (var k = 0; k < 10; k++) {
          final a = k * pi / 5 + i;
          canvas.drawCircle(to + Offset(cos(a), sin(a) + .25 * go) * r * (1 + .8 * go), 4.4 * (1 - land) + .6, spark);
        }
      }
    }
    if (t < plan.last + _Set.rising) return;
    canvas.drawRect(set.glass, Paint()..color = Colors.black.withValues(alpha: _span(t, plan.spin, plan.spin + 240)));
    final away = _span(t, plan.spin, plan.end, Curves.easeIn);
    paintBallot(
      canvas,
      set.lastVote(t),
      set.ballot * (1 + .12 * _beat(t - plan.last) + .25 * sin(_span(t, plan.spin, plan.spin + 130) * pi / 2)) * (1 - .9 * away),
      turn: -.10 + away * 5 * pi,
      glow: 1 - .3 * away,
    );
  }

  @override
  bool shouldRepaint(_VotesPainter old) => old.set != set;
}

class _LastVote extends CustomPainter {
  const _LastVote(this.at, this.width);
  final Offset at;
  final double width;

  @override
  void paint(Canvas canvas, Size size) => paintBallot(canvas, at, width, turn: -.10, glow: 1);

  @override
  bool shouldRepaint(_LastVote old) => old.at != at;
}
