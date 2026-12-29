import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../core/music.dart';
import '../core/numbers.dart';
import '../core/share.dart';
import '../core/sfx.dart';
import '../core/telemetry.dart';
import '../core/theme.dart';
import '../features/host/host_lines.dart';
import '../features/host/salloum.dart';
import '../features/rounds/round_widgets.dart';
import '../widgets/background_theme.dart';
import '../widgets/big_button.dart';
import '../widgets/category_look.dart';
import '../widgets/fit.dart';
import '../widgets/game_icon.dart';
import '../widgets/game_icon_button.dart';
import '../widgets/load_failed.dart';
import '../widgets/medal.dart';
import '../widgets/music_spot.dart';
import '../widgets/night_background.dart';
import '../widgets/player_avatar.dart';
import '../widgets/scroll_shade.dart';
import '../widgets/show_card.dart';
import '../widgets/show_title.dart';
import '../widgets/slab.dart';
import '../widgets/step_coins.dart';
import '../widgets/still_paint.dart';
import 'daily_puzzle.dart';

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
      padding: const EdgeInsets.symmetric(horizontal: 14),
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
        const SizedBox(height: 4),
        Expanded(child: _ClueCard(attempt: _a)),
        if (host) ...[const SizedBox(height: 4), HostRow(mood: _mood, line: _line, size: fitted(context, 60, 72))],
        const SizedBox(height: 10),
        _Slots(
          puzzle: _p,
          letters: [for (final t in _slots) t == null ? null : _tiles[t]],
          onTap: _clearSlot,
        ).animate(key: ValueKey(_shake), target: _shake == 0 ? 0 : 1).shake(hz: 5, offset: const Offset(10, 0), duration: 450.ms),
        const SizedBox(height: 10),
        _TileGrid(tiles: _tiles, used: {for (final t in _slots) ?t}, onTap: _tap),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: BigButton(
                label: _a.canHint ? 'تلميح جديد' : 'خلصت التلميحات',
                sign: _a.canHint ? GameArt.bulb : null,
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
      spacing: 8,
      children: [
        GameIconButton.back(context),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                spacing: 8,
                children: [
                  const ScreenTitle('لغز اليوم', art: GameArt.daily, size: 34),
                  Text('#${day + 1}', style: AppText.big.copyWith(fontSize: 21, color: AppColors.cream)),
                ],
              ),
            ),
          ),
        ),
        if (streak > 0) StreakChip(streak),
      ],
    );
  }
}

/// How many days in a row.
class StreakChip extends StatelessWidget {
  const StreakChip(this.days, {super.key});
  final int days;

  @override
  Widget build(BuildContext context) => InfoChip(
    text: '$days',
    color: AppColors.orange,
    picture: const SizedBox(
      width: 22,
      height: InfoChip.pictureSize,
      child: Icon(Icons.local_fire_department_rounded, size: 24, color: AppColors.orange),
    ),
  );
}

/// What is asked for on the band, with a coin per clue: those that are used
/// up, the one it is at, and those still to come. On the paper the clues so
/// far: the newest big, and under it the ones before.
class _ClueCard extends StatelessWidget {
  const _ClueCard({required this.attempt});
  final DailyAttempt attempt;

  static const _band = 50.0, _art = 68.0;

  @override
  Widget build(BuildContext context) {
    final look = CategoryLook.of(attempt.puzzle.category), clues = attempt.puzzle.clues, n = attempt.revealed;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ShowCard(
          color: look.color,
          high: _band,
          padding: EdgeInsets.zero,
          band: Row(
            spacing: 8,
            children: [
              const SizedBox(width: 4),
              Expanded(
                flex: 5,
                child: Align(alignment: AlignmentDirectional.centerStart, child: ShowTitle.cream(CategoryLook.nameIn(attempt.puzzle.categoryLabel), size: 27)),
              ),
              Flexible(
                flex: 6,
                child: StepCoins(count: DailyNumbers.clues, index: n - 1, marks: [for (var i = 1; i < n; i++) false], size: 23),
              ),
              const SizedBox(width: _art + 2),
            ],
          ),
          child: LayoutBuilder(
            builder: (_, room) => SingleChildScrollView(
              key: ValueKey(n),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: room.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 9, 14, 7),
                          child: Center(
                            child: Text(clues[n - 1], textAlign: TextAlign.center, style: AppText.question.copyWith(fontSize: 25, height: 1.35))
                                .animate(key: ValueKey(n))
                                .fadeIn(duration: 200.ms)
                                .scale(begin: const Offset(.7, .7), curve: Curves.easeOutBack, duration: 350.ms),
                          ),
                        ),
                      ),
                      for (var i = n - 2; i >= 0; i--) _OldClue(number: i + 1, text: clues[i]),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: _band - _art * .9,
          end: 16,
          child: IgnorePointer(
            child: Transform.rotate(
              angle: -.12,
              child: Image.asset(look.art, height: _art, filterQuality: FilterQuality.medium),
            ),
          ),
        ),
      ],
    );
  }
}

/// A clue that did not help: small, at the lower end of the paper.
class _OldClue extends StatelessWidget {
  const _OldClue({required this.number, required this.text});
  final int number;
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: Color(0x40A35A08), width: 1.5)),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 5, 12, 5),
      child: Row(
        spacing: 9,
        children: [
          Medal.text('$number', size: 25, look: SlabLook.paper),
          Expanded(
            child: Text(text, style: AppText.body.copyWith(fontSize: 16.5, height: 1.3, color: const Color(0xFF6B4A33))),
          ),
        ],
      ),
    ),
  );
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
    final words = puzzle.words, next = letters.indexOf(null);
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
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(idx),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: SizedBox(
                    width: size,
                    height: size * 1.15,
                    child: l == null
                        ? StillPaint(painter: _HolePainter(next: idx == next))
                        : _LetterTile(
                            l,
                            size: size,
                            rim: AppColors.gold,
                          ).animate().scale(begin: const Offset(.4, .4), curve: Curves.easeOutBack, duration: 200.ms),
                  ),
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

/// Where a letter goes: a hole in the board. The [next] one has light around it.
class _HolePainter extends StillPainter {
  const _HolePainter({required this.next});
  final bool next;

  @override
  void paint(Canvas canvas, Size size) {
    final hole = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width * .26));
    canvas
      ..drawRRect(hole, Paint()..color = const Color(0xD9160A30))
      ..drawRRect(
        hole.deflate(1.2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = next ? 2.6 : 2
          ..color = next ? AppColors.gold : const Color(0xFF6B51A8),
      );
  }

  @override
  Object get traits => next;
}

/// A letter on a thick piece of ivory.
class _LetterTile extends StatelessWidget {
  const _LetterTile(this.letter, {required this.size, this.rim});
  final String letter;
  final double size;
  final Color? rim;

  @override
  Widget build(BuildContext context) => Slab(
    look: SlabLook.paper,
    radius: size * .26,
    depth: size * .1,
    rim: rim,
    gloss: false,
    child: Center(
      child: Text(
        letter,
        textScaler: TextScaler.noScaling,
        style: AppText.big.copyWith(fontSize: size * .58, color: AppColors.ink, height: 1.2),
      ),
    ),
  );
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
        final size = ((c.maxWidth - 7 * (perRow - 1)) / perRow).clamp(36.0, 56.0);
        return Wrap(
          spacing: 7,
          runSpacing: 7,
          alignment: WrapAlignment.center,
          children: [
            for (final (i, t) in tiles.indexed)
              SizedBox(
                key: ValueKey('tile-$i'),
                width: size,
                height: size * 1.04,
                child: used.contains(i)
                    ? const StillPaint(painter: _HolePainter(next: false))
                    : PressSlab(
                        look: SlabLook.paper,
                        radius: size * .26,
                        depth: size * .1,
                        gloss: false,
                        // It has a sound of its own.
                        quiet: true,
                        onTap: () => onTap(i),
                        child: Center(
                          child: Text(
                            t,
                            textScaler: TextScaler.noScaling,
                            style: AppText.big.copyWith(fontSize: size * .54, color: AppColors.ink, height: 1.2),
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
    final a = widget.attempt, s = widget.stats, look = CategoryLook.of(a.puzzle.category);
    final streak = s.streakOn(widget.day);
    return ScrollShade(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 18),
        children: [
          SizedBox(
            height: 84,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 10,
              children: [
                if (_won)
                  Image.asset(
                    GameArt.bigTrophy,
                    height: 76,
                    filterQuality: FilterQuality.medium,
                  ).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 900.ms),
                Flexible(
                  child:
                      (_won ? const ShowTitle('حلّيته!', size: 56) : const ShowTitle('غلبك اليوم', size: 52, color: Color(0xFFFF7A86), edge: Color(0xFF8E1230)))
                          .animate()
                          .scale(begin: const Offset(.4, .4), curve: Curves.elasticOut, duration: 900.ms),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TopicCard(
            color: look.color,
            label: CategoryLook.nameIn(a.puzzle.categoryLabel),
            art: look.art,
            fit: CardFit.hug,
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(a.puzzle.answer, style: AppText.logo.copyWith(fontSize: 54, color: AppColors.ink, height: 1.25)),
                ),
                if (a.puzzle.fact.isNotEmpty)
                  Row(
                    spacing: 9,
                    children: [
                      Image.asset(GameArt.bulb, height: 36, filterQuality: FilterQuality.medium),
                      Expanded(
                        child: Text(a.puzzle.fact, style: AppText.body.copyWith(color: AppColors.ink, fontSize: 16.5, height: 1.35)),
                      ),
                    ],
                  ),
              ],
            ),
          ).animate(delay: 200.ms).fadeIn().slideY(begin: .2),
          const SizedBox(height: 12),
          Center(child: _Marks(attempt: a)),
          const SizedBox(height: 12),
          Slab(
            look: SlabLook.night,
            rim: AppColors.gold,
            radius: 20,
            padding: const EdgeInsets.fromLTRB(6, 5, 6, 5),
            child: Row(
              children: [
                _Stat(value: '${s.played}', label: 'لعبت'),
                _Stat(value: '${s.played == 0 ? 0 : (100 * s.won / s.played).round()}%', label: 'حلّيت'),
                _Stat(value: '$streak', label: 'ورا بعض'),
                _Stat(value: '${s.best}', label: 'أطول سلسلة'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          HostRow(mood: _won ? HostMood.celebrating : HostMood.sad, line: _line, size: 76),
          const SizedBox(height: 12),
          Center(
            child: Slab(
              look: SlabLook.night,
              radius: 18,
              depth: 4,
              padding: const EdgeInsetsDirectional.fromSTEB(9, 3, 16, 3),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  spacing: 9,
                  children: [
                    Image.asset(GameArt.hourglass, height: 36, filterQuality: FilterQuality.medium),
                    Text('اللغز الجاي بعد', style: AppText.button.copyWith(fontSize: 17, color: AppColors.cream)),
                    Text(
                      _countdown,
                      textDirection: TextDirection.ltr,
                      style: AppText.big.copyWith(fontSize: 27, height: 1.3, color: AppColors.gold),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          BigButton(
            label: 'شارك نتيجتك',
            icon: Icons.ios_share_rounded,
            color: AppColors.turquoise,
            textColor: AppColors.ink,
            shine: true,
            onPressed: () => shareOut('daily', ShareParams(text: shareText(a, widget.day, streak), sharePositionOrigin: shareOrigin(context))),
          ),
        ],
      ),
    );
  }
}

/// The squares from the share text, as coins: a check for the clue that gave
/// it away, a cross for those before, and the light is off where none was needed.
class _Marks extends StatelessWidget {
  const _Marks({required this.attempt});
  final DailyAttempt attempt;

  @override
  Widget build(BuildContext context) {
    final marks = attempt.squares.runes.map(String.fromCharCode).toList();
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 9,
      children: [
        for (final (i, m) in marks.indexed)
          switch (m) {
            '🟩' => Medal.icon(Icons.check_rounded, size: 44, look: SlabLook.right),
            '🟥' => Medal.icon(Icons.close_rounded, size: 40, look: SlabLook.wrong),
            _ => Medal.text('${i + 1}', size: 40, look: SlabLook.off),
          }.animate(delay: (300 + 120 * i).ms).scale(begin: const Offset(0, 0), curve: Curves.easeOutBack),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          textDirection: TextDirection.ltr,
          style: AppText.big.copyWith(fontSize: 27, height: 1.25, color: AppColors.gold),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, style: AppText.small.copyWith(fontSize: 14, height: 1.25, color: AppColors.cream)),
        ),
      ],
    ),
  );
}
