import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../game/models.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/juice.dart';
import '../../widgets/pause_scope.dart';
import '../../widgets/player_avatar.dart';
import '../host/salloum.dart';

/// سلّوم with a speech bubble, the bubble animating when the line changes.
/// It is never much taller than he is: a long line gets smaller letters
/// instead of pushing the screen away.
class HostRow extends StatelessWidget {
  const HostRow({super.key, required this.mood, required this.line, this.size = 100});
  final HostMood mood;
  final String line;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: size * 1.4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Salloum(mood: mood, size: size),
          const SizedBox(width: 6),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.bottomStart,
              heightFactor: 1,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (c, a) => ScaleTransition(scale: a, alignment: Alignment.bottomRight, child: c),
                child: SpeechBubble(key: ValueKey(line), text: line, maxWidth: 400),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A player in the top bar: who it is and, with [score], their points.
///
/// Whoever has a portrait is known by it everywhere. The emoji they also have
/// is only kept for when they switch, and shows nowhere: here as in [faceIn].
class PlayerChip extends StatelessWidget {
  const PlayerChip(this.player, {super.key, this.score, this.color});
  final Player player;
  final int? score;

  /// The frame, when it is not in the player's own color.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final text = score == null ? player.name : '${player.name} • $score';
    final frame = color ?? player.color;
    return player.avatar == null
        ? InfoChip(text: '${player.emoji} $text', color: frame)
        : InfoChip(text: text, color: frame, picture: _face(player, InfoChip.pictureSize));
  }
}

/// The round in the top bar, with its picture.
class RoundChip extends StatelessWidget {
  const RoundChip(this.round, {super.key, required this.art, this.color = Colors.white24});
  final RoundType round;
  final String art;
  final Color color;

  @override
  Widget build(BuildContext context) => InfoChip(
    text: round.label,
    color: color,
    picture: GameIcon(emoji: round.emoji, asset: art, size: InfoChip.pictureSize / 1.2),
  );
}

/// [player]'s face inside a line of text, a portrait [size] across.
InlineSpan faceIn(Player player, {required double size}) =>
    player.avatar == null ? TextSpan(text: player.emoji) : WidgetSpan(alignment: PlaceholderAlignment.middle, child: _face(player, size));

Widget _face(Player p, double size) => PlayerAvatar(emoji: p.emoji, avatar: p.avatar, color: p.color, size: size);

/// The row at the top of a turn. When it gets too wide, with a long name on a
/// small phone, all of it gets smaller instead of running off the edge.
class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, c) => FittedBox(
      fit: BoxFit.scaleDown,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: c.maxWidth),
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.spaceBetween, spacing: 8, children: children),
      ),
    ),
  );
}

/// "سلّم الجوال لـ…" inside a group round (secret voting and the like).
class HandOffPanel extends StatelessWidget {
  const HandOffPanel({super.key, required this.player, required this.onReady, this.team, this.hint, this.title = 'سلّم الجوال لـ'});

  final Player player;
  final Team? team;
  final String title;
  final String? hint;
  final VoidCallback onReady;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // A little above the middle, away from the button.
        Expanded(
          child: Middle(
            alignment: const Alignment(0, -.2),
            children: [
              Text(title, style: AppText.big).animate().fadeIn().slideY(begin: -.4),
              const SizedBox(height: 16),
              Stack(
                alignment: Alignment.center,
                children: [
                  // The player's own color, shining out behind them.
                  SizedBox.square(
                    dimension: 140,
                    child: OverflowBox(maxWidth: 280, maxHeight: 280, child: SunRays(size: 280, color: player.color)),
                  ).animate().fadeIn(duration: 500.ms),
                  PlayerAvatar(
                    emoji: player.emoji,
                    avatar: player.avatar,
                    color: player.color,
                    size: 140,
                    glow: true,
                  ).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 900.ms),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                child: Text(player.name, style: AppText.logo.copyWith(fontSize: 60, color: player.color)),
              ).animate(delay: 200.ms).fadeIn().scale(begin: const Offset(.6, .6), curve: Curves.easeOutBack),
              if (team != null) InfoChip(text: '${team!.emoji} ${team!.label}', color: team!.color),
              if (hint != null) ...[
                const SizedBox(height: 14),
                Text(
                  hint!,
                  style: AppText.body.copyWith(color: AppColors.sand),
                  textAlign: TextAlign.center,
                ).animate(delay: 400.ms).fadeIn(),
              ],
            ],
          ),
        ),
        BigButton(label: 'أنا ${player.name}، جاهز!', color: AppColors.turquoise, textColor: AppColors.ink, onPressed: onReady),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// A full-screen 3… 2… 1… before something starts.
class CountdownSplash extends StatefulWidget {
  const CountdownSplash({super.key, required this.onDone, this.from = 3, this.caption, this.builder});
  final VoidCallback onDone;
  final int from;
  final String? caption;

  /// Shows the number in a way of its own.
  final Widget Function(BuildContext, int n)? builder;

  @override
  State<CountdownSplash> createState() => _CountdownSplashState();
}

class _CountdownSplashState extends State<CountdownSplash> with PausableState {
  late int _n = widget.from;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _beat();
    release();
  }

  @override
  void release() => _t = Timer.periodic(const Duration(milliseconds: 850), (_) {
    if (_n <= 1) {
      _t?.cancel();
      widget.onDone();
      return;
    }
    setState(() => _n--);
    _beat();
  });

  @override
  bool get running => _t?.isActive ?? false;
  @override
  void hold() => _t?.cancel();

  void _beat() => Sfx.instance
    ..play(Sound.tickUrgent)
    ..light();

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.builder case final own?) return own(context, _n);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.caption != null) Text(widget.caption!, style: AppText.big.copyWith(color: AppColors.sand)),
          Text(
            '$_n',
            key: ValueKey(_n),
            style: AppText.logo.copyWith(fontSize: 180, color: AppColors.gold, height: 1.2),
          ).animate().scale(begin: const Offset(2.2, 2.2), end: const Offset(1, 1), duration: 380.ms, curve: Curves.easeOutBack).fadeIn(duration: 160.ms),
        ],
      ),
    );
  }
}

/// The label for the button that ends the last step of a round.
String roundEndLabel(GameState g) => g.isLastRound ? 'شوف الفايز 👑' : 'النتائج 📊';

/// A tappable player chip used to vote or to pick who answered first.
class PlayerPick extends StatelessWidget {
  const PlayerPick({super.key, required this.player, required this.onTap, this.selected = false, this.dim = false, this.size = 64});
  final Player player;
  final VoidCallback? onTap;
  final bool selected;
  final bool dim;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: selected ? player.color.withValues(alpha: .35) : Colors.white.withValues(alpha: dim ? .03 : .08),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: selected ? player.color : Colors.white12, width: selected ? 3 : 2),
        ),
        child: Opacity(
          opacity: dim ? .35 : 1,
          child: LayoutBuilder(
            builder: (_, cell) {
              // In a narrow cell a name of two words takes two lines.
              final narrow = cell.maxWidth < 72;
              return Center(
                child: ShrinkToFit(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PlayerAvatar(emoji: player.emoji, avatar: player.avatar, color: player.color, size: size, ring: selected ? AppColors.gold : null),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          narrow ? player.name.replaceFirst(' ', '\n') : player.name,
                          style: AppText.body.copyWith(fontSize: 18, height: narrow ? 1.15 : null),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// An answer on its button. A long one takes two lines, not tiny letters.
class AnswerText extends StatelessWidget {
  const AnswerText(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => text.length > 14
      ? FitText(text, style: style.copyWith(fontSize: style.fontSize! * .85, height: 1.2))
      : FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, style: style),
        );
}

/// Lays player chips out in a grid that fits 2–10 players on short screens.
class PlayerGrid extends StatelessWidget {
  const PlayerGrid({super.key, required this.players, required this.itemBuilder});
  final List<Player> players;
  final Widget Function(Player p, double avatar) itemBuilder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 10.0;
        int rows(int cols) => (players.length / cols).ceil();
        double high(int cols) => (c.maxHeight - gap * (rows(cols) - 1)) / rows(cols);
        var cols = players.length <= 4 ? 2 : 3;
        // A big group on a short screen: more to a row, before the rows get too
        // low for a face and a name.
        for (var more = cols + 1; more <= 5 && high(cols) < 76; more++) {
          if (rows(more) < rows(cols)) cols = more;
        }
        final cellW = (c.maxWidth - gap * (cols - 1)) / cols;
        final cellH = min(high(cols), 150.0);
        final avatar = (cellH - 56).clamp(30.0, 72.0);
        return Center(
          child: Wrap(
            spacing: gap,
            runSpacing: gap,
            alignment: WrapAlignment.center,
            children: [
              for (final (i, p) in players.indexed)
                SizedBox(
                  width: cellW,
                  height: cellH,
                  child: itemBuilder(p, avatar),
                ).animate(delay: (50 * i).ms).fadeIn(duration: 200.ms).scale(begin: const Offset(.8, .8), curve: Curves.easeOutBack),
            ],
          ),
        );
      },
    );
  }
}
