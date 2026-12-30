import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/numbers.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/ink_stamp.dart';
import '../../widgets/juice.dart';
import '../../widgets/show_card.dart';
import '../solo_game.dart';
import '../solo_lines.dart';
import '../solo_record.dart';
import '../solo_widgets.dart';
import 'finger_games.dart';

/// حطّ إصبعك against سلّوم: all four games, each once.
class FingerView extends ConsumerStatefulWidget {
  const FingerView({super.key});

  @override
  ConsumerState<FingerView> createState() => _FingerViewState();
}

class _FingerViewState extends ConsumerState<FingerView> with SoloTable {
  late final List<SoloFinger> _games = SoloFinger.values.toList()..shuffle(solo.mind.rnd);
  final _board = GlobalKey();
  bool _over = false;
  Side? _winner;

  int get _step => game.marks.length - (_over ? 1 : 0);
  bool get _last => _step == _games.length - 1;
  SoloFinger get _now => _games[_step];

  /// How often this round was played before, this evening.
  int get _again => game.plan.take(game.index).where((r) => r == SoloRound.finger).length;

  static const _words = {
    SoloFinger.quick: ['إصبعي مسخّن… وإصبعك؟ ⚡', 'لا تطالع إصبعي، طالع اللوحة 😏'],
    SoloFinger.ring: ['ثلاث قبعات، وخاتم واحد… وأنا يدي خفيفة 🎩', 'شوف الخاتم زين، ما بتشوفه بعدين 😏'],
    SoloFinger.five: ['بدون ساعة، ومن راسك… أنا ساعة تمشي ⏱️', 'خمس ثواني. لا أكثر ولا أقل 😌'],
    SoloFinger.bomb: ['أنا وأنت والقنبلة… مين يهرب أول؟ 💣', 'أعصابي حديد. وأعصابك؟ 😎'],
  };

  @override
  void initState() {
    super.initState();
    _begin();
  }

  void _begin() {
    _over = false;
    _winner = null;
    say(_words[_games[game.marks.length]]!, HostMood.cheeky);
  }

  void _end(Side? winner) {
    if (_over) return;
    setState(() {
      _over = true;
      _winner = winner;
    });
    const points = SoloNumbers.fingerPoints;
    final from = Juice.centerOf(_board);
    pay(mine: winner == Side.me ? points : 0, his: winner == Side.him ? points : 0, from: from, hisFrom: from);
    switch (winner) {
      case Side.me:
        Sfx.instance
          ..play(Sound.correct)
          ..medium();
        say(SoloLines.fingerWon, HostMood.sad);
      case Side.him:
        Sfx.instance
          ..play(Sound.wrong)
          ..medium();
        say(SoloLines.fingerLost, HostMood.cool);
      case null:
        Sfx.instance.play(Sound.pop);
        say(SoloLines.fingerNobody, HostMood.puzzled);
    }
  }

  /// Kept, and said when nobody was ever that quick here.
  void _reacted(int ms) {
    final before = ref.read(soloRecordProvider).quickest;
    ref.read(soloRecordProvider.notifier).update((r) => r.reacted(ms));
    if (before != null && ms < before) later(2300, () => tell('🔥 رقمك القياسي الجديد: ${(ms / 1000).toStringAsFixed(2)} ثانية!', HostMood.shocked));
  }

  void _next() => setState(() => onTheTable(_begin));

  @override
  Widget build(BuildContext context) {
    final table_ = FingerTable(game: game, solo: solo, say: tell, onEnd: _end, shake: ([k = 1]) => shake.shake(k));
    return table(
      button: _over ? nextButton(last: _last, onNext: _next, label: 'التحدي الجاي') : null,
      child: Column(
        children: [
          SizedBox(height: fitted(context, 14, 20)),
          _Banner(_now, key: ValueKey(_now)),
          SizedBox(height: fitted(context, 10, 14)),
          Expanded(
            child: Stack(
              key: _board,
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: switch (_now) {
                      SoloFinger.quick => QuickFinger(table_, onMs: _reacted),
                      SoloFinger.ring => RingHats(table_, again: _again),
                      SoloFinger.five => FiveSeconds(table_),
                      SoloFinger.bomb => HoldBomb(table_),
                    },
                  ),
                ),
                if (_over)
                  IgnorePointer(
                    child: Align(
                      alignment: _now.verdict,
                      child: Transform.rotate(
                        angle: -.1,
                        child: InkStamp(
                          switch (_winner) {
                            Side.me => 'فزت!',
                            Side.him => 'سلّوم فاز!',
                            null => 'تعادل!',
                          },
                          size: 44,
                          ink: _winner == Side.me ? InkStamp.green : InkStamp.red,
                        ),
                      ).animate(delay: 150.ms).fadeIn(duration: 80.ms).scale(begin: const Offset(2.4, 2.4), curve: Curves.easeIn, duration: 200.ms),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Which of the games it is, and how it goes.
class _Banner extends StatelessWidget {
  const _Banner(this.now, {super.key});
  final SoloFinger now;

  @override
  Widget build(BuildContext context) => TopicCard(
    color: now.color,
    label: now.label,
    high: 42,
    artHigh: 58,
    picture: GameIcon(emoji: now.emoji, asset: now.art, size: 47),
    fit: CardFit.hug,
    padding: const EdgeInsets.fromLTRB(24, 5, 24, 3),
    // On one line with any letters: the board below needs its room.
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(now.rule, style: AppText.body.copyWith(color: AppColors.ink, fontSize: 17, height: 1.3)),
    ),
  ).animate().fadeIn(duration: 250.ms).slideX(begin: -.15, curve: Curves.easeOutCubic);
}
