import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/answer_slab.dart';
import '../../widgets/art_image.dart';
import '../../widgets/fill_bar.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/juice.dart';
import '../../widgets/medal.dart';
import '../../widgets/slab.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import '../widgets/note_card.dart';
import '../widgets/thing.dart';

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
    final r = widget.round, answered = widget.handle.answered, looking = _looking && !answered;
    final painted = Thing.allPainted([...r.things, ...r.decoys]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NoteCard(
          color: const Color(0xFFE0711A),
          label: looking ? 'احفظها زين!' : 'وش اللي اختفى؟',
          art: GameArt.magnifier,
          padding: const EdgeInsets.fromLTRB(10, 26, 10, 10),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            switchInCurve: Curves.easeOutBack,
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(scale: a.drive(Tween(begin: .8, end: 1)), child: child),
            ),
            child: _Tray(key: ValueKey(looking), things: looking ? r.things : _rest, painted: painted, gone: looking ? null : r.missing, found: answered),
          ),
        ).animate().fadeIn(duration: 200.ms).slideY(begin: -.15, curve: Curves.easeOutBack),
        const SizedBox(height: 18),
        // Both take the same room, so that nothing jumps.
        SizedBox(
          height: 90,
          child: looking
              ? _Looking(seconds: r.look, onDone: _stopLooking)
              : Padding(
                  // The letters stick out of the choices.
                  padding: const EdgeInsetsDirectional.only(start: 5),
                  child: Row(
                    spacing: 13,
                    children: [
                      for (final (i, c) in _choices.indexed)
                        Expanded(
                          child: SizedBox(
                            key: c == r.missing ? widget.handle.place : null,
                            height: 88,
                            child: AnswerSlab(
                              picture: Thing(c, size: 50, painted: painted),
                              place: i,
                              state: !answered
                                  ? AnswerState.open
                                  : c == r.missing
                                  ? AnswerState.right
                                  : c == _picked
                                  ? AnswerState.wrong
                                  : AnswerState.passed,
                              onTap: () => _pick(c),
                            ),
                          ).animate(delay: (80 * i).ms).fadeIn(duration: 160.ms).scale(begin: const Offset(.7, .7), curve: Curves.easeOutBack),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// The time to look, and the way out for who needs less of it.
class _Looking extends StatelessWidget {
  const _Looking({required this.seconds, required this.onDone});
  final int seconds;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Row(
        spacing: 6,
        children: [
          const ArtImage(GameArt.hourglass, height: 32),
          Expanded(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 1, end: 0),
              duration: Duration(seconds: seconds),
              builder: (_, left, _) => FillBar(left, color: left > .34 ? AppColors.gold : AppColors.coral, high: 18),
            ),
          ),
        ],
      ),
      PressSlab(
        look: SlabLook.right,
        radius: 17,
        quiet: true,
        onTap: onDone,
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 2),
        child: Text('حفظتها!', style: AppText.big.copyWith(fontSize: 21, height: 1.5, color: Colors.white)),
      ),
    ],
  );
}

/// The things on the paper. Once one of them is [gone] its place is the last
/// one: where it was is not given away.
class _Tray extends StatelessWidget {
  const _Tray({super.key, required this.things, required this.painted, required this.gone, required this.found});
  final List<String> things;
  final bool painted;
  final String? gone;

  /// It is known what it was: there it is again.
  final bool found;

  @override
  Widget build(BuildContext context) {
    final count = things.length + (gone == null ? 0 : 1);
    final side = switch (count) {
      <= 6 => fitted(context, 76, 92),
      <= 8 => fitted(context, 64, 70),
      _ => fitted(context, 58, 78),
    };
    final across = count > 6 && count <= 8 ? 4 : 3, gap = across == 4 ? 7.0 : 14.0;
    return Center(
      child: SizedBox(
        width: across * side + (across - 1) * gap,
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: gap,
          runSpacing: 8,
          children: [
            for (final (i, t) in things.indexed)
              CustomPaint(
                painter: const _Standing(),
                child: Thing(t, size: side, painted: painted),
              ).animate(delay: (50 * i).ms).scale(begin: const Offset(.6, .6), duration: 260.ms, curve: Curves.easeOutBack),
            if (gone case final gone?)
              SizedBox.square(
                dimension: side,
                child: found
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: SlabLook.right.light.withValues(alpha: .4),
                          border: Border.all(color: SlabLook.right.face, width: 4),
                        ),
                        child: Center(
                          child: Thing(gone, size: side * .74, painted: painted),
                        ),
                      ).animate().scale(begin: const Offset(.3, .3), duration: 600.ms, curve: Curves.elasticOut)
                    : Center(
                        child: Medal.text(
                          '؟',
                          size: side * .8,
                          core: SlabLook.violet,
                        ).restless((a) => a.scaleXY(begin: .92, end: 1.08, duration: 600.ms, curve: Curves.easeInOut)),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

/// What a thing that stands on the paper has under it.
class _Standing extends CustomPainter {
  const _Standing();

  @override
  void paint(Canvas canvas, Size size) => canvas.drawOval(
    Rect.fromCenter(center: Offset(size.width / 2, size.height * .94), width: size.width * .66, height: size.height * .13),
    Paint()..color = const Color(0x2E7A4300),
  );

  @override
  bool shouldRepaint(_Standing old) => false;
}
