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
import '../../../widgets/answer_slab.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/big_button.dart';
import '../../../widgets/category_look.dart';
import '../../../widgets/countdown_ring.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/flip_card.dart';
import '../../../widgets/game_icon.dart';
import '../../../widgets/ink_stamp.dart';
import '../../../widgets/juice.dart';
import '../../../widgets/medal.dart';
import '../../../widgets/night_background.dart';
import '../../../widgets/player_avatar.dart';
import '../../../widgets/show_card.dart';
import '../../../widgets/show_title.dart';
import '../../../widgets/slab.dart';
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
                      const SizedBox(height: 8),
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
                      SizedBox(height: fitted(context, 8, 14)),
                      _title(g),
                      SizedBox(height: fitted(context, 4, 14)),
                      _card(context, g),
                      SizedBox(height: fitted(context, 16, 24)),
                      Expanded(
                        child: _Answers(options: _options, answer: _q.answer, picked: _picked, phase: _phase, onPick: _answer, keys: _tileKeys),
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

  Widget _title(GameState g) => Column(
    children: [
      if (_golden)
        const ScreenTitle(
          'السؤال الذهبي • النقاط دبل',
          art: GameArt.star,
          size: 28,
        ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.04, duration: 700.ms, curve: Curves.easeInOut)
      else
        ScreenTitle(g.round.label, art: g.round.spec.art, size: 30),
      if (g.multiplier > 1) Text('🔥 الجولة الأخيرة: النقاط دبل', style: AppText.small.copyWith(color: AppColors.orange)),
    ],
  );

  /// The card, with the clock on its upper edge.
  Widget _card(BuildContext context, GameState g) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.topCenter,
    children: [
      if (_golden) const Positioned.fill(child: OverflowBox(maxWidth: 560, maxHeight: 560, child: SunRays(size: 560))),
      Padding(
        padding: const EdgeInsets.only(top: 38),
        child: FlipCard(
          height: fitted(context, 210, 258),
          onFlipped: _onFlipped,
          back: _CardBack(golden: _golden),
          front: _CardFront(question: _q, golden: _golden, listen: _listen, revealed: _phase == _Phase.revealed, onReplay: _play),
        ),
      ),
      AnimatedOpacity(
        opacity: _phase == _Phase.closed ? 0 : 1,
        duration: const Duration(milliseconds: 160),
        child: AnimatedScale(
          scale: _phase == _Phase.closed ? .5 : 1,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutBack,
          child: CountdownRing(
            controller: _timer,
            seconds: g.triviaSeconds,
            onTimeUp: _timeUp,
            size: 88,
            onSecond: (left) {
              final u = left <= 5 && left > 0;
              if (u != _urgent) setState(() => _urgent = u);
            },
          ),
        ),
      ),
      if (_phase == _Phase.revealed && _gained > 0 && _fast)
        Positioned(
          bottom: -14,
          left: -6,
          child: Transform.rotate(angle: -.1, child: const _Flash()).animate().scale(begin: const Offset(.2, .2), curve: Curves.elasticOut, duration: 800.ms),
        ),
      if (_phase == _Phase.revealed && _picked == null)
        // Over the edge of the card, not over the question.
        Positioned(
          bottom: -10,
          child: Transform.rotate(
            angle: -.08,
            child: const InkStamp('خلص الوقت!', size: 36),
          ).animate().scale(begin: const Offset(2.4, 2.4), curve: Curves.easeOutBack, duration: 380.ms).fadeIn(),
        ),
    ],
  );
}

/// What a quick answer gets.
class _Flash extends StatelessWidget {
  const _Flash();

  @override
  Widget build(BuildContext context) => Slab(
    look: SlabLook.gold,
    radius: 16,
    depth: 4,
    padding: const EdgeInsetsDirectional.fromSTEB(6, 0, 12, 0),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const GameIcon(emoji: '⚡', asset: GameArt.lightning, size: 26),
        const SizedBox(width: 4),
        Text('برق!', style: AppText.big.copyWith(color: AppColors.ink, fontSize: 25)),
      ],
    ),
  );
}

/// The colors of the golden question.
const _goldenColor = Color(0xFFE59A14);

class _CardBack extends StatelessWidget {
  const _CardBack({required this.golden});
  final bool golden;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (golden)
        ShowCardBack(
          color: _goldenColor,
          medal: const Medal(
            size: ShowCardBack.size,
            core: SlabLook.violet,
            child: GameIcon(emoji: '⭐', asset: GameArt.star, size: 56),
          ),
        )
      else
        const ShowCardBack(),
      const Align(alignment: Alignment(0, .8), child: _TapHere()),
    ],
  );
}

/// Says what to do with the closed card.
class _TapHere extends StatelessWidget {
  const _TapHere();

  @override
  Widget build(BuildContext context) => Slab(
    look: SlabLook.paper,
    radius: 17,
    depth: 4,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 1),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        const Icon(Icons.touch_app_rounded, size: 22, color: AppColors.cardBack2),
        Text('اكبس على الكرت', style: AppText.big.copyWith(fontSize: 20, color: AppColors.ink)),
      ],
    ),
  ).animate(onPlay: (c) => c.repeat(reverse: true)).moveY(begin: 2, end: -4, duration: 700.ms, curve: Curves.easeInOut);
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
    final look = CategoryLook.of(question.category), color = golden ? _goldenColor : look.color;
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        TopicCard(
          color: color,
          label: CategoryLook.nameIn(question.categoryLabel),
          art: look.art,
          clock: 92,
          child: Middle(
            children: [
              if (listen && !revealed)
                _ReplayButton(onTap: onReplay)
              else ...[
                if (question.audio != null) Text('من وين هاللهجة؟', style: AppText.small.copyWith(color: SlabLook.deep(color, .8))),
                Text(question.text, style: AppText.question.copyWith(fontSize: 30, height: 1.4), textAlign: TextAlign.center),
              ],
            ],
          ),
        ),
        if (golden) PositionedDirectional(bottom: -8, end: -8, child: Medal.text('×2', size: 58)),
      ],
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
          Medal.icon(
            Icons.volume_up_rounded,
            size: 92,
            core: SlabLook.of(AppColors.turquoise, text: Colors.white),
          ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.07, duration: 700.ms, curve: Curves.easeInOut),
          const SizedBox(height: 8),
          Text('من وين هاللهجة؟ • اكبس وعيدها', style: AppText.small.copyWith(color: const Color(0xFF0E7C70))),
        ],
      ),
    );
  }
}

class _Answers extends StatelessWidget {
  const _Answers({required this.options, required this.answer, required this.picked, required this.phase, required this.onPick, required this.keys});

  final Map<String, GlobalKey> keys;

  final List<String> options;
  final String answer;
  final String? picked;
  final _Phase phase;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final closed = phase == _Phase.closed;
    return AnswerGrid(
      count: options.length,
      slab: (i) {
        final o = options[i];
        return AnswerSlab(
              key: keys[o],
              text: o,
              place: i,
              state: switch (phase) {
                _Phase.closed => AnswerState.waiting,
                _Phase.answering => AnswerState.open,
                _Phase.revealed when o == answer => AnswerState.right,
                _Phase.revealed when o == picked => AnswerState.wrong,
                _Phase.revealed => AnswerState.passed,
              },
              onTap: () => onPick(o),
            )
            // They light up one after the other when the card is open.
            .animate(key: ValueKey(closed), delay: (70 * i).ms)
            .fadeIn(begin: closed ? 0 : .4, duration: 180.ms)
            .scaleXY(begin: closed ? 1 : .86, end: 1, duration: 320.ms, curve: Curves.easeOutBack);
      },
    );
  }
}
