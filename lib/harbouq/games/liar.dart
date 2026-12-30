import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/content_pictures.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/gold_frame.dart';
import '../../widgets/ink_stamp.dart';
import '../../widgets/medal.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import '../scene/place.dart';
import '../scene/prop.dart';
import '../scene/scene.dart';
import '../scene/scene_view.dart';
import '../suspects.dart';
import '../widgets/note_card.dart';
import '../widgets/testimony.dart';

/// What somebody says, for the game to check: whether it is true follows from
/// who took it, or from the picture. It is written as «took:1» or
/// «left:dallah,radio» in the content files.
@immutable
class Claim {
  const Claim(this.kind, this.about);

  factory Claim.of(String text) {
    final [kind, about] = text.split(':');
    must(_kinds.contains(kind), 'ما في كلام اسمه "$kind"');
    return Claim(kind, about.split(','));
  }

  final String kind;
  final List<String> about;

  static const _kinds = {'took', 'not', 'lies', 'either', 'there', 'absent', 'left', 'front', 'count'};

  /// Whether it can only be checked with the picture.
  bool get isSeen => const {'there', 'absent', 'left', 'front', 'count'}.contains(kind);

  @override
  String toString() => '$kind:${about.join(',')}';

  /// Whether it is true when [taker] took it and [liar] is the one who lies.
  bool _said(int taker, int liar) => switch (kind) {
    'took' => taker == int.parse(about[0]),
    'not' => taker != int.parse(about[0]),
    'lies' => liar == int.parse(about[0]),
    _ => about.map(int.parse).contains(taker),
  };

  /// How far apart two things have to be before one is left of, or in front
  /// of, the other.
  static const _aside = .07, _ahead = .09;

  /// Whether it is true in [scene], or null when nobody could tell.
  bool? seenIn(Scene scene) {
    List<Placed> all(int i) => [
      for (final t in scene.things)
        if (t.what == Prop.of(about[i])) t,
    ];
    switch (kind) {
      case 'there':
        return all(0).isNotEmpty;
      case 'absent':
        return all(0).isEmpty;
      case 'count':
        return all(0).length == int.parse(about[1]);
      default:
        if (all(0).length != 1 || all(1).length != 1) return null;
        final a = all(0).single, b = all(1).single, by = kind == 'left' ? b.x - a.x : a.y - b.y;
        if (by.abs() < (kind == 'left' ? _aside : _ahead)) return null;
        return by > 0;
    }
  }
}

/// One statement, with what can be checked about it if that is written down.
typedef Statement = ({Suspect who, String says, Claim? claim});

/// One مين الكذّاب؟ puzzle: three or four statements, and exactly one of them
/// is a lie. A short story gives it away, or a picture, or what the others say.
class LiarPuzzle extends HarbouqChallenge {
  LiarPuzzle({
    required this.id,
    required this.story,
    required this.statements,
    required this.liar,
    this.taker,
    this.scene,
    required this.explanation,
    this.hints = const [],
    this.hard = false,
  });

  factory LiarPuzzle.fromJson(Map<String, dynamic> j) {
    final statements = [
      for (final s in j.objects('suspects'))
        (who: Suspect.byId(s.text('who')), says: s.text('says'), claim: s.containsKey('claim') ? Claim.of(s.text('claim')) : null),
    ];
    final liar = Suspect.byId(j.text('liar'));
    must(statements.map((s) => s.who).toSet().length == statements.length, 'في واحد مكتوب مرتين');
    must(statements.length > 1 && statements.any((s) => s.who == liar), 'الكذّاب ما قال شي');
    final p = LiarPuzzle(
      id: j.text('id'),
      story: j.text('story'),
      statements: statements,
      liar: liar,
      taker: j['taker'] == null ? null : Suspect.byId(j.text('taker')),
      scene: j.containsKey('place') ? Scene.fromJson(j) : null,
      explanation: j.text('explanation'),
      hints: j.containsKey('hints') ? j.texts('hints') : const [],
      hard: j['hard'] as bool? ?? false,
    );
    if (p.scene case final scene?) {
      must(statements.every((s) => s.claim?.isSeen ?? false), 'مع الصورة، كل كلام لازم يكون معه "claim"');
      must(statements.every((s) => s.claim!.seenIn(scene) == (s.who != liar)), 'الصورة ما بتقول إنه بس ${liar.name} بيكذب');
    } else if (p.taker != null) {
      final ways = p.ways;
      must(ways.length == 1 && ways.single == (p._place(p.taker!), p._place(liar)), 'كلامهم بيترك ${ways.length} احتمالات، ولازم واحد');
    }
    return p;
  }

  @override
  final String id;
  final String story;
  final List<Statement> statements;
  final Suspect liar;

  /// The one it is about, when the question is not who lies but who took it.
  final Suspect? taker;

  /// What the camera saw.
  final Scene? scene;
  @override
  final String explanation;
  @override
  final List<String> hints;
  @override
  final bool hard;

  @override
  Map<String, dynamic> toJson() => {
    'type': HarbouqGame.liar.id,
    'id': id,
    'story': story,
    ...?scene?.toJson(),
    'suspects': [
      for (final s in statements) {'who': s.who.id, 'says': s.says, if (s.claim != null) 'claim': '${s.claim}'},
    ],
    'liar': liar.id,
    if (taker != null) 'taker': taker!.id,
    'explanation': explanation,
    if (hints.isNotEmpty) 'hints': hints,
    if (hard) 'hard': true,
  };

  /// Who has to be picked.
  Suspect get wanted => taker ?? liar;

  int _place(Suspect s) => statements.indexWhere((t) => t.who == s);

  /// All that can have happened when only one of them lies: who took it, and
  /// who lies.
  late final List<(int taker, int liar)> ways = [
    for (var taker = 0; taker < statements.length; taker++)
      for (var liar = 0; liar < statements.length; liar++)
        if ([for (final (i, s) in statements.indexed) s.claim!._said(taker, liar) == (i != liar)].every((fits) => fits)) (taker, liar),
  ];
}

class LiarSpec extends GameSpec<LiarPuzzle> {
  const LiarSpec();

  @override
  HarbouqGame get game => HarbouqGame.liar;

  @override
  LiarPuzzle parse(Map<String, dynamic> json) => LiarPuzzle.fromJson(json);

  @override
  Widget build(BuildContext context, LiarPuzzle challenge, ChallengeHandle handle) => _LiarView(key: ValueKey(challenge.id), puzzle: challenge, handle: handle);
}

class _LiarView extends StatefulWidget {
  const _LiarView({super.key, required this.puzzle, required this.handle});
  final LiarPuzzle puzzle;
  final ChallengeHandle handle;

  @override
  State<_LiarView> createState() => _LiarViewState();
}

class _LiarViewState extends State<_LiarView> {
  Suspect? _picked;

  /// In an order of today's, so the liar's seat gives nothing away. Where they
  /// speak of one another it stays as it is.
  late final _order = _p.taker == null ? ([..._p.statements]..shuffle(Random())) : _p.statements;

  LiarPuzzle get _p => widget.puzzle;

  void _pick(Suspect s) {
    if (widget.handle.answered) return;
    Sfx.instance
      ..play(Sound.pop)
      ..tap();
    setState(() => _picked = _picked == s ? null : s);
  }

  void _accuse() {
    if (widget.handle.answered || _picked == null) return;
    Sfx.instance.play(Sound.stamp);
    widget.handle.answer(_picked == _p.wanted);
  }

  @override
  Widget build(BuildContext context) {
    final p = _p, answered = widget.handle.answered, wide = p.scene != null;
    final story = Text(
      p.story,
      style: AppText.body.copyWith(color: AppColors.ink, fontSize: wide ? 16.5 : 18, height: 1.45, fontWeight: FontWeight.w800),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (p.scene case final scene?) ...[
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: (widget.handle.room * .36).clamp(130, 210) * ScenePlace.aspect + 12),
              child: ContentPictures(child: GoldFrame(wide: 6, radius: 19, child: SceneView(scene))),
            ),
          ).animate().fadeIn(duration: 200.ms).slideY(begin: -.1, curve: Curves.easeOutBack),
        ] else
          NoteCard(
            color: const Color(0xFFD9404F),
            label: p.taker == null ? 'القصة' : 'واحد بس يكذب',
            art: GameArt.magnifier,
            child: story,
          ).animate().fadeIn(duration: 200.ms).slideY(begin: -.15, curve: Curves.easeOutBack),
        // Once it is known there is nothing to ask, and less room.
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          child: answered
              ? const SizedBox(width: double.infinity, height: 10)
              : Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: SizedBox(
                    height: 46,
                    child: Center(
                      child: _picked == null
                          ? ShowTitle(p.taker == null ? 'مين فيهم الكذّاب؟' : 'مين اللي أخذها؟', size: 25)
                          : PressSlab(
                                  look: SlabLook.wrong,
                                  rim: AppColors.gold,
                                  quiet: true,
                                  radius: 17,
                                  onTap: _accuse,
                                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 1),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    spacing: 8,
                                    children: [
                                      const Icon(Icons.gavel_rounded, size: 23, color: Colors.white),
                                      Text(
                                        '${p.taker == null ? 'اتّهم' : 'اقبض على'} ${_picked!.name}',
                                        style: AppText.big.copyWith(fontSize: 21, height: 1.45, color: Colors.white),
                                      ),
                                    ],
                                  ),
                                )
                                .animate(key: ValueKey(_picked))
                                .fadeIn(duration: 110.ms)
                                .scale(begin: const Offset(.8, .8), duration: 260.ms, curve: Curves.easeOutBack),
                    ),
                  ),
                ),
        ),
        for (final (i, s) in _order.indexed) ...[
          _StatementCard(
            key: s.who == p.wanted ? widget.handle.place : null,
            who: s.who,
            says: s.says,
            state: !answered
                ? (s.who == _picked ? _CardState.picked : _CardState.idle)
                : s.who == p.wanted
                ? _CardState.wanted
                : s.who == _picked
                ? _CardState.wrongPick
                : _CardState.cleared,
            stamp: s.who == p.liar ? (s.who.she ? 'كذّابة!' : 'كذّاب!') : (s.who == p.taker ? (s.who.she ? 'هي!' : 'هو!') : null),
            onTap: () => _pick(s.who),
          ).animate(delay: (120 * i).ms).fadeIn(duration: 200.ms).slideX(begin: .15, curve: Curves.easeOutBack),
          const SizedBox(height: 7),
        ],
      ],
    );
  }
}

enum _CardState { idle, picked, wanted, wrongPick, cleared }

/// Someone's file: the photo, the name, and what they swear to.
class _StatementCard extends StatelessWidget {
  const _StatementCard({super.key, required this.who, required this.says, required this.state, this.stamp, required this.onTap});
  final Suspect who;
  final String says;
  final _CardState state;

  /// What comes down on it in the end.
  final String? stamp;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wanted = state == _CardState.wanted, picked = state == _CardState.picked;
    final quiet = state == _CardState.cleared || state == _CardState.wrongPick, over = wanted || quiet;
    final card = Stack(
      clipBehavior: Clip.none,
      children: [
        Testimony(
          photo: SuspectPhoto(suspect: who, size: Testimony.size, dim: quiet),
          name: who.name,
          says: says,
          color: wanted || picked ? Colors.white : AppColors.gold,
          look: wanted
              ? SlabLook.wrong
              : (picked ? const SlabLook(light: Color(0xFFB98BFF), face: Color(0xFF7A3FD4), side: Color(0xFF3A1672)) : SlabLook.violet),
          rim: wanted || picked ? AppColors.gold : null,
          quiet: quiet,
          onTap: over ? null : onTap,
        ),
        if (over && stamp != null)
          PositionedDirectional(
            top: -7,
            end: 8,
            child: Transform.rotate(
              angle: -.12,
              child: InkStamp(stamp!, size: 24),
            ).animate(delay: 250.ms).fadeIn(duration: 90.ms).scale(begin: const Offset(2.4, 2.4), curve: Curves.easeInCubic, duration: 220.ms),
          ),
        if (state == _CardState.wrongPick)
          PositionedDirectional(
            top: -6,
            start: -4,
            child: Medal.icon(Icons.close_rounded, size: 34, look: SlabLook.wrong).animate().scale(curve: Curves.easeOutBack),
          ),
      ],
    );
    return state == _CardState.wrongPick ? card.animate().shakeX(hz: 5, amount: 5, duration: 450.ms) : card;
  }
}
