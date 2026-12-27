import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';

/// One وش الناقص؟ round: look at the things, one of them goes, pick it.
class MissingRound extends HarbouqChallenge {
  MissingRound({
    required this.id,
    required this.things,
    required this.missing,
    required this.decoys,
    required this.look,
    required this.explanation,
    this.reshuffle = false,
  });

  factory MissingRound.fromJson(Map<String, dynamic> j) {
    final missing = j.text('missing');
    final things = j.texts('things');
    final decoys = j.texts('decoys');
    must(things.contains(missing), 'الشي الناقص ما كان معروض أصلاً');
    must(decoys.isNotEmpty && !decoys.any(things.contains), 'واحد من الخيارات الغلط كان معروض، أو ما في خيارات');
    return MissingRound(
      id: j.text('id'),
      things: things,
      missing: missing,
      decoys: decoys,
      look: j['look'] as int? ?? 5,
      reshuffle: j['reshuffle'] as bool? ?? false,
      explanation: j['explanation'] as String? ?? 'الناقص كان $missing',
    );
  }

  @override
  final String id;

  /// Everything shown at first, [missing] among them.
  final List<String> things;
  final String missing;

  /// Wrong choices offered with [missing]; none of them was ever shown.
  final List<String> decoys;

  /// Seconds to look before they are taken away.
  final int look;

  /// Whether what is left comes back in a new order (harder).
  final bool reshuffle;
  @override
  final String explanation;

  /// Hints rule out decoys, one each.
  @override
  List<String> get hints => [for (final d in decoys.take(2)) 'الناقص مو $d'];

  List<String> remaining([Random? rnd]) {
    final rest = [...things]..remove(missing);
    return reshuffle ? (rest..shuffle(rnd)) : rest;
  }

  List<String> choices([Random? rnd]) => [missing, ...decoys]..shuffle(rnd);
}

class MissingSpec extends GameSpec<MissingRound> {
  const MissingSpec();

  @override
  HarbouqGame get game => HarbouqGame.missing;

  @override
  MissingRound parse(Map<String, dynamic> json) => MissingRound.fromJson(json);

  @override
  Widget build(BuildContext context, MissingRound challenge, ChallengeHandle handle) =>
      _MissingView(key: ValueKey(challenge.id), round: challenge, handle: handle);
}

class _MissingView extends StatefulWidget {
  const _MissingView({super.key, required this.round, required this.handle});
  final MissingRound round;
  final ChallengeHandle handle;

  @override
  State<_MissingView> createState() => _MissingViewState();
}

class _MissingViewState extends State<_MissingView> {
  bool _looking = true;
  String? _picked;
  late final _rest = widget.round.remaining();
  late final _choices = widget.round.choices();
  late final Timer _hide;

  @override
  void initState() {
    super.initState();
    _hide = Timer(Duration(seconds: widget.round.look), _stopLooking);
  }

  @override
  void dispose() {
    _hide.cancel();
    super.dispose();
  }

  void _stopLooking() {
    if (!mounted || !_looking) return;
    _hide.cancel();
    Sfx.instance.play(Sound.whoosh);
    setState(() => _looking = false);
  }

  void _pick(String c) {
    if (_looking || widget.handle.answered) return;
    Sfx.instance.tap();
    setState(() => _picked = c);
    widget.handle.answer(c == widget.round.missing);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.round;
    final answered = widget.handle.answered;
    final looking = _looking && !answered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          looking ? '👀 احفظها زين…' : 'وش اللي اختفى؟',
          textAlign: TextAlign.center,
          style: AppText.button.copyWith(fontSize: 20, color: AppColors.gold),
        ),
        if (looking) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 1, end: 0),
              duration: r.look.seconds,
              builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 8, color: AppColors.gold, backgroundColor: Colors.white12),
            ),
          ),
        ],
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          child: _Tray(key: ValueKey(looking), things: looking ? r.things : _rest, gap: !looking),
        ),
        const SizedBox(height: 14),
        if (looking)
          Center(
            child: TextButton(
              onPressed: _stopLooking,
              child: Text('حفظتها ✋', style: AppText.button.copyWith(fontSize: 18, color: AppColors.turquoise)),
            ),
          )
        else
          Row(
            children: [
              for (final (i, c) in _choices.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _Choice(
                    picture: c,
                    state: !answered
                        ? 0
                        : c == r.missing
                        ? 1
                        : c == _picked
                        ? 2
                        : 3,
                    onTap: () => _pick(c),
                  ).animate(delay: (80 * i).ms).fadeIn().slideY(begin: .3),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

/// The things on a cream tray; once one is gone, a dashed gap shows where
/// "something" was (not which place, when the rest are reshuffled).
class _Tray extends StatelessWidget {
  const _Tray({super.key, required this.things, required this.gap});
  final List<String> things;
  final bool gap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold, width: 2.5),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final t in things)
            SizedBox(
              width: 64,
              height: 64,
              child: FittedBox(child: Text(t, style: const TextStyle(fontSize: 48))),
            ),
          if (gap)
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.ink.withValues(alpha: .35), width: 2),
              ),
              child: Text('؟', style: AppText.big.copyWith(fontSize: 30, color: AppColors.ink.withValues(alpha: .5))),
            ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.picture, required this.state, required this.onTap});
  final String picture;

  /// 0 waiting, 1 the right one, 2 the wrong pick, 3 not picked.
  final int state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget b = GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        height: 84,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: switch (state) {
            1 => AppColors.turquoise,
            2 => AppColors.coral,
            _ => const Color(0xFF3E2160),
          },
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: state == 0 || state == 3 ? AppColors.gold : Colors.white, width: 2.5),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .3), offset: const Offset(0, 4))],
        ),
        child: FittedBox(child: Text(picture, style: const TextStyle(fontSize: 44))),
      ),
    );
    if (state == 2) b = b.animate().shakeX(hz: 5, amount: 5, duration: 450.ms);
    if (state == 3) b = Opacity(opacity: .45, child: b);
    return b;
  }
}
