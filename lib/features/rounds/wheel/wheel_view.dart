import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../content/question_bank.dart';
import '../../../core/numbers.dart';
import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../../../game/game_controller.dart';
import '../../../game/models.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/big_button.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/game_icon.dart';
import '../../../widgets/ink_stamp.dart';
import '../../../widgets/juice.dart';
import '../../../widgets/night_background.dart';
import '../../../widgets/pause_scope.dart';
import '../../../widgets/show_time.dart';
import '../../host/host_lines.dart';
import '../../host/salloum.dart';
import '../round_widgets.dart';
import 'dare_wheel.dart';
import 'verdict_scroll.dart';
import 'wheel_hand.dart';
import 'wheel_lines.dart';
import 'wheel_round.dart';
import 'wheel_set.dart';

enum _Stage { intro, spinning, dare, after }

/// عجلة الحكم, on the show stage: the lowest scorer spins for a light dare,
/// with the button or with a finger. The wheel stops, and the dare comes down
/// on a scroll. Doing it is free; "أعفيني" skips it for a cost
/// (GAME_DESIGN.md §4).
class WheelView extends ConsumerStatefulWidget {
  const WheelView({super.key, required this.game, this.random});
  final GameState game;
  final Random? random;

  @override
  ConsumerState<WheelView> createState() => _WheelViewState();
}

class _WheelViewState extends ConsumerState<WheelView> with TickerProviderStateMixin, PausableState, WheelHand {
  late final Player _player = widget.game.wheelPlayer!;
  late final List<DareItem> _dares = apart(ref.read(gameProvider.notifier).drawDares(PartyNumbers.wheelDares));
  @override
  late final Random luck = widget.random ?? Random();
  @override
  int get slices => _dares.length;
  @override
  bool get loose => _stage == _Stage.intro;
  @override
  void onFlick(int way) => _go(way: way, flicked: true);

  /// The seal or the stamp on the paper.
  late final AnimationController _mark = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..addListener(() => _bangs.at(_mark.value * 900));
  var _bangs = Cues();
  final _confetti = ConfettiController(duration: const Duration(milliseconds: 900));

  _Stage _stage = _Stage.intro;
  late int _target;
  bool _skipped = false;

  late String _line = HostLines.pick(widget.game.saysOf(RoundType.wheel) ?? WheelLines.intro, _player.name);
  HostMood _mood = HostMood.normal;

  DareItem get _dare => _dares[_target];

  // The spin ------------------------------------------------------------

  /// [way] is 1 clockwise, or -1 when a finger sent it the other way round.
  void _go({int way = 1, bool flicked = false}) {
    if (_stage != _Stage.intro) return;
    _target = luck.nextInt(_dares.length);
    final to = planTo(_target, way: way, flicked: flicked);
    final sfx = Sfx.instance;
    if (still) {
      jumpTo(to, _target);
      sfx.play(Sound.win);
      _reveal();
      return;
    }
    final cues = Cues([
      (to.off, () => sfx.play(Sound.whoosh)),
      (
        to.there,
        () {
          motion
            ..chosen = _target
            ..lights = WheelLights.landed;
          setState(() => _mood = HostMood.laughing);
          sfx
            ..play(Sound.win)
            ..heavy();
        },
      ),
      (to.there + WheelSet.falls, () => sfx.play(Sound.whoosh)),
      (
        to.there + WheelSet.lands,
        () => sfx
          ..play(Sound.pop)
          ..medium(),
      ),
      (to.there + WheelSet.opens, () => sfx.play(Sound.scroll)),
      (to.there + WheelSet.opens + 200, _reveal),
    ]);
    setState(() {
      _stage = _Stage.spinning;
      _line = WheelLines.spinning;
      _mood = HostMood.shocked;
      play(to, cues: cues, all: to.there + WheelSet.over);
    });
  }

  void _reveal() => setState(() {
    _stage = _Stage.dare;
    _line = _free ? HostLines.pick(WheelLines.pardon, _player.name) : WheelLines.dare;
    _mood = _free ? HostMood.celebrating : HostMood.sarcastic;
  });

  /// The wheel let them off: there is nothing to do, and nothing to pay for.
  bool get _free => _dare.kind == 'pardon';

  void _decide({required bool skipped}) {
    if (_stage != _Stage.dare) return;
    ref.read(gameProvider.notifier).recordDare(_player, skipped: skipped);
    final sfx = Sfx.instance;
    setState(() {
      _stage = _Stage.after;
      _skipped = skipped;
      _line = HostLines.pick(skipped ? WheelLines.skip : WheelLines.done);
      _mood = skipped ? HostMood.sad : HostMood.celebrating;
      motion.lights = skipped ? WheelLights.low : WheelLights.party;
    });
    _bangs = Cues([
      (
        WheelSet.press,
        () {
          sfx
            ..play(Sound.stamp)
            ..heavy();
          if (!skipped) _confetti.play();
        },
      ),
      (WheelSet.press + 260, () => sfx.play(skipped ? Sound.wrong : Sound.correct)),
    ]);
    still ? _mark.value = 1 : _mark.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // What comes later should be there when it comes.
    for (final picture in [DareWheel.face(HostMood.shocked), DareWheel.face(HostMood.laughing), const AssetImage(GameArt.wheelSeal)]) {
      precacheImage(picture, context, onError: (_, _) {});
    }
  }

  @override
  void dispose() {
    _mark.dispose();
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = ref.watch(gameProvider) ?? widget.game;
    return Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(
        builder: (context, c) {
          final set = WheelSet(c.biggest, MediaQuery.paddingOf(context), host: fitted(context, 84, 100), there: plan?.there ?? 0);
          return ClipRect(
            child: AnimatedBuilder(
              animation: Listenable.merge([spin, arrival]),
              builder: (_, child) =>
                  Transform(transform: plan == null ? set.jolt(still ? 0 : swing(since, WheelSet.down, fast: 38, calm: 10)) : set.camera(spun), child: child),
              child: NightBackground(
                scene: const WheelRound().scene,
                veil: SceneVeil.stage,
                child: Stack(fit: StackFit.expand, children: [..._wheel(set), _top(set, g), ..._verdict(set), _bottom(set)]),
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _wheel(WheelSet set) {
    return [
      Positioned.fill(child: CustomPaint(painter: WheelFloor(set, arrival))),
      if (_stage != _Stage.intro)
        Positioned.fromRect(
          rect: Rect.fromCircle(center: set.hub, radius: 380),
          child: AnimatedBuilder(
            animation: spin,
            child: const SunRays(size: 760, rays: 16),
            builder: (_, child) => Opacity(opacity: still ? 1 : span(spun, set.there, set.there + 200), child: child),
          ),
        ),
      landing(
        set,
        wheel: DareWheel(width: set.wheel.width, dares: _dares, motion: motion, mood: motion.lights == WheelLights.off ? null : _mood),
      ),
      Positioned.fill(
        child: IgnorePointer(child: CustomPaint(painter: WheelDust(set, arrival))),
      ),
    ];
  }

  /// Whose turn it is, over the wheel.
  Widget _top(WheelSet set, GameState g) => Positioned(
    left: 22,
    right: 22,
    top: set.bars.top + 12,
    height: set.wheel.top - set.bars.top - 12,
    child: Column(
      children: [
        TopBar(
          children: [
            PlayerChip(_player, score: g.scoreOf(_player)),
            const RoundChip(RoundType.wheel, art: GameArt.wheel, color: AppColors.coral),
          ],
        ),
        Expanded(
          // It leaves when the scroll comes: his name is on there too.
          child: AnimatedBuilder(
            animation: spin,
            builder: (_, child) =>
                Opacity(opacity: _stage == _Stage.intro ? 1 : 1 - (still ? 1 : span(spun - set.there, WheelSet.falls - 200, WheelSet.falls)), child: child),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    Text('أقل نقاط يلفّ:', style: AppText.body.copyWith(color: AppColors.sand, height: 1.2)),
                    Text(
                      _player.name,
                      style: AppText.logo.copyWith(
                        fontSize: 50,
                        color: AppColors.gold,
                        shadows: const [
                          Shadow(color: Colors.black87, blurRadius: 14),
                          Shadow(color: Colors.black, offset: Offset(0, 3), blurRadius: 1),
                        ],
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

  /// The dark over the wheel, and the scroll in front of it.
  List<Widget> _verdict(WheelSet set) => [
    if (plan != null || still && _stage != _Stage.intro)
      Positioned.fill(
        child: AnimatedBuilder(
          animation: Listenable.merge([spin, _mark]),
          child: _paper(set),
          builder: (_, paper) {
            // What happens after the wheel has stopped.
            final t = still ? WheelSet.over.toDouble() : spun - set.there;
            if (t < 0) return const SizedBox.shrink();
            final fall = span(t, WheelSet.falls, WheelSet.lands), give = still ? 0.0 : swing(t, WheelSet.lands, fast: 20, calm: 6);
            final open = span(t, WheelSet.opens, WheelSet.opens + 520, Curves.easeOutCubic);
            final hit = _mark.isAnimating || _mark.isCompleted ? swing(_mark.value * 900, WheelSet.press, fast: 40, calm: 12) : 0.0;
            final sheet = set.scroll;
            return Stack(
              children: [
                IgnorePointer(
                  child: ColoredBox(
                    color: const Color(0xFF0B0620).withValues(alpha: .68 * span(t, WheelSet.falls - 200, WheelSet.lands)),
                    child: const SizedBox.expand(),
                  ),
                ),
                Center(
                  child: IgnorePointer(
                    child: ConfettiWidget(
                      confettiController: _confetti,
                      blastDirectionality: BlastDirectionality.explosive,
                      emissionFrequency: .1,
                      numberOfParticles: 22,
                      maxBlastForce: 50,
                      minBlastForce: 22,
                      gravity: .22,
                      colors: const [AppColors.gold, AppColors.orange, AppColors.turquoise, AppColors.coral, AppColors.cream],
                    ),
                  ),
                ),
                Positioned.fromRect(
                  rect: sheet.shift(Offset(0, -(1 - fall * fall) * (sheet.bottom + 60) + 12 * hit)),
                  child: Transform.rotate(
                    angle: .035 * give + .02 * hit,
                    alignment: Alignment.topCenter,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        VerdictScroll(width: sheet.width, paper: set.paper, open: open, child: paper!),
                        ..._marks(set),
                      ],
                    ),
                  ),
                ),
                _badge(set, t),
              ],
            );
          },
        ),
      ),
  ];

  /// The dare itself.
  Widget _paper(WheelSet set) {
    final side = VerdictScroll.margin(set.scroll.width);
    return Padding(
      padding: EdgeInsets.fromLTRB(side, set.under + 4, side, 10),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('الحكم على ${_player.name}', style: AppText.big.copyWith(fontSize: 24, color: const Color(0xFFC0352B))),
          ),
          Container(
            margin: const EdgeInsets.only(top: 3, bottom: 4),
            width: 120,
            height: 2.5,
            decoration: BoxDecoration(color: const Color(0x66A8541C), borderRadius: BorderRadius.circular(2)),
          ),
          Expanded(
            child: Center(child: FitText(_dare.text, style: AppText.question.copyWith(fontSize: 29, height: 1.38))),
          ),
        ],
      ),
    );
  }

  /// Done: a seal of red wax. Let off: a stamp, and what it cost.
  List<Widget> _marks(WheelSet set) {
    if (_stage != _Stage.after) return const [];
    final down = still ? 1.0 : span(_mark.value * 900, WheelSet.press - 130, WheelSet.press), w = set.scroll.width;
    return [
      if (_skipped)
        Positioned.fill(
          child: Align(
            alignment: const Alignment(0, .42),
            child: StampDown(
              down: down,
              angle: -.2,
              child: const InkStamp('انعفى −${PartyNumbers.skipDareCost}', size: 44, paper: Color(0x00FFF1D6)),
            ),
          ),
        )
      else
        PositionedDirectional(
          end: -w * .01,
          bottom: -w * .02,
          child: StampDown(
            down: down,
            angle: .16,
            child: Image.asset(
              GameArt.wheelSeal,
              width: w * .29,
              errorBuilder: (_, _, _) => const Text('✅', style: TextStyle(fontSize: 70)),
            ),
          ),
        ),
    ];
  }

  /// The picture of the dare leaves its slice and lands on the upper rod.
  Widget _badge(WheelSet set, double t) {
    final go = span(t, WheelSet.lifts, WheelSet.lands + 60, Curves.easeInOutCubic), pop = still ? 0.0 : swing(t, WheelSet.lands + 60, fast: 22, calm: 8);
    // In its slice first, just as the wheel left it.
    final lean = motion.angleOf(_target, _dares.length), beat = t < WheelSet.lifts ? .13 * sin(t / 900 * 3 * pi).abs() : 0.0;
    final from = set.onWheel(DareWheel.place(lean)), to = Offset(set.scroll.center.dx, set.scroll.top + VerdictScroll.rod(set.scroll.width));
    final size = set.wheel.width / DareWheel.size.width * DareWheel.pictureSize * (1 - go) + set.badge * go;
    final at = Offset.lerp(from, to, go)! - Offset(0, 46 * sin(go * pi));
    return Positioned.fromRect(
      rect: Rect.fromCenter(center: at, width: size, height: size),
      child: Transform.rotate(
        angle: lean + (2 * pi - lean) * go,
        child: Transform.scale(
          scale: 1 + beat + .35 * sin(go * pi) + .16 * pop,
          child: DarePicture(_dare, size: size),
        ),
      ),
    );
  }

  /// What سلّوم says, and the buttons. While he is in the wheel his words come
  /// from there; then he comes out in front of it.
  Widget _bottom(WheelSet set) {
    final inWheel = _stage == _Stage.intro || _stage == _Stage.spinning;
    return Positioned(
      left: 22,
      right: 22,
      bottom: set.bars.bottom + 12,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (inWheel)
            AnimatedBuilder(
              animation: spin,
              builder: (_, child) => Opacity(opacity: plan == null ? 1 : 1 - span(spun, set.there, set.there + 200), child: child),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: set.bubble),
                child: SpeechBubble(text: _line, fromAbove: true, maxWidth: 400, delay: const Duration(milliseconds: 900)),
              ).animate(delay: 800.ms).fadeIn(duration: 200.ms).scaleXY(begin: .5, alignment: Alignment.topCenter, curve: Curves.easeOutBack),
            )
          else
            HostRow(mood: _mood, line: _line, size: set.host).animate().fadeIn(duration: 250.ms).slideY(begin: .4, curve: Curves.easeOutCubic),
          const SizedBox(height: 10),
          SizedBox(height: 66, child: _buttons()),
        ],
      ),
    );
  }

  Widget? _buttons() => switch (_stage) {
    _Stage.intro => BigButton(
      label: 'لفّ العجلة!',
      color: AppColors.coral,
      height: 60,
      shine: true,
      onPressed: _go,
    ).animate(delay: 700.ms).fadeIn().slideY(begin: .5),
    _Stage.spinning => null,
    _Stage.dare when _free => BigButton(
      label: 'سلمت!',
      icon: Icons.celebration_rounded,
      color: AppColors.gold,
      textColor: AppColors.ink,
      height: 60,
      onPressed: () => _decide(skipped: false),
    ).animate().fadeIn().slideY(begin: .5),
    _Stage.dare => Row(
      children: [
        Expanded(
          child: BigButton(
            label: 'سوّيتها',
            icon: Icons.check_rounded,
            color: AppColors.turquoise,
            textColor: AppColors.ink,
            height: 60,
            onPressed: () => _decide(skipped: false),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: BigButton(
            label: 'أعفيني (−${PartyNumbers.skipDareCost})',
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
    ).animate(delay: 350.ms).fadeIn().slideY(begin: .5),
  };
}
