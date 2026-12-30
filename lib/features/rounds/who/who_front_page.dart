import 'dart:async';
import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/numbers.dart';
import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../../../game/game_controller.dart';
import '../../../game/models.dart';
import '../../../widgets/art_image.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/ink_stamp.dart';
import '../../../widgets/juice.dart';
import '../../../widgets/player_avatar.dart';
import '../../../widgets/stage_lights.dart';
import '../../../widgets/still_paint.dart';
import '../../host/host_lines.dart';
import '../../host/salloum.dart';
import '../round_widgets.dart';
import 'who_lines.dart';

/// The result of a vote, on the front page of «أخبار القعدة»: it spins closer,
/// lands with a bang, and the cameras go off.
class WhoFrontPage extends StatefulWidget {
  const WhoFrontPage({super.key, required this.question, required this.result, required this.game, required this.last, required this.onNext});

  final String question;
  final VoteResult result;
  final GameState game;

  /// After it comes the end of the round, and no other question.
  final bool last;
  final VoidCallback onNext;

  @override
  State<WhoFrontPage> createState() => _WhoFrontPageState();
}

class _WhoFrontPageState extends State<WhoFrontPage> with TickerProviderStateMixin {
  late final List<Player> _chosen = [for (final id in widget.result.chosen) widget.game.playerById(id)];
  late final (String, HostMood) _line = switch (_chosen.length) {
    0 => (HostLines.pick(WhoLines.noOne), HostMood.facepalm),
    1 => (HostLines.pick(WhoLines.reveal, _chosen.first.name), HostMood.laughing),
    _ => (HostLines.pick(WhoLines.tie), HostMood.shocked),
  };

  /// On its way here: as long as the newsreel takes to get to its big note.
  late final _land = AnimationController(vsync: this, duration: const Duration(milliseconds: 460));

  /// What comes after that: the page settles, the stamp, the cameras.
  late final _after = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000));
  static const _stampAt = 430;
  late final _flashes = _somewhere(Random());
  final _burst = ConfettiController(duration: const Duration(milliseconds: 700));
  final _shake = ShakeController();
  final _cues = <Timer>[];

  /// Around the page, mostly: it should stay readable.
  static List<(double, Offset)> _somewhere(Random r) => [
    for (var i = 0; i < 7; i++)
      (.20 + i * .10 + r.nextDouble() * .05, Offset(i.isEven ? .02 + r.nextDouble() * .16 : .82 + r.nextDouble() * .16, .04 + r.nextDouble() * .62)),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _arrive() : null);
  }

  void _arrive() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _land.value = 1;
      _after.value = 1;
      Sfx.instance.play(Sound.news);
      return;
    }
    Sfx.instance.play(Sound.news);
    _land.forward().whenComplete(_bang);
  }

  void _bang() {
    if (!mounted) return;
    Sfx.instance.heavy();
    _shake.shake(.8);
    if (_chosen.isNotEmpty) _burst.play();
    _after.forward();
    void then(int ms, VoidCallback f) => _cues.add(Timer(Duration(milliseconds: ms), () => mounted ? f() : null));
    then(_stampAt, () {
      Sfx.instance
        ..play(Sound.stamp)
        ..medium();
      _shake.shake(.3);
    });
    for (final (at, _) in _flashes.take(4)) {
      then((at * _after.duration!.inMilliseconds).round(), () => Sfx.instance.play(Sound.shutter));
    }
  }

  @override
  void dispose() {
    for (final c in _cues) {
      c.cancel();
    }
    _land.dispose();
    _after.dispose();
    _burst.dispose();
    _shake.dispose();
    super.dispose();
  }

  /// Small and spinning far away, and then flat on the glass, a little askew.
  Widget _flying(Widget page) => AnimatedBuilder(
    animation: Listenable.merge([_land, _after]),
    child: page,
    builder: (_, child) {
      final near = Curves.easeInQuad.transform(_land.value), s = _after.value * 3;
      final give = _after.value == 0 ? 0.0 : exp(-9 * s) * cos(26 * s);
      return Transform.rotate(
        angle: -.028 - (1 - Curves.easeOutSine.transform(_land.value)) * 4 * pi - .03 * give,
        child: Transform.scale(scale: .06 + .94 * near + .09 * give, child: child),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    const late = 460;
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        // Out of the dark, with the light of whoever it is behind the page.
        Positioned.fill(
          child: IgnorePointer(child: CustomPaint(painter: _DuskPainter(_land, _after))),
        ),
        Positioned.fill(
          child: Align(
            alignment: const Alignment(0, -.35),
            child: OverflowBox(
              maxWidth: 760,
              maxHeight: 760,
              child: FadeTransition(
                opacity: _land,
                child: SunRays(size: 760, color: _chosen.length == 1 ? _chosen.first.color : AppColors.gold, rays: 16),
              ),
            ),
          ),
        ),
        // From behind the page: nothing should fly over the name on it.
        Align(
          alignment: const Alignment(0, -.35),
          child: ConfettiWidget(
            confettiController: _burst,
            blastDirectionality: BlastDirectionality.explosive,
            emissionFrequency: .12,
            numberOfParticles: 26,
            maxBlastForce: 62,
            minBlastForce: 30,
            gravity: .22,
            colors: const [AppColors.gold, AppColors.orange, AppColors.turquoise, AppColors.coral, AppColors.cream],
          ),
        ),
        Shaker(
          controller: _shake,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, room) {
                    final wide = min(room.maxWidth, 520.0), high = (room.maxHeight * _Page.width / wide).clamp(_Page.least, _Page.most);
                    final phone = MediaQuery.of(context);
                    return Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: wide),
                        child: FittedBox(
                          child: _flying(
                            // The pictures of it are as sharp as it is big.
                            MediaQuery(
                              data: phone.copyWith(devicePixelRatio: phone.devicePixelRatio * wide / _Page.width),
                              child: StillCard(
                                over: _SheetPainter.shade,
                                child: SizedBox(
                                  width: _Page.width,
                                  height: high,
                                  child: _Page(
                                    question: widget.question,
                                    result: widget.result,
                                    game: widget.game,
                                    chosen: _chosen,
                                    after: _after,
                                    stampAt: _stampAt / 3000,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              HostRow(
                mood: _line.$2,
                line: _line.$1,
                size: fitted(context, 84, 100),
                delay: (late + 550).ms,
              ).animate(delay: (late + 500).ms).fadeIn().slideY(begin: .3),
              const SizedBox(height: 10),
              NextButton(
                game: widget.game,
                last: widget.last,
                label: 'السؤال الجاي',
                onPressed: widget.onNext,
              ).animate(delay: (late + 900).ms).fadeIn().slideY(begin: .5),
              const SizedBox(height: 14),
            ],
          ),
        ),
        Positioned.fill(
          child: CameraFlashes(time: _after, flashes: _flashes),
        ),
      ],
    );
  }
}

/// The dark the page comes out of, and the white of the moment it lands.
class _DuskPainter extends CustomPainter {
  _DuskPainter(this.land, this.after) : super(repaint: Listenable.merge([land, after]));
  final Animation<double> land;
  final Animation<double> after;

  @override
  void paint(Canvas canvas, Size size) {
    // It covers the whole screen, wherever on it this is.
    final glass = (Offset.zero & size).inflate(400);
    canvas.drawRect(glass, Paint()..color = const Color(0xFF07041A).withValues(alpha: 1 - .62 * Curves.easeIn.transform(land.value)));
    final flash = after.value == 0 ? 0.0 : pow(1 - (after.value / .1).clamp(0.0, 1.0), 2).toDouble();
    if (flash > 0) canvas.drawRect(glass, Paint()..color = Colors.white.withValues(alpha: .8 * flash));
  }

  @override
  bool shouldRepaint(_DuskPainter old) => false;
}

const _ink = AppColors.ink;
const _paper = Color(0xFFFFF7E3), _paperDark = Color(0xFFF1DFB8);

/// The page itself, laid out for a sheet [_Page.width] wide.
class _Page extends StatelessWidget {
  const _Page({required this.question, required this.result, required this.game, required this.chosen, required this.after, required this.stampAt});
  final String question;
  final VoteResult result;
  final GameState game;
  final List<Player> chosen;
  final Animation<double> after;
  final double stampAt;

  /// It is as high as there is room for, between these: the photo grows with it.
  static const width = 344.0, least = 430.0, most = 545.0;

  /// «مين …؟» is no question any more once somebody was chosen. What asks in
  /// another way stays as it was: the photo is the answer.
  String get _news {
    // What somebody asks in it, «…؟», keeps its mark.
    final said = question.endsWith('؟') ? question.substring(0, question.length - 1) : question;
    if (question.startsWith('مين ') && chosen.isNotEmpty) return said == question ? 'عرفنا $said' : 'عرفنا $said!';
    if (question.startsWith('أكثر ')) return 'رسمياً: $said';
    return question;
  }

  @override
  Widget build(BuildContext context) {
    final r = result, everyone = chosen.length == 1 && r.top == r.total - 1;
    return StillPaint(
      painter: const _SheetPainter(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Masthead(),
            const SizedBox(height: 8),
            Container(
              color: _ink,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Text(
                _news,
                textAlign: TextAlign.center,
                style: AppText.body.copyWith(fontSize: 17, height: 1.3, color: AppColors.gold),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: _Photo(chosen: chosen)),
                  PositionedDirectional(
                    top: -8,
                    end: -6,
                    child: _Stamp(chosen.length > 1 ? 'تعادل' : (everyone ? 'بالإجماع' : 'عاجل'), after: after, at: stampAt),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 9),
            _Votes(result: r, game: game, chosen: chosen),
            if (r.majorityVoters.isNotEmpty) ...[const SizedBox(height: 9), _Winners(result: r, game: game)],
          ],
        ),
      ),
    );
  }
}

class _Masthead extends StatelessWidget {
  const _Masthead();

  @override
  Widget build(BuildContext context) {
    Widget box(String top, String bottom) => Container(
      width: 52,
      padding: const EdgeInsets.symmetric(vertical: 3),
      decoration: BoxDecoration(border: Border.all(color: _ink, width: 1.6)),
      child: Text(
        '$top\n$bottom',
        textAlign: TextAlign.center,
        style: AppText.small.copyWith(fontSize: 11.5, height: 1.25, color: _ink, fontWeight: FontWeight.w800),
      ),
    );
    return Column(
      children: [
        Row(
          children: [
            box('عدد', 'خاص'),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('أخبار القعدة', style: AppText.logo.copyWith(fontSize: 44, height: 1, color: _ink)),
                ),
              ),
            ),
            box('السعر', 'فنجان'),
          ],
        ),
        const SizedBox(height: 5),
        Container(height: 3.5, color: _ink),
        const SizedBox(height: 2),
        Container(height: 1.2, color: _ink),
      ],
    );
  }
}

/// Whoever it is, in their own color, with the name across the bottom. More
/// than one stand side by side; if nobody was chosen, سلّوم can't believe it.
class _Photo extends StatelessWidget {
  const _Photo({required this.chosen});
  final List<Player> chosen;

  @override
  Widget build(BuildContext context) {
    ImageProvider big(String asset) => artFor(context, asset, high: 300);
    Widget portrait(Player p) => p.avatar == null
        ? Center(
            child: FittedBox(child: Text(p.emoji, style: const TextStyle(fontSize: 116))),
          )
        : Image(
            image: big(p.avatar!),
            fit: BoxFit.contain,
            alignment: Alignment.bottomCenter,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, _, _) => Center(child: Text(p.emoji, style: const TextStyle(fontSize: 90))),
          );
    final names = switch (chosen.length) {
      0 => 'محد اتفق!',
      _ => chosen.map((p) => p.name).join(' و'),
    };
    return Container(
      foregroundDecoration: BoxDecoration(border: Border.all(color: _ink, width: 3.5)),
      child: LayoutBuilder(
        builder: (_, room) {
          // The name covers where the portraits end.
          final band = (room.maxHeight * .3).clamp(48.0, 72.0);
          return ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (chosen.isEmpty) ...[
                  const StillPaint(painter: _PosterPainter(Color(0xFF7A4BD0))),
                  Padding(
                    padding: EdgeInsets.only(top: 10, bottom: band - 14),
                    child: Image(
                      image: big(HostMood.facepalm.asset),
                      fit: BoxFit.contain,
                      alignment: Alignment.bottomCenter,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                ] else
                  Row(
                    children: [
                      for (final (i, p) in chosen.indexed) ...[
                        if (i > 0) Container(width: 3.5, color: _ink),
                        Expanded(
                          child: ClipRect(
                            child: StillPaint(
                              painter: _PosterPainter(p.color),
                              child: Padding(
                                padding: EdgeInsets.only(top: 9, bottom: band - 22),
                                child: portrait(p),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    height: band,
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: const BoxDecoration(
                      color: _ink,
                      border: Border(top: BorderSide(color: AppColors.coral, width: 4)),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(names, style: AppText.logo.copyWith(fontSize: 62, height: 1.1, color: AppColors.gold)),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// How many votes that took, and who else got some.
class _Votes extends StatelessWidget {
  const _Votes({required this.result, required this.game, required this.chosen});
  final VoteResult result;
  final GameState game;
  final List<Player> chosen;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final others = [
      for (final e in r.counts.entries)
        if (!r.chosen.contains(e.key)) (game.playerById(e.key), e.value),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final named = _namesFit([for (final (p, _) in others) p], portrait: 8, letters: chosen.isEmpty ? 62 : 36);
    final small = AppText.small.copyWith(color: _ink, fontSize: 14, height: 1.2, fontWeight: FontWeight.w800);
    return SizedBox(
      height: 46,
      child: Row(
        children: [
          if (chosen.isNotEmpty) ...[
            FittedBox(
              child: Row(
                children: [
                  Text('${r.top}', style: AppText.logo.copyWith(fontSize: 50, height: 1, color: const Color(0xFFD8323E))),
                  const SizedBox(width: 7),
                  Text(chosen.length > 1 ? 'لكل واحد\nمن ${_count(r.total)}' : 'أصوات\nمن ${r.total}', style: small),
                ],
              ),
            ),
            if (others.isNotEmpty) Container(width: 1.6, color: _ink.withValues(alpha: .5), margin: const EdgeInsets.symmetric(horizontal: 10)),
          ],
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: chosen.isEmpty ? Alignment.center : AlignmentDirectional.centerStart,
              child: Row(
                children: [
                  for (final (i, (p, votes)) in others.indexed) ...[
                    if (i > 0) SizedBox(width: named ? 12 : 7),
                    PlayerAvatar(emoji: p.emoji, avatar: p.avatar, color: p.color, size: 34, ring: _ink),
                    const SizedBox(width: 4),
                    Text(named ? '${p.name}\n${_count(votes)}' : '$votes', style: small),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _count(int votes) => switch (votes) {
    1 => 'صوت',
    2 => 'صوتين',
    _ => '$votes أصوات',
  };
}

/// Whether the names of [players] can stand next to their portraits, and still
/// be read on the smallest phone: there is room for so many [letters], and a
/// portrait takes as much as [portrait] of them.
bool _namesFit(List<Player> players, {required int portrait, required int letters}) => players.fold(0, (sum, p) => sum + portrait + p.name.length) <= letters;

/// Whoever voted like most of them, and what they get for it.
class _Winners extends StatelessWidget {
  const _Winners({required this.result, required this.game});
  final VoteResult result;
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final winners = [for (final id in result.majorityVoters) game.playerById(id)];
    // Their names next to what they get, or on a line of their own.
    final beside = _namesFit(winners, portrait: 6, letters: 31), under = !beside && _namesFit(winners, portrait: 6, letters: 55);
    final style = AppText.small.copyWith(color: Colors.white, fontSize: 15, height: 1.2, fontWeight: FontWeight.w800);
    final what = [
      Text('فاهمين الجماعة', style: style),
      const SizedBox(width: 8),
      Text(
        '+${PartyNumbers.whoPoints * game.multiplier}',
        textDirection: TextDirection.ltr,
        style: AppText.big.copyWith(fontSize: 24, height: 1.2, color: AppColors.gold),
      ),
    ];
    final who = [
      for (final (i, p) in winners.indexed) ...[
        if (i > 0) SizedBox(width: beside || under ? 10 : 4),
        PlayerAvatar(emoji: p.emoji, avatar: p.avatar, color: p.color, size: 28),
        if (beside || under) ...[const SizedBox(width: 4), Text(p.name, style: style.copyWith(fontSize: 14))],
      ],
    ];
    Widget line(List<Widget> children) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(children: children),
    );
    return Container(
      height: under ? 66 : 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0E8377),
        border: Border.all(color: _ink, width: 2),
      ),
      child: under
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(child: line(what)),
                Expanded(child: line(who)),
                const SizedBox(height: 2),
              ],
            )
          : line([...what, const SizedBox(width: 10), ...who]),
    );
  }
}

/// Red letters that come down on the photo, a bit askew, after everything else.
class _Stamp extends StatelessWidget {
  const _Stamp(this.text, {required this.after, required this.at});
  final String text;
  final Animation<double> after;
  final double at;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: after,
      child: InkStamp(text, paper: _paper),
      // It is on the paper at [at], so it starts to fall a moment before.
      builder: (_, child) => StampDown(down: ((after.value - at + .045) / .045).clamp(0.0, 1.0), child: child!),
    );
  }
}

/// The paper: cut in little teeth at the top and the bottom, folded once, with
/// another page behind it.
class _SheetPainter extends StillPainter {
  const _SheetPainter();

  /// How far its shadow falls.
  static const shade = 54.0;

  @override
  Object get traits => _SheetPainter;

  @override
  double over(Size size) => shade;

  Path _sheet(Rect r) {
    const teeth = 34;
    final step = r.width / teeth, path = Path()..moveTo(r.left, r.top + 3);
    for (var i = 0; i < teeth; i++) {
      path
        ..lineTo(r.left + (i + .5) * step, r.top - 2)
        ..lineTo(r.left + (i + 1) * step, r.top + 3);
    }
    path.lineTo(r.right, r.bottom - 3);
    for (var i = teeth; i > 0; i--) {
      path
        ..lineTo(r.left + (i - .5) * step, r.bottom + 2)
        ..lineTo(r.left + (i - 1) * step, r.bottom - 3);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size, sheet = _sheet(r);
    final line = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(
        sheet.shift(const Offset(0, 12)),
        Paint()
          ..color = const Color(0x88000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      )
      ..save()
      ..translate(r.center.dx, r.center.dy)
      ..rotate(.026)
      ..translate(-r.center.dx, -r.center.dy)
      ..drawPath(sheet, Paint()..color = _paperDark)
      ..drawPath(sheet, line)
      ..restore()
      ..drawPath(
        sheet,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFFCF1), _paper, _paperDark],
            stops: [0, .6, 1],
          ).createShader(r),
      );
    // The fold.
    final fold = Rect.fromLTWH(0, size.height * .5 - 14, size.width, 28);
    canvas
      ..drawRect(
        fold,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00A07840), Color(0x26A07840), Color(0x00FFFFFF)],
          ).createShader(fold),
      )
      ..drawPath(sheet, line);
  }
}

/// The wall behind a face on the front page: rays in its color, printed in dots.
class _PosterPainter extends StillPainter {
  const _PosterPainter(this.color);
  final Color color;

  @override
  Object get traits => color;

  @override
  double over(Size size) => 0;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size, c = Offset(size.width / 2, size.height * .56), far = size.longestSide;
    canvas.drawRect(r, Paint()..shader = RadialGradient(radius: .9, colors: [Color.lerp(color, Colors.white, .55)!, color]).createShader(r));
    final ray = Paint()..color = Colors.white.withValues(alpha: .26);
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6 + .1;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + cos(a) * far, c.dy + sin(a) * far)
          ..lineTo(c.dx + cos(a + .25) * far, c.dy + sin(a + .25) * far)
          ..close(),
        ray,
      );
    }
    final dot = Paint()..color = Color.lerp(color, _ink, .55)!.withValues(alpha: .34);
    const step = 7.0;
    for (var y = 0, row = 0; y < size.height + step; y += 6, row++) {
      final big = .4 + 2.7 * (y / size.height - .25).clamp(0.0, 1.0);
      for (var x = row.isEven ? 0.0 : step / 2; x < size.width + step; x += step) {
        canvas.drawCircle(Offset(x, y.toDouble()), big, dot);
      }
    }
  }
}
