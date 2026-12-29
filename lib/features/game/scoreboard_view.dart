import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/gold_panel.dart';
import '../../widgets/score_bar.dart';
import '../../widgets/scroll_shade.dart';
import '../../widgets/show_title.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/night_background.dart';
import '../../widgets/player_avatar.dart';
import '../../widgets/round_progress.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';

/// Standings between rounds, with سلّوم commenting on the leader, the last
/// place or a tie.
class ScoreboardView extends ConsumerStatefulWidget {
  const ScoreboardView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<ScoreboardView> createState() => _ScoreboardViewState();
}

class _ScoreboardViewState extends ConsumerState<ScoreboardView> {
  late final List<Standing> _rows = widget.game.standings;

  /// The scores and ranks as the last scoreboard showed them, so this one can
  /// roll the numbers up and show who climbed. Kept in memory only; the first
  /// round of a night starts from zero.
  static Map<String, (int, int)> _lastShown = {};
  late final Map<String, (int, int)> _before;

  int _rankOf(Standing r) => 1 + _rows.where((o) => o.score > r.score).length;
  late final (String, HostMood) _comment = _pickComment();

  (String, HostMood) _pickComment() {
    final top = _rows.first;
    if (_rows.length == 1) return (HostLines.pick(HostLines.soloRound, top.label), HostMood.happy);
    if (_rows.length > 1 && _rows[1].score == top.score) return (HostLines.pick(HostLines.tie), HostMood.shocked);
    // Alternate between teasing the leader and the last place.
    if (widget.game.roundIndex.isEven || _rows.last.score == top.score) {
      return (HostLines.pick(HostLines.leader, top.label), HostMood.cool);
    }
    // Of several in the last place, nobody knows yet who has to spin.
    final wheel = widget.game.wheelAfterThisRound && _rows[_rows.length - 2].score > _rows.last.score;
    return (HostLines.pick(wheel ? HostLines.lastBeforeWheel : HostLines.last, _rows.last.label), HostMood.sarcastic);
  }

  @override
  void initState() {
    super.initState();
    // Read the last board before this one replaces it.
    _before = widget.game.roundIndex == 0 ? const {} : _lastShown;
    _lastShown = {for (final r in _rows) r.label: (r.score, _rankOf(r))};
    Sfx.instance
      ..play(Sound.correct)
      ..light();
    // A tick as each score finishes rolling, and a cheer for the leader.
    for (var i = 0; i < _rows.length && i < 6; i++) {
      Future<void>.delayed(Duration(milliseconds: 1100 + 150 * i), () {
        if (mounted) Sfx.instance.play(i == 0 ? Sound.pop : Sound.tick);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final best = _rows.first.score == 0 ? 1 : _rows.first.score;
    return NightBackground(
      scene: GameScene.courtyard,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Column(
            children: [
              const SizedBox(height: 18),
              const ScreenTitle('النتائج', art: GameArt.bigTrophy, size: 44).animate().fadeIn().slideY(begin: -.4),
              const SizedBox(height: 6),
              RoundProgress(current: g.roundIndex, total: g.roundCount, allDone: true),
              const SizedBox(height: 14),
              // Alone, the one bar below says it all.
              if (_rows.length > 1) _Stats(rows: _rows).animate(delay: 200.ms).fadeIn().slideY(begin: -.2),
              const SizedBox(height: 14),
              Expanded(
                child: ScrollShade(
                  child: ListView.separated(
                    itemCount: _rows.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final r = _rows[i];
                      final rank = _rankOf(r);
                      final before = _before[r.label];
                      return ScoreBar(
                        rank: rank,
                        from: before?.$1 ?? 0,
                        climbed: before != null && rank < before.$2,
                        emoji: r.emoji,
                        avatar: r.avatar,
                        name: r.label,
                        color: r.color,
                        score: r.score,
                        fraction: r.score / best,
                        leader: r.score == _rows.first.score && r.score > 0,
                        delay: 150 * i,
                      ).animate(delay: (120 * i).ms).fadeIn().slideX(begin: -.2, curve: Curves.easeOutBack);
                    },
                    padding: const EdgeInsets.only(bottom: 20),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Salloum(mood: _comment.$2, size: 100),
                  const SizedBox(width: 6),
                  Expanded(
                    child: SpeechBubble(text: _comment.$1, maxWidth: 400, delay: 650.ms),
                  ),
                ],
              ).animate(delay: 600.ms).fadeIn(),
              const SizedBox(height: 12),
              g.wheelAfterThisRound
                  ? BigButton(label: 'عجلة الحكم!', sign: GameArt.wheel, color: AppColors.coral, onPressed: () => ref.read(gameProvider.notifier).afterScores())
                  : g.duelAfterThisRound
                  ? BigButton(label: 'وقت الثأر!', sign: GameArt.duel, color: AppColors.coral, onPressed: () => ref.read(gameProvider.notifier).afterScores())
                  : BigButton(label: 'الجولة الجاية', icon: Icons.arrow_forward_rounded, onPressed: () => ref.read(gameProvider.notifier).afterScores()),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.rows});
  final List<Standing> rows;

  @override
  Widget build(BuildContext context) {
    final top = rows.first;
    final tie = rows.length > 1 && rows[1].score == top.score;
    return Row(
      children: [
        Expanded(
          child: StatTile(
            icon: '👑',
            art: GameArt.crown,
            label: tie ? 'تعادل' : 'المتصدر',
            value: tie ? '🤝' : null,
            content: tie ? null : PlayerAvatar(emoji: top.emoji, avatar: top.avatar, color: top.color, size: 34),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StatTile(icon: '🏆', art: GameArt.trophy, label: 'أعلى نقاط', value: '${top.score}'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StatTile(head: _Faces(rows.take(3).toList()), label: rows.any((r) => r.players.length > 1) ? 'الفرق' : 'اللاعبين', value: '${rows.length}'),
        ),
      ],
    );
  }
}

/// A few of them, one behind the other.
class _Faces extends StatelessWidget {
  const _Faces(this.rows);
  final List<Standing> rows;

  static const _size = 28.0, _step = 19.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _size + _step * (rows.length - 1),
    height: _size,
    child: Stack(
      children: [
        for (final (i, r) in rows.indexed.toList().reversed)
          PositionedDirectional(
            start: i * _step,
            child: PlayerAvatar(emoji: r.emoji, avatar: r.avatar, color: r.color, size: _size),
          ),
      ],
    ),
  );
}
