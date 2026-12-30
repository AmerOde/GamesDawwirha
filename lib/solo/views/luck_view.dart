import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/host_lines.dart';
import '../../features/host/salloum.dart';
import '../../features/rounds/round_widgets.dart';
import '../../features/rounds/wheel/dare_wheel.dart';
import '../../features/rounds/wheel/wheel_hand.dart';
import '../../features/rounds/wheel/wheel_set.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/juice.dart';
import '../../widgets/night_background.dart';
import '../../widgets/pause_scope.dart';
import '../../widgets/show_card.dart';
import '../../widgets/show_time.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../../widgets/wheel_ring.dart';
import '../solo_game.dart';
import '../solo_lines.dart';
import '../solo_widgets.dart';

enum _Stage { waiting, spinning, shown }

/// عجلة الحظ, after every second round: whoever is behind turns it. All that is
/// on it is points, so nobody has to do anything in front of an empty room.
class LuckView extends ConsumerStatefulWidget {
  const LuckView({super.key});

  @override
  ConsumerState<LuckView> createState() => _LuckViewState();
}

class _LuckViewState extends ConsumerState<LuckView> with TickerProviderStateMixin, PausableState, WheelHand {
  late SoloState game = ref.read(soloProvider)!;
  late final Side _side = game.spinner;
  late String _line = HostLines.pick(_side == Side.me ? SoloLines.yourSpin : SoloLines.mySpin, game.me.name);
  HostMood _mood = HostMood.cheeky;
  _Stage _stage = _Stage.waiting;
  late Luck _luck;
  Timer? _his;

  static const _show = 760;

  SoloController get _solo => ref.read(soloProvider.notifier);

  @override
  int get slices => Luck.values.length;
  @override
  Random get luck => _solo.mind.rnd;
  @override
  bool get loose => _stage == _Stage.waiting && _side == Side.me;
  @override
  void onFlick(int way) => _go(way: way, flicked: true);

  @override
  void initState() {
    super.initState();
    if (_side == Side.him) _his = Timer(const Duration(milliseconds: 2900), _go);
  }

  @override
  void dispose() {
    _his?.cancel();
    super.dispose();
  }

  void _go({int way = 1, bool flicked = false}) {
    if (_stage != _Stage.waiting) return;
    _luck = _solo.spin();
    final to = planTo(_luck.index, way: way, flicked: flicked), sfx = Sfx.instance;
    if (still) {
      jumpTo(to, _luck.index);
      return _settle();
    }
    setState(() {
      _stage = _Stage.spinning;
      _mood = HostMood.shocked;
      play(
        to,
        all: to.there + 1500,
        cues: Cues([
          (to.off, () => sfx.play(Sound.whoosh)),
          (
            to.there,
            () {
              motion
                ..chosen = _luck.index
                ..lights = WheelLights.landed;
              sfx
                ..play(Sound.win)
                ..heavy();
            },
          ),
          (to.there + _show, _settle),
        ]),
      );
    });
  }

  void _settle() {
    _solo.settle(_luck);
    final mine = _side == Side.me, nothing = _luck == Luck.nothing;
    Sfx.instance
      ..play(nothing ? Sound.wrong : (mine ? Sound.correct : Sound.pop))
      ..medium();
    setState(() {
      game = ref.read(soloProvider)!;
      _stage = _Stage.shown;
      motion.lights = nothing ? WheelLights.low : WheelLights.party;
      _line = HostLines.pick(nothing ? SoloLines.luckNone : (mine ? SoloLines.luckGood : SoloLines.luckMine), game.me.name);
      _mood = nothing ? HostMood.laughing : (mine ? HostMood.sarcastic : HostMood.celebrating);
    });
  }

  /// What that came to.
  String get _what {
    final got = game.log.last, own = _side == Side.me ? got.mine : got.his, me = _side == Side.me;
    return switch (_luck) {
      Luck.steal => me ? '$own من نقاط سلّوم صارت لك' : 'سلّوم أخذ منك $own نقطة',
      Luck.nothing => 'هوا… المرة الجاية',
      Luck.twice => me ? 'نقاطك بالجولة الجاية دبل' : 'نقاط سلّوم بالجولة الجاية دبل',
      Luck.swap => 'نقاطك صارت له، ونقاطه صارت لك!',
      Luck.both => 'لك 100، ولسلّوم 100',
      _ => me ? 'هدية العجلة لك' : 'هدية العجلة لسلّوم',
    };
  }

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: LayoutBuilder(
      builder: (context, c) {
        final set = WheelSet(c.biggest, MediaQuery.paddingOf(context), host: fitted(context, 84, 100), there: plan?.there ?? 0);
        return ClipRect(
          child: AnimatedBuilder(
            animation: arrival,
            builder: (_, child) => Transform(transform: set.jolt(still ? 0 : swing(since, WheelSet.down, fast: 38, calm: 10)), child: child),
            child: NightBackground(
              scene: GameScene.stage,
              veil: SceneVeil.stage,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(child: CustomPaint(painter: WheelFloor(set, arrival))),
                  landing(
                    set,
                    wheel: WheelRing(
                      width: set.wheel.width,
                      motion: motion,
                      pictures: [for (final l in Luck.values) LuckPicture(l)],
                      front: DareWheel.front(width: set.wheel.width, motion: motion, mood: motion.lights == WheelLights.off ? null : _mood),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(child: CustomPaint(painter: WheelDust(set, arrival))),
                  ),
                  _top(set),
                  if (_stage == _Stage.shown) _result(set),
                  _bottom(set),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _top(WheelSet set) => Positioned(
    left: 20,
    right: 20,
    top: set.bars.top + 8,
    height: set.wheel.top - set.bars.top - 8,
    child: Column(
      children: [
        SoloBar(game: game, mine: game.mine, his: game.his),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  const ShowTitle('عجلة الحظ', size: 46),
                  Text(
                    _side == Side.me ? 'متأخر؟ العجلة لك… لفّها!' : 'سلّوم متأخر… العجلة له',
                    style: AppText.body.copyWith(fontSize: 20, color: AppColors.cream, height: 1.3),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _result(WheelSet set) {
    final good = _luck != Luck.nothing;
    return Positioned.fill(
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0x9E0B0620))).animate().fadeIn(duration: 200.ms),
          Positioned(
            left: 0,
            right: 0,
            top: set.hub.dy - 330,
            height: 620,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (good) const SunRays(size: 620, rays: 16),
                SizedBox(
                  width: 292,
                  child: TopicCard(
                    color: good ? _side.color : const Color(0xFF6A6183),
                    label: _side == Side.me ? 'نصيبك' : 'نصيب سلّوم',
                    fit: CardFit.hug,
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_luck.emoji, style: const TextStyle(fontSize: 76, height: 1.2)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _luck.label,
                            textDirection: _luck.label.startsWith('+') ? TextDirection.ltr : null,
                            style: AppText.logo.copyWith(fontSize: 50, height: 1.35, color: SlabLook.deep(good ? _side.color : const Color(0xFF6A6183), .8)),
                          ),
                        ),
                        Text(_what, style: AppText.question.copyWith(fontSize: 21, height: 1.35), textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                ).animate().fadeIn(duration: 100.ms).scale(begin: const Offset(.3, .3), curve: Curves.elasticOut, duration: 900.ms),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottom(WheelSet set) => Positioned(
    left: 22,
    right: 22,
    bottom: set.bars.bottom + 12,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_stage == _Stage.shown)
          HostRow(mood: _mood, line: _line, size: set.host).animate().fadeIn(duration: 250.ms).slideY(begin: .4, curve: Curves.easeOutCubic)
        else
          AnimatedOpacity(
            opacity: _stage == _Stage.waiting ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: set.bubble),
              child: SpeechBubble(text: _line, fromAbove: true, maxWidth: 400, delay: const Duration(milliseconds: 900)),
            ).animate(delay: 800.ms).fadeIn(duration: 200.ms).scaleXY(begin: .5, alignment: Alignment.topCenter, curve: Curves.easeOutBack),
          ),
        const SizedBox(height: 10),
        SizedBox(
          height: 66,
          child: switch (_stage) {
            _Stage.waiting when _side == Side.me => BigButton(
              label: 'لفّ العجلة!',
              color: AppColors.coral,
              height: 60,
              shine: true,
              onPressed: _go,
            ).animate(delay: 700.ms).fadeIn().slideY(begin: .5),
            _Stage.shown => BigButton(
              label: 'الجولة الجاية',
              icon: Icons.arrow_forward_rounded,
              height: 60,
              onPressed: _solo.afterLuck,
            ).animate(delay: 500.ms).fadeIn().slideY(begin: .5),
            _ => null,
          },
        ),
      ],
    ),
  );
}

/// What is on a slice of the wheel.
class LuckPicture extends StatelessWidget {
  const LuckPicture(this.luck, {super.key});
  final Luck luck;

  @override
  Widget build(BuildContext context) {
    final points = luck.label.startsWith('+');
    return SizedBox.square(
      dimension: WheelRing.pictureSize,
      child: FittedBox(
        child: points
            ? Text(
                luck.label,
                textDirection: TextDirection.ltr,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  fontFamily: AppFonts.display,
                  fontSize: 72,
                  height: 1.2,
                  color: AppColors.cream,
                  shadows: [
                    Shadow(color: Color(0xFF2A0F3A), offset: Offset(0, 4)),
                    Shadow(color: Color(0xFF2A0F3A), blurRadius: 6),
                  ],
                ),
              )
            : Text(luck.emoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 100, height: 1.2)),
      ),
    );
  }
}
