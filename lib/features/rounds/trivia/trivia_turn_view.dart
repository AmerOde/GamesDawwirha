import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../content/question_bank.dart';
import '../../../content/release/content_control.dart';
import '../../../core/numbers.dart';
import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../../../game/game_controller.dart';
import '../../../game/models.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/big_button.dart';
import '../../../widgets/countdown_ring.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/flip_card.dart';
import '../../../widgets/game_icon.dart';
import '../../../widgets/juice.dart';
import '../../../widgets/night_background.dart';
import '../../../widgets/player_avatar.dart';
import '../../../widgets/show_title.dart';
import '../../host/host_lines.dart';
import '../../host/salloum.dart';
import '../dialect/dialect_lines.dart';
import '../registry.dart';
import '../round_widgets.dart';
import 'trivia_lines.dart';
import 'trivia_round.dart';

enum _Phase { closed, answering, revealed }

/// One trivia turn: flip the card, beat the clock, pick an answer. Also
/// plays تحدي اللهجات: the card plays a clip, and the choices are dialects.
class TriviaTurnView extends ConsumerStatefulWidget {
  const TriviaTurnView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<TriviaTurnView> createState() => _TriviaTurnViewState();
}

class _TriviaTurnViewState extends ConsumerState<TriviaTurnView> {
  final _timer = CountdownController();
  late final Player _player = widget.game.currentPlayer;
  late final TriviaItem _q = widget.game.trivia!;
  late final List<String> _options = [_q.answer, ..._q.wrong]..shuffle();

  _Phase _phase = _Phase.closed;
  String? _picked;
  int _gained = 0;
  bool _fast = false;

  // Juice: the shake on a miss, the red rim in the last seconds, and the
  // points flying from the answer to the player's score.
  final _shake = ShakeController();
  bool _urgent = false;
  final _chipKey = GlobalKey();
  late final Map<String, GlobalKey> _tileKeys = {for (final o in _options) o: GlobalKey()};
  late final int _scoreBefore = widget.game.scoreOf(_player);
  bool _landed = false;
  HostMood _mood = HostMood.normal;
  late final bool _golden = widget.game.golden;
  late String _line = _golden ? HostLines.pick(TriviaLines.golden, _player.name) : HostLines.pick(TriviaLines.tapToFlip);

  /// تحدي اللهجات: the clip is heard, unless the sound is off, then the
  /// sentence is shown instead.
  late final bool _listen = _q.audio != null && !Sfx.instance.muted;
  AudioPlayer? _audio;

  Future<void> _play() async {
    final clip = _q.audio;
    if (clip == null) return;
    try {
      final a = _audio ??= AudioPlayer();
      await a.stop();
      final content = ref.read(contentProvider), path = 'assets/$clip';
      final came = content.has(path);
      await a.play(came ? BytesSource(Uint8List.sublistView(await content.load(path)), mimeType: 'audio/mpeg') : AssetSource(clip));
    } catch (e) {
      debugPrint('clip $clip failed: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    if (_golden) Sfx.instance.play(Sound.drumroll);
  }

  @override
  void dispose() {
    if (_golden) Sfx.instance.stop(Sound.drumroll);
    _shake.dispose();
    _audio?.dispose();
    super.dispose();
  }

  void _onFlipped() {
    if (_golden) Sfx.instance.stop(Sound.drumroll);
    setState(() {
      _phase = _Phase.answering;
      _mood = HostMood.thinking;
      _line = _q.audio != null ? HostLines.pick(DialectLines.listen, _player.name) : 'يلا يا ${_player.name}… الساعة تمشي ⏳';
    });
    if (_listen) _play();
    _timer.start();
  }

  void _answer(String option) {
    if (_phase != _Phase.answering) return;
    _timer.stop();
    final right = option == _q.answer;
    final points = ref.read(gameProvider.notifier).recordTrivia(correct: right, secondsLeft: _timer.secondsLeft, millis: _timer.elapsedMs);
    setState(() {
      _phase = _Phase.revealed;
      _urgent = false;
      _picked = option;
      if (right) {
        _gained = points;
        _fast = _timer.secondsLeft >= widget.game.triviaSeconds - PartyNumbers.triviaFast;
        _mood = HostMood.thumbsUp;
        _line = HostLines.pick(TriviaLines.correct);
      } else {
        _mood = _q.religious ? HostMood.normal : HostMood.sarcastic;
        _line = HostLines.pick(_q.religious ? TriviaLines.wrongGentle : TriviaLines.wrong);
      }
    });
    _tellFact();
    if (right) {
      Sfx.instance
        ..play(Sound.correct)
        ..medium();
      WidgetsBinding.instance.addPostFrameCallback((_) => _celebrate(option, points));
    } else {
      Sfx.instance
        ..play(Sound.wrong)
        ..heavy();
      _shake.shake();
    }
  }

  /// Sparks burst out of the right answer, and its points fly up into the
  /// player's score, which ticks over when they land.
  void _celebrate(String option, int points) {
    if (!mounted) return;
    final from = Juice.centerOf(_tileKeys[option]!);
    final to = Juice.centerOf(_chipKey);
    if (from != null) {
      Juice.burst(context, from, colors: _golden ? const [AppColors.gold, AppColors.cream, AppColors.orange] : null, count: _golden ? 30 : 18);
      if (points > 0) Juice.flyText(context, from, '+$points', to: to, color: AppColors.gold);
    }
    Future<void>.delayed(const Duration(milliseconds: 1050), () {
      if (!mounted) return;
      setState(() => _landed = true);
      Sfx.instance
        ..play(Sound.pop)
        ..light();
    });
  }

  /// A beat after the reaction, سلّوم shares the question's «تعرف؟» fact.
  void _tellFact() {
    final fact = _q.fact;
    if (fact == null) return;
    Future<void>.delayed(const Duration(milliseconds: 1800), () {
      if (!mounted || _phase != _Phase.revealed) return;
      setState(() {
        _mood = HostMood.pointing;
        _line = _q.audio != null ? '📖 $fact' : '💡 تعرف؟ $fact';
      });
    });
  }

  void _timeUp() {
    if (_phase != _Phase.answering) return;
    ref.read(gameProvider.notifier).recordTrivia(correct: false, secondsLeft: null, millis: _timer.elapsedMs);
    _shake.shake(.7);
    setState(() {
      _phase = _Phase.revealed;
      _urgent = false;
      _mood = _q.religious ? HostMood.thinking : HostMood.angry;
      _line = HostLines.pick(_q.religious ? TriviaLines.timeUpGentle : TriviaLines.timeUp);
    });
    _tellFact();
  }

  void _next() => ref.read(gameProvider.notifier).endTurn();

  String get _nextLabel {
    final g = widget.game;
    if (!g.isLastTurn) return 'اللي بعده';
    return g.isLastRound ? 'شوف الفايز 👑' : 'النتائج 📊';
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return Material(
      type: MaterialType.transparency,
      child: NightBackground(
        scene: const TriviaRound().scene,
        veil: SceneVeil.strong,
        child: Shaker(
          controller: _shake,
          flash: AppColors.coral,
          child: Stack(
            fit: StackFit.expand,
            children: [
              DangerEdge(on: _urgent && _phase == _Phase.answering),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Column(
                    children: [
                      const SizedBox(height: 12),
                      TopBar(
                        children: [
                          KeyedSubtree(
                            key: _chipKey,
                            child: _landed
                                ? PlayerChip(
                                    _player,
                                    score: g.scoreOf(_player),
                                    color: AppColors.gold,
                                  ).animate().scaleXY(begin: 1.35, end: 1, curve: Curves.elasticOut, duration: 700.ms)
                                : PlayerChip(_player, score: _scoreBefore),
                          ),
                          InfoChip(text: 'جولة ${g.roundIndex + 1}/${g.roundCount} • دور ${g.turnIndex + 1}/${g.turnOrder.length}'),
                        ],
                      ),
                      const SizedBox(height: 14),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _golden
                            ? Text(
                                '⭐ السؤال الذهبي • النقاط دبل',
                                style: AppText.big.copyWith(color: AppColors.gold),
                              ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1600.ms, color: AppColors.cream)
                            : ScreenTitle(g.round.label, art: g.round.spec.art, size: 30),
                      ),
                      if (g.multiplier > 1) Text('🔥 الجولة الأخيرة: النقاط دبل', style: AppText.small.copyWith(color: AppColors.orange)),
                      SizedBox(height: fitted(context, 8, 24)),
                      // The card, with the timer sitting on its top edge.
                      Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.topCenter,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 40),
                            child: _GoldenGlow(
                              on: _golden,
                              child: FlipCard(
                                height: fitted(context, 205, 250),
                                onFlipped: _onFlipped,
                                front: _CardFront(question: _q, golden: _golden, listen: _listen, revealed: _phase == _Phase.revealed, onReplay: _play),
                              ),
                            ),
                          ),
                          AnimatedOpacity(
                            opacity: _phase == _Phase.closed ? 0 : 1,
                            duration: const Duration(milliseconds: 250),
                            child: CountdownRing(
                              controller: _timer,
                              seconds: g.triviaSeconds,
                              onTimeUp: _timeUp,
                              size: 84,
                              onSecond: (left) {
                                final u = left <= 5 && left > 0;
                                if (u != _urgent) setState(() => _urgent = u);
                              },
                            ),
                          ),
                          if (_phase == _Phase.revealed && _gained > 0 && _fast)
                            Positioned(
                              top: 6,
                              left: 0,
                              child:
                                  Transform.rotate(
                                        angle: -.12,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                                          decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(14)),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const GameIcon(emoji: '⚡', asset: GameArt.lightning, size: 24),
                                              const SizedBox(width: 4),
                                              Text('برق!', style: AppText.big.copyWith(color: AppColors.ink, fontSize: 26)),
                                            ],
                                          ),
                                        ),
                                      )
                                      .animate()
                                      .scale(begin: const Offset(.3, .3), curve: Curves.elasticOut, duration: 700.ms)
                                      .moveY(begin: 20, end: -24, duration: 900.ms, curve: Curves.easeOut),
                            ),
                          if (_phase == _Phase.revealed && _picked == null)
                            Positioned(
                              top: 150,
                              child: Transform.rotate(
                                angle: -.18,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: AppColors.coral, width: 5),
                                    borderRadius: BorderRadius.circular(14),
                                    color: AppColors.cream.withValues(alpha: .9),
                                  ),
                                  child: Text('خلص الوقت!', style: AppText.logo.copyWith(fontSize: 46, color: AppColors.coral)),
                                ),
                              ).animate().scale(begin: const Offset(2.4, 2.4), curve: Curves.easeOutBack, duration: 380.ms).fadeIn(),
                            ),
                        ],
                      ),
                      SizedBox(height: fitted(context, 14, 22)),
                      Expanded(
                        child: _phase == _Phase.closed
                            ? const Center(
                                child: Text('👆 اكبس على الكرت', style: AppText.big),
                              ).animate(onPlay: (c) => c.repeat(reverse: true)).fadeIn().moveY(begin: 0, end: -8, duration: 700.ms)
                            : _OptionsGrid(
                                options: _options,
                                answer: _q.answer,
                                picked: _picked,
                                revealed: _phase == _Phase.revealed,
                                onPick: _answer,
                                keys: _tileKeys,
                              ),
                      ),
                      const SizedBox(height: 6),
                      HostRow(mood: _mood, line: _line, size: fitted(context, 92, 104)),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 66,
                        child: _phase == _Phase.revealed
                            ? BigButton(
                                label: _nextLabel,
                                icon: g.isLastTurn ? null : Icons.arrow_forward_rounded,
                                color: g.isLastTurn ? AppColors.gold : AppColors.orange,
                                textColor: g.isLastTurn ? AppColors.ink : Colors.white,
                                height: 60,
                                onPressed: _next,
                              ).animate().fadeIn(duration: 200.ms).slideY(begin: .6, curve: Curves.easeOutBack)
                            : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A pulsing gold halo around the golden question's card.
class _GoldenGlow extends StatelessWidget {
  const _GoldenGlow({required this.on, required this.child});
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!on) return child;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: AppColors.gold.withValues(alpha: .55), blurRadius: 34, spreadRadius: 4)],
      ),
      child: child,
    ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.015, duration: 900.ms);
  }
}

class _CardFront extends StatelessWidget {
  const _CardFront({required this.question, this.golden = false, this.listen = false, this.revealed = false, this.onReplay});
  final TriviaItem question;
  final bool golden;

  /// The question is a clip to hear: a replay button until the answer is out,
  /// then the sentence itself.
  final bool listen;
  final bool revealed;
  final VoidCallback? onReplay;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 52, 22, 14),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(color: AppColors.turquoise.withValues(alpha: .18), borderRadius: BorderRadius.circular(12)),
                child: Text(question.categoryLabel, style: AppText.small.copyWith(color: const Color(0xFF0E7C70))),
              ),
              if (golden) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    '⭐ ×2',
                    textDirection: TextDirection.ltr,
                    style: AppText.small.copyWith(color: AppColors.ink),
                  ),
                ),
              ],
            ],
          ),
          Expanded(
            child: Middle(
              children: [
                if (listen && !revealed)
                  _ReplayButton(onTap: onReplay)
                else ...[
                  if (question.audio != null) Text('من وين هاللهجة؟', style: AppText.small.copyWith(color: const Color(0xFF0E7C70))),
                  Text(question.text, style: AppText.question, textAlign: TextAlign.center),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A big round play button: hear the clip again.
class _ReplayButton extends StatelessWidget {
  const _ReplayButton({this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap ?? () {},
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.turquoise,
              boxShadow: [BoxShadow(color: AppColors.turquoise.withValues(alpha: .5), blurRadius: 18, spreadRadius: 2)],
            ),
            child: const Icon(Icons.volume_up_rounded, color: Colors.white, size: 42),
          ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.07, duration: 700.ms, curve: Curves.easeInOut),
          const SizedBox(height: 8),
          Text('من وين هاللهجة؟ • اكبس وعيدها', style: AppText.small.copyWith(color: const Color(0xFF0E7C70))),
        ],
      ),
    );
  }
}

class _OptionsGrid extends StatelessWidget {
  const _OptionsGrid({required this.options, required this.answer, required this.picked, required this.revealed, required this.onPick, required this.keys});

  final Map<String, GlobalKey> keys;

  final List<String> options;
  final String answer;
  final String? picked;
  final bool revealed;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    Widget tile(int i) {
      final o = options[i];
      return Expanded(
        child: _OptionTile(
          key: keys[o],
          text: o,
          state: !revealed
              ? _OptState.idle
              : o == answer
              ? _OptState.correct
              : o == picked
              ? _OptState.wrong
              : _OptState.dim,
          onTap: () => onPick(o),
        ).animate(delay: (80 * i).ms).fadeIn(duration: 200.ms).slideY(begin: .5, curve: Curves.easeOutBack),
      );
    }

    // Two rows that share whatever height the screen has left, so short
    // phones never clip the second row.
    return LayoutBuilder(
      builder: (context, c) {
        final rowH = min((c.maxHeight - 12) / 2, 72.0);
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final r in [0, 2]) ...[
              if (r > 0) const SizedBox(height: 12),
              SizedBox(
                height: rowH,
                child: Row(children: [tile(r), const SizedBox(width: 12), tile(r + 1)]),
              ),
            ],
          ],
        );
      },
    );
  }
}

enum _OptState { idle, correct, wrong, dim }

class _OptionTile extends StatelessWidget {
  const _OptionTile({super.key, required this.text, required this.state, required this.onTap});
  final String text;
  final _OptState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (state) {
      _OptState.idle => (AppColors.cream, AppColors.ink, null),
      _OptState.correct => (AppColors.turquoise, AppColors.ink, Icons.check_circle_rounded),
      _OptState.wrong => (AppColors.coral, Colors.white, Icons.cancel_rounded),
      _OptState.dim => (AppColors.cream.withValues(alpha: .25), AppColors.cream.withValues(alpha: .5), null),
    };
    Widget tile = GestureDetector(
      onTap: state == _OptState.idle ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Color.lerp(bg, Colors.black, .45)!, offset: const Offset(0, 5))],
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, color: fg, size: 24), const SizedBox(width: 6)],
            Flexible(
              child: AnswerText(text, style: AppText.button.copyWith(color: fg, fontSize: 24)),
            ),
          ],
        ),
      ),
    );
    if (state == _OptState.correct) {
      tile = tile.animate().scaleXY(begin: 1, end: 1.08, duration: 160.ms).then().scaleXY(begin: 1.08, end: 1, duration: 200.ms);
    } else if (state == _OptState.wrong) {
      tile = tile.animate().shake(hz: 6, offset: const Offset(8, 0), duration: 450.ms);
    }
    return tile;
  }
}
