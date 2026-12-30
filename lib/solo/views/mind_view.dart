import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/items.dart';
import '../../core/numbers.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart';
import '../../harbouq/scene/prop.dart';
import '../../widgets/art_image.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/ink_stamp.dart';
import '../../widgets/juice.dart';
import '../../widgets/show_card.dart';
import '../../widgets/slab.dart';
import '../solo_game.dart';
import '../solo_lines.dart';
import '../solo_record.dart';
import '../solo_widgets.dart';

enum _At {
  /// He is still writing down what he believes.
  thinking,
  open,

  /// One is picked, and nobody knows yet what the other one says.
  picked,
  shown,
}

/// أقرا أفكارك: in turns, one picks and the other has to know what it was. What
/// سلّوم finds out about the player he remembers for the next evenings.
class MindView extends ConsumerStatefulWidget {
  const MindView({super.key});

  @override
  ConsumerState<MindView> createState() => _MindViewState();
}

class _MindViewState extends ConsumerState<MindView> with SoloTable {
  late final List<PairItem> _pairs = solo.drawPairs();
  late PairItem _p;

  _At _at = _At.thinking;

  /// What the player pressed, and what سلّوم guessed or takes himself.
  int? _mine;
  late int _his;

  // New for every pair: the last one is still on its way out when it comes.
  var _sides = [GlobalKey(), GlobalKey()];

  int get _step => game.marks.length - (_at == _At.shown ? 1 : 0);
  bool get _last => _step == _pairs.length - 1;

  /// Whether it is him who reads the player's mind.
  bool get _reading => _step.isEven;
  bool get _hit => _mine == _his;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  void _begin() {
    _at = _At.thinking;
    _mine = null;
    _sides = [GlobalKey(), GlobalKey()];
    _p = _pairs[game.marks.length];
    if (!_reading) {
      _his = _p.his;
      say(SoloLines.guessMe, HostMood.cool);
      return later(700, () => setState(() => _at = _At.open));
    }
    _his = solo.mind.guess(_p, ref.read(soloRecordProvider).traits);
    tell('هممم… لا تتحرّك 🔮', HostMood.thinking);
    later(1350, () {
      Sfx.instance
        ..play(Sound.stamp)
        ..medium();
      setState(() => _at = _At.open);
      // What he says he sees is not always what he wrote.
      final rnd = solo.mind.rnd, told = rnd.nextDouble() < .65 ? _his : 1 - _his;
      rnd.nextBool()
          ? say(SoloLines.sealed, HostMood.cheeky)
          : say([for (final l in SoloLines.hint) l.replaceAll('{side}', _p.sides[told].text)], HostMood.wink);
    });
  }

  void _pick(int side) {
    if (_at != _At.open) return;
    Sfx.instance
      ..play(Sound.pop)
      ..medium();
    setState(() {
      _mine = side;
      _at = _At.picked;
    });
    tell('…', HostMood.thinking);
    later(900, _show);
  }

  void _show() {
    // Whoever had to know it gets the points when they did.
    final mine = _hit != _reading;
    setState(() => _at = _At.shown);
    final from = Juice.centerOf(_sides[_his]);
    pay(mine: mine ? SoloNumbers.mindPoints : 0, his: mine ? 0 : SoloNumbers.mindPoints, from: from, hisFrom: from);
    Sfx.instance.play(mine ? Sound.correct : Sound.wrong);
    if (mine) {
      Sfx.instance.medium();
    } else {
      shake.shake(.7);
    }
    say(
      _reading ? (_hit ? SoloLines.knewYou : SoloLines.missedYou) : (_hit ? SoloLines.youKnowMe : SoloLines.youDontKnowMe),
      _reading ? (_hit ? HostMood.laughing : HostMood.shocked) : (_hit ? HostMood.facepalm : HostMood.celebrating),
    );
    if (_reading) {
      final side = _p.sides[_mine!];
      ref.read(soloRecordProvider.notifier).update((r) => r.learned(side));
      later(2100, () => tell(side.says, HostMood.sarcastic));
    } else {
      later(2100, () => tell(_p.why, HostMood.cool));
    }
  }

  void _next() => setState(() => onTheTable(_begin));

  @override
  Widget build(BuildContext context) => table(
    button: _at == _At.shown ? nextButton(last: _last, onNext: _next) : null,
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 360),
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: a.drive(Tween(begin: const Offset(-.12, 0), end: Offset.zero)),
          child: child,
        ),
      ),
      child: Column(
        key: ValueKey(_p.id),
        children: [
          SizedBox(height: fitted(context, 16, 26)),
          SizedBox(height: fitted(context, 158, 186), child: _question()),
          SizedBox(height: fitted(context, 26, 36)),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [for (var i = 0; i < 2; i++) Expanded(child: _side(i))],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ),
    ),
  );

  Widget _question() => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.bottomCenter,
    children: [
      TopicCard(
        color: _reading ? SoloRound.mind.color : Side.him.color,
        label: _reading ? 'سلّوم يقرا أفكارك' : 'وش يختار سلّوم؟',
        art: GameArt.brain,
        artHigh: 66,
        padding: EdgeInsets.fromLTRB(12, 4, 12, _reading ? 24 : 6),
        child: Middle(
          children: [Text(_p.ask, style: AppText.question.copyWith(fontSize: 27, height: 1.35), textAlign: TextAlign.center)],
        ),
      ),
      if (_reading) Positioned(bottom: -24, child: _envelope()),
    ],
  );

  /// Where what he wrote down is, until it is shown.
  Widget _envelope() {
    if (_at == _At.shown) return const SizedBox.shrink();
    final sealed = _at != _At.thinking;
    final picture = ArtImage(Prop.envelope.asset, height: 74);
    return sealed
        ? Transform.rotate(
            angle: -.06,
            child: picture,
          ).animate(key: const ValueKey('sealed')).scale(begin: const Offset(1.9, 1.9), curve: Curves.easeInCubic, duration: 230.ms).fadeIn(duration: 120.ms)
        : Slab(
            look: SlabLook.night,
            radius: 18,
            depth: 3,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Text('✍️ يكتب توقّعه…', style: AppText.button.copyWith(fontSize: 17, color: AppColors.cream)),
          ).restless((a) => a.scaleXY(begin: .97, end: 1.04, duration: 420.ms, curve: Curves.easeInOut));
  }

  Widget _side(int i) {
    final side = _p.sides[i], on = _mine == i, shown = _at == _At.shown, passed = _at != _At.open && _at != _At.thinking && !on && !(shown && _his == i);
    final prop = Prop.seen(side.emoji);
    return Stack(
      key: _sides[i],
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        AnimatedScale(
          scale: on && !shown ? 1.05 : (passed ? .94 : 1),
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutBack,
          child: AnimatedOpacity(
            opacity: passed ? .55 : 1,
            duration: const Duration(milliseconds: 200),
            child: PressSlab(
              onTap: _at == _At.open ? () => _pick(i) : null,
              quiet: true,
              look: SlabLook.paper,
              rim: on ? AppColors.gold : null,
              radius: 26,
              depth: 8,
              padding: const EdgeInsets.fromLTRB(10, 14, 10, 8),
              child: Column(
                children: [
                  Expanded(
                    flex: 5,
                    child: Center(
                      child: prop != null
                          ? ArtImage(prop.asset, height: 120)
                          : FittedBox(child: Text(side.emoji, style: const TextStyle(fontSize: 82, height: 1.2))),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    flex: 4,
                    child: Center(
                      child: FitText(side.text, style: AppText.button.copyWith(fontSize: 24, height: 1.3, color: AppColors.ink)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (on)
          PositionedDirectional(
            top: -14,
            start: -8,
            child: SideFace(game, Side.me, size: 50).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 700.ms),
          ),
        if (shown && _his == i) ...[
          PositionedDirectional(
            top: -14,
            end: -8,
            child: SideFace(
              game,
              Side.him,
              size: 50,
            ).animate().scale(begin: const Offset(2.6, 2.6), curve: Curves.easeOutBack, duration: 420.ms).fadeIn(duration: 120.ms),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: const Alignment(0, -.14),
                child: Transform.rotate(
                  angle: -.12,
                  child: FittedBox(fit: BoxFit.scaleDown, child: _verdict()),
                ).animate(delay: 260.ms).fadeIn(duration: 80.ms).scale(begin: const Offset(2.4, 2.4), curve: Curves.easeIn, duration: 200.ms),
              ),
            ),
          ),
        ],
      ],
    ).animate(delay: (110 * i + 80).ms).fadeIn(duration: 200.ms).slideY(begin: .25, curve: Curves.easeOutBack, duration: 420.ms);
  }

  Widget _verdict() {
    final words = _reading ? (_hit ? 'عرفك!' : 'خدعته!') : (_hit ? 'عرفته!' : 'ما عرفته!');
    return InkStamp(words, size: 34, ink: _hit != _reading ? InkStamp.green : InkStamp.red);
  }
}
