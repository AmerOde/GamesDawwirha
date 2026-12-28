import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../core/music.dart';
import '../core/numbers.dart';
import '../core/sfx.dart';
import '../core/telemetry.dart';
import '../core/theme.dart';
import '../features/host/host_lines.dart';
import '../features/host/salloum.dart';
import '../features/rounds/round_widgets.dart';
import '../widgets/player_avatar.dart';
import '../widgets/big_button.dart';
import '../widgets/game_icon.dart';
import '../widgets/background_theme.dart';
import '../widgets/load_failed.dart';
import '../widgets/music_spot.dart';
import '../widgets/night_background.dart';
import 'daily_puzzle.dart';
import '../widgets/game_icon_button.dart';
import '../core/share.dart';
import '../widgets/fit.dart';
import '../widgets/show_title.dart';

/// 🔍 لغز اليوم: read سلّوم's clues, spell the answer from the tiles. The
/// fewer clues, the better; a wrong guess costs a clue.
class DailyScreen extends ConsumerWidget {
  const DailyScreen({super.key, this.now});

  /// Overrides the clock, for tests.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final puzzles = ref.watch(dailyPuzzlesProvider);
    final store = ref.watch(dailyStoreProvider);
    return MusicSpot(
      MusicLevel.low,
      child: Scaffold(
        body: NightBackground(
          scene: GameScene.city,
          veil: SceneVeil.strong,
          child: SafeArea(
            child: switch ((puzzles, store)) {
              (AsyncData(value: final p), AsyncData(value: final s)) => DailyBoard(puzzles: p, store: s, now: now ?? DateTime.now()),
              (AsyncError(), _) || (_, AsyncError()) => LoadFailed(
                onRetry: () => ref
                  ..invalidate(dailyPuzzlesProvider)
                  ..invalidate(dailyStoreProvider),
              ),
              _ => const Center(child: CircularProgressIndicator(color: AppColors.gold)),
            },
          ),
        ),
      ),
    );
  }
}

class DailyBoard extends StatefulWidget {
  const DailyBoard({super.key, required this.puzzles, required this.store, required this.now});
  final List<DailyPuzzle> puzzles;
  final DailyStore store;
  final DateTime now;

  @override
  State<DailyBoard> createState() => _DailyBoardState();
}

class _DailyBoardState extends State<DailyBoard> {
  late final int _day = dayNumber(widget.now);
  late final DailyPuzzle _p = puzzleForDay(widget.puzzles, _day);
  late final DailyAttempt _a = widget.store.stats.attemptFor(_p, _day);
  late final List<String> _tiles = tilesFor(_p, _day);
  late final List<int?> _slots = List.filled(_p.letters.length, null);
  late String _line = _a.done ? '' : HostLines.pick(HostLines.dailyStart);
  HostMood _mood = HostMood.thinking;
  int _shake = 0;

  DailyStats get _stats => widget.store.stats;

  Future<void> _save() => widget.store.save(_stats.record(_a, _day));

  void _tap(int tile) {
    final free = _slots.indexOf(null);
    if (_a.done || free < 0 || _slots.contains(tile)) return;
    Sfx.instance
      ..play(Sound.pop)
      ..tap();
    setState(() => _slots[free] = tile);
    if (!_slots.contains(null)) _check();
  }

  void _clearSlot(int i) {
    if (_a.done || _slots[i] == null) return;
    Sfx.instance.tap();
    setState(() => _slots[i] = null);
  }

  void _erase() {
    final last = _slots.lastIndexWhere((t) => t != null);
    if (last >= 0) _clearSlot(last);
  }

  void _check() {
    final right = _a.guess([for (final t in _slots) _tiles[t!]]);
    if (right) {
      Sfx.instance
        ..play(Sound.win)
        ..heavy();
    } else {
      Sfx.instance
        ..play(Sound.wrong)
        ..medium();
    }
    setState(() {
      if (right) {
        _line = '';
      } else {
        _shake++;
        for (var i = 0; i < _slots.length; i++) {
          _slots[i] = null;
        }
        _line = _a.done ? '' : HostLines.pick(HostLines.dailyWrong);
        _mood = HostMood.puzzled;
      }
    });
    _save();
    if (_a.done) Telemetry.event('daily_done', {'won': right, 'clues': _a.revealed, 'streak': _stats.streakOn(_day)});
  }

  void _hint() {
    if (!_a.canHint) return;
    Sfx.instance
      ..play(Sound.flip)
      ..light();
    setState(() {
      _a.hint();
      _line = HostLines.pick(HostLines.dailyHint);
      _mood = HostMood.happy;
    });
    _save();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        children: [
          const SizedBox(height: 6),
          _TopBar(day: _day, streak: _stats.streakOn(_day)),
          const SizedBox(height: 6),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: _a.done
                  ? _DoneView(key: const ValueKey('done'), attempt: _a, day: _day, stats: _stats)
                  : LayoutBuilder(
                      key: const ValueKey('play'),
                      // On a short phone the clues need the room more than سلّوم does.
                      builder: (_, box) => _playing(host: box.maxHeight >= 600),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _playing({required bool host}) {
    return Column(
      children: [
        Row(
          children: [
            InfoChip(text: _p.categoryLabel),
            const Spacer(),
            _ClueSteps(attempt: _a),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(child: _ClueList(attempt: _a)),
        if (host) ...[const SizedBox(height: 6), HostRow(mood: _mood, line: _line, size: fitted(context, 60, 72))],
        const SizedBox(height: 10),
        _Slots(
          puzzle: _p,
          letters: [for (final t in _slots) t == null ? null : _tiles[t]],
          onTap: _clearSlot,
        ).animate(key: ValueKey(_shake), target: _shake == 0 ? 0 : 1).shake(hz: 5, offset: const Offset(10, 0), duration: 450.ms),
        const SizedBox(height: 12),
        _TileGrid(tiles: _tiles, used: {for (final t in _slots) ?t}, onTap: _tap),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: BigButton(
                label: _a.canHint ? 'تلميح جديد 💡' : 'خلصت التلميحات',
                color: AppColors.gold,
                textColor: AppColors.ink,
                height: 56,
                onPressed: _a.canHint ? _hint : null,
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 76,
              child: BigButton(label: '', icon: Icons.backspace_rounded, color: AppColors.coral, height: 56, onPressed: _erase),
            ),
          ],
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.day, required this.streak});
  final int day;
  final int streak;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GameIconButton.back(context),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              children: [
                const ScreenTitle('لغز اليوم', art: GameArt.daily, size: 32),
                const SizedBox(width: 8),
                Text('#${day + 1}', style: AppText.big.copyWith(fontSize: 22, color: AppColors.sand)),
              ],
            ),
          ),
        ),
        if (streak > 0) InfoChip(text: '🔥 $streak', color: AppColors.orange),
      ],
    );
  }
}

/// Five boxes: clues used so far light up.
class _ClueSteps extends StatelessWidget {
  const _ClueSteps({required this.attempt});
  final DailyAttempt attempt;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 1; i <= DailyNumbers.clues; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: i < attempt.revealed ? AppColors.coral : (i == attempt.revealed ? AppColors.gold : Colors.white12),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
      ],
    );
  }
}

/// The clues so far, newest on top and brightest.
class _ClueList extends StatelessWidget {
  const _ClueList({required this.attempt});
  final DailyAttempt attempt;

  @override
  Widget build(BuildContext context) {
    final clues = attempt.puzzle.clues;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        for (var i = attempt.revealed - 1; i >= 0; i--)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _ClueCard(number: i + 1, text: clues[i], newest: i == attempt.revealed - 1),
          ),
      ],
    );
  }
}

class _ClueCard extends StatelessWidget {
  const _ClueCard({required this.number, required this.text, required this.newest});
  final int number;
  final String text;
  final bool newest;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: newest ? AppColors.cream : Colors.white.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: newest ? AppColors.gold : Colors.white12, width: newest ? 3 : 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: newest ? AppColors.orange : Colors.white12, shape: BoxShape.circle),
            child: Text('$number', style: AppText.button.copyWith(fontSize: 17, color: Colors.white)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: newest ? AppText.question.copyWith(fontSize: 22) : AppText.body.copyWith(color: AppColors.sand)),
          ),
        ],
      ),
    );
    if (!newest) return card;
    return card.animate(key: ValueKey(number)).fadeIn(duration: 250.ms).slideY(begin: -.3, curve: Curves.easeOutBack);
  }
}

/// The answer's boxes, right to left, with a gap between words. Where that
/// would make them too small to tap, each word gets its own line.
class _Slots extends StatelessWidget {
  const _Slots({required this.puzzle, required this.letters, required this.onTap});
  final DailyPuzzle puzzle;
  final List<String?> letters;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final words = puzzle.words;
    return LayoutBuilder(
      builder: (context, c) {
        double fit(int boxes, int gaps) => (c.maxWidth - 6 * boxes - 18 * gaps) / boxes;
        final oneLine = fit(letters.length, words.length - 1);
        final split = words.length > 1 && oneLine < 30;
        final size = split ? fit(words.reduce(max), 0).clamp(20.0, 40.0) : oneLine.clamp(20.0, 50.0);
        var i = 0;
        final lines = <Widget>[];
        for (final len in words) {
          final boxes = <Widget>[];
          for (var k = 0; k < len; k++, i++) {
            final idx = i;
            final l = letters[idx];
            boxes.add(
              GestureDetector(
                onTap: () => onTap(idx),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: size,
                  height: size * 1.15,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: l == null ? Colors.white.withValues(alpha: .06) : AppColors.cream,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: l == null ? Colors.white30 : AppColors.gold, width: 2.5),
                  ),
                  child: l == null
                      ? null
                      : Text(
                          l,
                          style: AppText.big.copyWith(fontSize: size * .6, color: AppColors.ink, height: 1.2),
                        ).animate().scale(begin: const Offset(.4, .4), curve: Curves.easeOutBack, duration: 200.ms),
                ),
              ),
            );
          }
          lines.add(Row(mainAxisSize: MainAxisSize.min, children: boxes));
        }
        return split ? Column(spacing: 6, children: lines) : Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 18, children: lines);
      },
    );
  }
}

class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles, required this.used, required this.onTap});
  final List<String> tiles;
  final Set<int> used;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final perRow = (tiles.length / 2).ceil().clamp(6, 8);
        final size = ((c.maxWidth - 8 * (perRow - 1)) / perRow).clamp(36.0, 54.0);
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final (i, t) in tiles.indexed)
              GestureDetector(
                key: ValueKey('tile-$i'),
                onTap: used.contains(i) ? null : () => onTap(i),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 150),
                  opacity: used.contains(i) ? .18 : 1,
                  child: Container(
                    width: size,
                    height: size,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.turquoise,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: const [BoxShadow(color: Color(0xFF138A7B), offset: Offset(0, 4))],
                    ),
                    child: Text(
                      t,
                      style: AppText.big.copyWith(fontSize: size * .55, color: AppColors.ink, height: 1.2),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// After the puzzle: the answer, a fun fact, the squares, the stats and a
/// countdown to tomorrow's puzzle.
class _DoneView extends StatefulWidget {
  const _DoneView({super.key, required this.attempt, required this.day, required this.stats});
  final DailyAttempt attempt;
  final int day;
  final DailyStats stats;

  @override
  State<_DoneView> createState() => _DoneViewState();
}

class _DoneViewState extends State<_DoneView> {
  Timer? _clock;
  Duration _left = Duration.zero;
  late final bool _won = widget.attempt.outcome == DailyOutcome.won;
  late final String _line = _won ? HostLines.pick(HostLines.dailyWin[widget.attempt.revealed - 1]) : HostLines.pick(HostLines.dailyLose);

  @override
  void initState() {
    super.initState();
    _tick();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final now = DateTime.now();
    setState(() => _left = DateTime(now.year, now.month, now.day + 1).difference(now));
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  String get _countdown {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(_left.inHours)}:${two(_left.inMinutes % 60)}:${two(_left.inSeconds % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.attempt;
    final s = widget.stats;
    final streak = s.streakOn(widget.day);
    return ListView(
      padding: const EdgeInsets.only(bottom: 18),
      children: [
        const SizedBox(height: 6),
        if (_won)
          const Center(
            child: GameIcon(emoji: '🏆', asset: GameArt.trophy, size: 64),
          ).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 900.ms),
        Center(
          child: Text(
            _won ? '🎉 حلّيته!' : '😅 غلبك اليوم',
            style: AppText.logo.copyWith(fontSize: 48, color: _won ? AppColors.gold : AppColors.coral),
          ).animate().scale(begin: const Offset(.4, .4), curve: Curves.elasticOut, duration: 900.ms),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.gold, width: 3),
          ),
          child: Column(
            children: [
              Text(a.puzzle.categoryLabel, style: AppText.small.copyWith(color: const Color(0xFFA2501A))),
              Text(a.puzzle.answer, style: AppText.logo.copyWith(fontSize: 52, color: AppColors.ink, height: 1.3)),
              if (a.puzzle.fact.isNotEmpty)
                Text(
                  '💡 ${a.puzzle.fact}',
                  style: AppText.body.copyWith(color: AppColors.ink, fontSize: 17),
                  textAlign: TextAlign.center,
                ),
            ],
          ),
        ).animate(delay: 200.ms).fadeIn().slideY(begin: .2),
        const SizedBox(height: 14),
        _Squares(attempt: a),
        const SizedBox(height: 14),
        Row(
          children: [
            _Stat(value: '${s.played}', label: 'لعبت'),
            _Stat(value: '${s.played == 0 ? 0 : (100 * s.won / s.played).round()}%', label: 'حلّيت'),
            _Stat(value: '🔥 $streak', label: 'ورا بعض'),
            _Stat(value: '${s.best}', label: 'أطول سلسلة'),
          ],
        ),
        const SizedBox(height: 12),
        HostRow(mood: _won ? HostMood.celebrating : HostMood.sad, line: _line, size: 76),
        const SizedBox(height: 12),
        Center(child: Text('اللغز الجاي بعد', style: AppText.small)),
        Center(
          child: Text(
            _countdown,
            textDirection: TextDirection.ltr,
            style: AppText.big.copyWith(fontSize: 34, color: AppColors.turquoise),
          ),
        ),
        const SizedBox(height: 12),
        BigButton(
          label: 'شارك نتيجتك',
          icon: Icons.ios_share_rounded,
          color: AppColors.turquoise,
          textColor: AppColors.ink,
          onPressed: () => shareOut('daily', ShareParams(text: shareText(a, widget.day, streak), sharePositionOrigin: shareOrigin(context))),
        ),
      ],
    );
  }
}

/// The squares from the share text, drawn as boxes: old Androids cannot
/// draw the colored square emoji.
class _Squares extends StatelessWidget {
  const _Squares({required this.attempt});
  final DailyAttempt attempt;

  @override
  Widget build(BuildContext context) {
    final marks = attempt.squares.runes.map(String.fromCharCode).toList();
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final (i, m) in marks.indexed)
          Container(
            width: 40,
            height: 40,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: switch (m) {
                '🟩' => AppColors.turquoise,
                '🟥' => AppColors.coral,
                _ => Colors.white12,
              },
              borderRadius: BorderRadius.circular(10),
            ),
          ).animate(delay: (300 + 120 * i).ms).scale(begin: const Offset(0, 0), curve: Curves.easeOutBack),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, textDirection: TextDirection.ltr, style: AppText.big.copyWith(fontSize: 26)),
          Text(label, style: AppText.small),
        ],
      ),
    );
  }
}
