import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../content/question_bank.dart';
import '../../game/game_controller.dart';
import '../../game/models.dart';
import '../../widgets/big_button.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/night_background.dart';
import '../../widgets/player_avatar.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import 'round_widgets.dart';

enum _Stage { intro, spinning, dare, after }

/// عجلة الحكم: the lowest scorer spins for a light dare. Doing it is free;
/// "أعفيني" skips it for a cost (GAME_DESIGN.md §4).
class WheelView extends ConsumerStatefulWidget {
  const WheelView({super.key, required this.game});
  final GameState game;

  static const segments = 8;

  @override
  ConsumerState<WheelView> createState() => _WheelViewState();
}

class _WheelViewState extends ConsumerState<WheelView> with SingleTickerProviderStateMixin {
  late final Player _player = widget.game.wheelPlayer!;
  late final List<DareItem> _dares = ref.read(gameProvider.notifier).drawDares(WheelView.segments);
  late final _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  final _confetti = ConfettiController(duration: const Duration(milliseconds: 1200));
  final _rnd = Random();

  _Stage _stage = _Stage.intro;
  late int _target;
  double _endAngle = 0;
  int _lastSegment = 0;
  late String _line = HostLines.pick(HostLines.wheelIntro, _player.name);
  HostMood _mood = HostMood.happy;

  double get _seg => 2 * pi / _dares.length;

  @override
  void initState() {
    super.initState();
    _spin.addListener(_onSpinTick);
    _spin.addStatusListener((s) {
      if (s == AnimationStatus.completed) _landed();
    });
  }

  double get _angle => _endAngle * Curves.easeOutQuart.transform(_spin.value);

  void _onSpinTick() {
    // A click every time a segment edge passes the pointer.
    final seg = (_angle / _seg).floor();
    if (seg != _lastSegment) {
      _lastSegment = seg;
      Sfx.instance.play(Sound.tick);
      if (_spin.value < .7) Sfx.instance.tap();
    }
  }

  void _go() {
    _target = _rnd.nextInt(_dares.length);
    // Segment i is centered at (i + .5) * seg clockwise from the top. Turning
    // the wheel by −that (plus whole turns) brings it under the pointer.
    _endAngle = 2 * pi * (6 + _rnd.nextInt(3)) + (2 * pi - (_target + .5) * _seg) + (_rnd.nextDouble() - .5) * _seg * .6;
    setState(() {
      _stage = _Stage.spinning;
      _line = 'لفّي يا عجلة… لفّي! 🎡';
      _mood = HostMood.shocked;
    });
    Sfx.instance
      ..play(Sound.whoosh)
      ..medium();
    _spin.forward(from: 0);
  }

  void _landed() {
    Sfx.instance
      ..play(Sound.win)
      ..heavy();
    _confetti.play();
    setState(() {
      _stage = _Stage.dare;
      _line = 'سوّها… ولا تبي تتعفّى؟ 😏';
      _mood = HostMood.sarcastic;
    });
  }

  void _decide({required bool skipped}) {
    ref.read(gameProvider.notifier).recordDare(_player, skipped: skipped);
    Sfx.instance.play(skipped ? Sound.wrong : Sound.correct);
    if (!skipped) _confetti.play();
    setState(() {
      _stage = _Stage.after;
      _line = HostLines.pick(skipped ? HostLines.wheelSkip : HostLines.wheelDone);
      _mood = skipped ? HostMood.sad : HostMood.celebrating;
    });
  }

  @override
  void dispose() {
    _spin.dispose();
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = ref.watch(gameProvider) ?? widget.game;
    final compact = MediaQuery.sizeOf(context).height < 760;
    final wheelSize = min(MediaQuery.sizeOf(context).width - 70, compact ? 290.0 : 340.0);
    final dare = _stage.index >= _Stage.dare.index ? _dares[_target] : null;
    return Material(
      type: MaterialType.transparency,
      child: NightBackground(
        scene: GameScene.camp,
        glow: AppColors.coral,
        child: SafeArea(
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        InfoChip(text: '${_player.emoji} ${_player.name} • ${g.scoreOf(_player)}', color: _player.color),
                        const Spacer(),
                        const InfoChip(text: '🎡 عجلة الحكم', color: AppColors.coral),
                      ],
                    ),
                    SizedBox(height: compact ? 8 : 16),
                    Text('عجلة الحكم', style: AppText.logo.copyWith(fontSize: 46, color: AppColors.gold)).animate().fadeIn().scale(),
                    Text('أقل نقاط يلفّ: ${_player.name}', style: AppText.body.copyWith(color: AppColors.sand)),
                    SizedBox(height: compact ? 8 : 16),
                    Expanded(
                      child: Center(
                        child: dare == null
                            ? _Wheel(size: wheelSize, dares: _dares, spin: _spin, angle: () => _angle)
                            : _DareCard(dare: dare, done: _stage == _Stage.after),
                      ),
                    ),
                    HostRow(mood: _mood, line: _line, size: compact ? 84 : 100),
                    const SizedBox(height: 10),
                    SizedBox(height: 66, child: _buttons(g)),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
              ConfettiWidget(
                confettiController: _confetti,
                blastDirectionality: BlastDirectionality.explosive,
                numberOfParticles: 24,
                colors: const [AppColors.gold, AppColors.orange, AppColors.turquoise, AppColors.coral],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _buttons(GameState g) => switch (_stage) {
    _Stage.intro => BigButton(label: 'لفّ العجلة!', color: AppColors.coral, onPressed: _go),
    _Stage.spinning => null,
    _Stage.dare => Row(
      children: [
        Expanded(
          child: BigButton(
            label: 'سوّيتها ✅',
            color: AppColors.turquoise,
            textColor: AppColors.ink,
            height: 60,
            onPressed: () => _decide(skipped: false),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: BigButton(
            label: 'أعفيني (−${GameController.skipDareCost})',
            color: const Color(0xFF5A4B7A),
            height: 60,
            onPressed: () => _decide(skipped: true),
          ),
        ),
      ],
    ).animate().fadeIn().slideY(begin: .5),
    _Stage.after => BigButton(
      label: 'الجولة الجاية',
      icon: Icons.arrow_forward_rounded,
      height: 60,
      onPressed: () => ref.read(gameProvider.notifier).nextRound(),
    ).animate().fadeIn().slideY(begin: .5),
  };
}

class _Wheel extends StatelessWidget {
  const _Wheel({required this.size, required this.dares, required this.spin, required this.angle});
  final double size;
  final List<DareItem> dares;
  final Animation<double> spin;
  final double Function() angle;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size + 30,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: spin,
            builder: (_, _) => Transform.rotate(
              angle: angle(),
              child: CustomPaint(size: Size.square(size), painter: _WheelPainter(dares)),
            ),
          ),
          // Hub.
          Container(
            width: size * .2,
            height: size * .2,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.nightTop,
              border: Border.all(color: AppColors.gold, width: 4),
              boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 8)],
            ),
            alignment: Alignment.center,
            child: Text('🎲', style: TextStyle(fontSize: size * .08)),
          ),
          // Pointer at the top.
          Positioned(
            top: 0,
            child: CustomPaint(size: const Size(34, 40), painter: _PointerPainter()),
          ),
        ],
      ),
    ).animate().scale(begin: const Offset(.4, .4), curve: Curves.elasticOut, duration: 1000.ms);
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.dares);
  final List<DareItem> dares;

  static const _colors = [AppColors.orange, AppColors.turquoise, AppColors.gold, AppColors.coral, Color(0xFF8C7CFF), Color(0xFF5CC8FF)];

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final seg = 2 * pi / dares.length;
    canvas.drawCircle(c, r, Paint()..color = AppColors.cream);
    for (var i = 0; i < dares.length; i++) {
      final start = -pi / 2 + i * seg;
      final color = _colors[i % _colors.length];
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r - 6),
        start,
        seg,
        true,
        Paint()
          ..shader = RadialGradient(
            colors: [Color.lerp(color, Colors.white, .3)!, color],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r - 6),
        start,
        seg,
        true,
        Paint()
          ..color = AppColors.cream
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      // The dare's emoji, upright along the segment's middle.
      final mid = start + seg / 2;
      final tp = TextPainter(
        text: TextSpan(
          text: dares[i].emoji,
          style: TextStyle(fontSize: r * .22),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(c.dx + cos(mid) * r * .66, c.dy + sin(mid) * r * .66);
      canvas.rotate(mid + pi / 2);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
    // Studs around the rim.
    for (var i = 0; i < dares.length * 2; i++) {
      final a = -pi / 2 + i * seg / 2;
      canvas.drawCircle(c + Offset(cos(a), sin(a)) * (r - 3), 4, Paint()..color = AppColors.gold);
    }
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.dares != dares;
}

class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawShadow(p, Colors.black, 4, false);
    canvas.drawPath(p, Paint()..color = AppColors.coral);
    canvas.drawPath(
      p,
      Paint()
        ..color = AppColors.cream
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_PointerPainter old) => false;
}

class _DareCard extends StatelessWidget {
  const _DareCard({required this.dare, required this.done});
  final DareItem dare;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 28),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.coral, width: 4),
        boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 22, offset: Offset(0, 10))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(dare.emoji, style: const TextStyle(fontSize: 76)),
          const SizedBox(height: 6),
          Text('الحكم:', style: AppText.small.copyWith(color: const Color(0xFFB0412F))),
          const SizedBox(height: 4),
          Text(dare.text, style: AppText.question.copyWith(fontSize: 26), textAlign: TextAlign.center),
        ],
      ),
    ).animate().scale(begin: const Offset(.2, .2), curve: Curves.elasticOut, duration: 1000.ms).rotate(begin: -.1, end: 0);
  }
}
