import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/theme.dart';
import '../features/game/winner_show.dart';
import '../features/host/host_lines.dart';
import '../features/host/salloum.dart';
import '../features/rounds/round_widgets.dart';
import '../game/game_controller.dart' show Standing;
import '../widgets/big_button.dart';
import '../widgets/fit.dart';
import '../widgets/game_icon.dart';
import '../widgets/game_icon_button.dart';
import '../widgets/round_progress.dart';
import '../widgets/score_bar.dart';
import '../widgets/scroll_shade.dart';
import '../widgets/show_title.dart';
import 'room_faces.dart';
import 'room_pieces.dart';
import 'room_state.dart';

/// How everyone stands after a round.
class RoomScores extends StatelessWidget {
  const RoomScores({super.key, required this.s, required this.before, required this.isHost, this.onNext});
  final RoomState s;

  /// The points by player when the last round was over. Empty when this phone
  /// wasn't there.
  final Map<String, int> before;
  final bool isHost;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final last = s.round + 1 >= s.plan.length, rows = s.standings, top = rows.first;
    final tie = rows.length > 1 && rows[1].score == top.score;
    int was(RoomPlayer p) => before[p.id] ?? p.score;
    int rank(int score, int Function(RoomPlayer) of) => 1 + rows.where((o) => of(o) > score).length;
    return Column(
      children: [
        const SizedBox(height: 10),
        const ScreenTitle('النتائج', art: GameArt.bigTrophy, size: 44).animate().fadeIn().slideY(begin: -.4),
        const SizedBox(height: 6),
        RoundProgress(current: s.round, total: s.plan.length, allDone: true),
        const SizedBox(height: 8),
        Expanded(
          child: ScrollShade(
            child: ListView.separated(
              // The crown of the first one sticks out above.
              padding: const EdgeInsets.only(top: 16, bottom: 14),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final p = rows[i], now = rank(p.score, (o) => o.score);
                return ScoreBar(
                  rank: now,
                  emoji: s.away.contains(p.id) ? '💤' : p.emoji,
                  avatar: s.away.contains(p.id) ? null : p.avatar,
                  name: p.name,
                  color: p.tint,
                  score: p.score,
                  from: was(p),
                  climbed: s.round > 0 && now < rank(was(p), was),
                  fraction: top.score <= 0 ? 0 : p.score / top.score,
                  leader: p.score == top.score && p.score > 0,
                  delay: 150 * i,
                ).animate(delay: (120 * i).ms).fadeIn().slideX(begin: -.2, curve: Curves.easeOutBack);
              },
            ),
          ),
        ),
        HostRow(
          mood: last || tie ? HostMood.shocked : HostMood.happy,
          line: last
              ? 'الجولة الأخيرة خلصت… مين الفايز؟ 🥁'
              : tie
              ? HostLines.tie.first
              : '${top.name} بالصدارة… بس اللعب ما خلص!',
          size: fitted(context, 92, 108),
        ).animate(delay: 500.ms).fadeIn(),
        const SizedBox(height: 10),
        HostGo(
          s: s,
          isHost: isHost,
          label: last ? 'شوف الفايز 👑' : 'الجولة الجاية',
          icon: last ? null : Icons.arrow_forward_rounded,
          gold: last,
          onNext: onNext,
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}

/// The end of a game, with the show that a سهرة on one phone ends with.
class RoomEnd extends StatefulWidget {
  const RoomEnd({super.key, required this.s, required this.onBack, this.onAgain});
  final RoomState s;
  final VoidCallback onBack;

  /// Host only: everyone back to the lobby for another game.
  final VoidCallback? onAgain;

  @override
  State<RoomEnd> createState() => _RoomEndState();
}

class _RoomEndState extends State<RoomEnd> with SingleTickerProviderStateMixin, WinnerShow {
  @override
  late final List<Standing> ranking = [
    for (final (i, p) in widget.s.standings.indexed)
      Standing(label: p.name, emoji: p.emoji, avatar: p.avatar, color: p.tint, score: p.score, players: [asPlayer(p, i)]),
  ];

  String get _line {
    if (!revealed) return 'لحظة صمت… مين الفايز؟ 🥁';
    if (nobody) return 'صفر للكل! الشاي الليلة عليكم كلكم ☕';
    return tie ? 'ما قدرت أفرّق بينكم! 😂' : 'مبروك يا $winnerName! سهرة ولا أحلى 🎉';
  }

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Column(
        children: [
          const SizedBox(height: 4),
          SizedBox(
            height: 58,
            child: Row(
              children: [
                GameIconButton.back(context),
                const SizedBox(width: 6),
                Expanded(child: showTitle),
                const SizedBox(width: 56),
              ],
            ),
          ),
          Expanded(
            child: stage(
              side: 0,
              under: [
                for (final (i, p) in ranking.indexed.skip(podium ? 3 : 0))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ScoreBar.done(p, rank: rankOf(p), best: ranking.first.score),
                  ).animate(delay: (1100 + 130 * i).ms).fadeIn().slideX(begin: -.3, curve: Curves.easeOutBack),
              ],
            ),
          ),
          HostRow(
            mood: !revealed
                ? HostMood.thinking
                : nobody
                ? HostMood.sad
                : HostMood.celebrating,
            line: _line,
            size: fitted(context, 80, 104),
          ),
          const SizedBox(height: 10),
          AnimatedOpacity(opacity: revealed ? 1 : 0, duration: const Duration(milliseconds: 400), child: _buttons()),
          const SizedBox(height: 14),
        ],
      ),
      ...overAll,
    ],
  );

  Widget _buttons() {
    final home = BigButton(
      label: 'ارجع للرئيسية',
      icon: Icons.home_rounded,
      color: const Color(0xFF6A3FC4),
      height: 60,
      onPressed: revealed ? widget.onBack : null,
    );
    if (widget.onAgain == null) {
      return Column(
        spacing: 7,
        children: [
          Text('تبون بعد؟ خلّوا ${widget.s.player(widget.s.hostId)!.name} يضغط «لعبة ثانية»', style: AppText.small, textAlign: TextAlign.center),
          home,
        ],
      );
    }
    return Row(
      spacing: 10,
      children: [
        Expanded(
          flex: 6,
          child: BigButton(label: 'لعبة ثانية', icon: Icons.replay_rounded, shine: revealed, height: 60, onPressed: revealed ? widget.onAgain : null),
        ),
        Expanded(flex: 5, child: home),
      ],
    );
  }
}
