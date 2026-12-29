import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../cases/case_file.dart';
import '../cases/case_pieces.dart';
import '../content/items.dart';
import '../core/theme.dart';
import '../features/host/host_lines.dart';
import '../features/host/salloum.dart';
import '../features/rounds/act/act_lines.dart';
import '../features/rounds/round_widgets.dart';
import '../features/rounds/trivia/trivia_lines.dart';
import '../features/rounds/who/who_lines.dart';
import '../widgets/answer_slab.dart';
import '../widgets/category_look.dart';
import '../widgets/fill_bar.dart';
import '../widgets/game_icon.dart';
import '../widgets/medal.dart';
import '../widgets/name_plate.dart';
import '../widgets/scroll_shade.dart';
import '../widgets/show_card.dart';
import '../widgets/show_title.dart';
import '../widgets/slab.dart';
import '../widgets/woven_title.dart';
import 'question_views.dart';
import 'room_faces.dart';
import 'room_pieces.dart';
import 'room_state.dart';

/// What was right, who said what, and what it brought them.
class RoomReveal extends StatefulWidget {
  const RoomReveal({super.key, required this.s, required this.me, required this.isHost, required this.cases, this.onNext});
  final RoomState s;
  final String me;
  final bool isHost;
  final List<CaseFile> cases;
  final VoidCallback? onNext;

  @override
  State<RoomReveal> createState() => _RoomRevealState();
}

class _RoomRevealState extends State<RoomReveal> {
  RoomState get s => widget.s;
  String get me => widget.me;

  /// What سلّوم thinks of it.
  late final (HostMood, String) _says = _reaction(s.prompt!);

  @override
  Widget build(BuildContext context) {
    final p = s.prompt!, last = s.step + 1 >= s.steps;
    return Column(
      children: [
        Expanded(
          child: ScrollShade(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.only(top: 10, bottom: 14),
                  sliver: SliverList.list(
                    children: [
                      _verdict(p),
                      const SizedBox(height: 14),
                      ...switch (p.kind) {
                        'choice' => _choice(p),
                        'vote' => _vote(p),
                        'act' => _act(p),
                        _ => _mystery(p),
                      },
                    ],
                  ),
                ),
                // He only comes where there is room left for him.
                SliverLayoutBuilder(
                  builder: (_, c) {
                    final room = c.viewportMainAxisExtent - c.precedingScrollExtent, size = min(96.0, (room - 4) / 1.4);
                    return SliverToBoxAdapter(
                      child: size < 78
                          ? null
                          : SizedBox(
                              height: room,
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: HostRow(
                                  mood: _says.$1,
                                  line: _says.$2,
                                  size: size,
                                ).animate(delay: 500.ms).fadeIn(duration: 200.ms).slideY(begin: .25, curve: Curves.easeOutBack),
                              ),
                            ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        HostGo(
          s: s,
          isHost: widget.isHost,
          label: last ? 'النتائج 📊' : 'التالي',
          icon: last ? null : Icons.arrow_forward_rounded,
          gold: last,
          onNext: widget.onNext,
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  (HostMood, String) _reaction(Prompt p) {
    final won = (s.gains[me] ?? 0) > 0, silent = s.picks[me] == null;
    switch (p.kind) {
      case 'choice':
        // On a religious question he is kind, and never jokes.
        final kind = p.label == TriviaItem.categories['deen'];
        if (won) return (HostMood.celebrating, HostLines.pick(TriviaLines.correct));
        if (silent) return (kind ? HostMood.thinking : HostMood.sarcastic, HostLines.pick(kind ? TriviaLines.timeUpGentle : TriviaLines.timeUp));
        return (kind ? HostMood.normal : HostMood.sarcastic, HostLines.pick(kind ? TriviaLines.wrongGentle : TriviaLines.wrong));
      case 'vote':
        final counts = _votes(), most = _most(counts);
        final top = [
          for (final e in counts.entries)
            if (e.value == most) ?s.player(e.key),
        ];
        if (most < 2 || top.isEmpty) return (HostMood.puzzled, HostLines.pick(WhoLines.noOne));
        return top.length > 1 ? (HostMood.shocked, HostLines.pick(WhoLines.tie)) : (HostMood.sarcastic, HostLines.pick(WhoLines.reveal, top.single.name));
      case 'act':
        return p.guessed.isEmpty ? (HostMood.sarcastic, HostLines.pick(ActLines.badForAll)) : (HostMood.happy, HostLines.pick(ActLines.goodForAll));
      default:
        return won ? (HostMood.celebrating, HostLines.pick(HostLines.caseSolved)) : (HostMood.sad, HostLines.pick(HostLines.caseFailed));
    }
  }

  Map<String, int> _votes() {
    final counts = <String, int>{};
    for (final v in s.picks.values) {
      counts['$v'] = (counts['$v'] ?? 0) + 1;
    }
    return counts;
  }

  int _most(Map<String, int> counts) => counts.values.fold(0, (a, b) => a > b ? a : b);

  /// How it went for this phone.
  Widget _verdict(Prompt p) {
    final gain = s.gains[me] ?? 0, won = gain > 0;
    final text = switch (p.kind) {
      'act' when p.actor == me => 'خلص دورك!',
      'act' => won ? 'عرفتها!' : 'خلص الدور!',
      'vote' when won => 'مع الأغلبية!',
      'mystery' when won => 'كشفته!',
      _ when won => 'صح عليك!',
      _ when s.picks[me] == null => 'راح عليك الوقت!',
      _ => 'ما جبتها هالمرة',
    };
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          won ? ShowTitle(text, size: 42) : ShowTitle.cream(text, size: 38),
          if (won) Directionality(textDirection: TextDirection.ltr, child: ShowTitle('+$gain', size: 46)),
        ],
      ),
    ).animate().scale(begin: const Offset(.4, .4), curve: Curves.elasticOut, duration: 800.ms);
  }

  List<RoomPlayer> _who(Object value) => [
    for (final e in s.picks.entries)
      if (e.value == value) ?s.player(e.key),
  ];

  /// One after the other.
  Widget _row(int i, Widget child, {double gap = 9}) => Padding(
    padding: EdgeInsets.only(bottom: gap),
    child: child,
  ).animate(delay: (120 + 80 * i).ms).fadeIn(duration: 200.ms).slideX(begin: .15, curve: Curves.easeOutBack);

  List<Widget> _choice(Prompt p) {
    final look = CategoryLook.byLabel(p.label), style = AppText.question.copyWith(fontSize: 23, height: 1.4);
    return [
      TopicCard(
        color: look.color,
        label: CategoryLook.nameIn(p.label),
        art: look.art,
        artHigh: 62,
        high: 46,
        fit: CardFit.hug,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 9),
        child: s.currentRound == OnlineRound.proverb
            // The whole of it, and what they had to find in green.
            ? Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${p.text.replaceAll('…', '').trim()} '),
                    TextSpan(
                      text: p.options[p.answer],
                      style: const TextStyle(color: Color(0xFF0B8A6B)),
                    ),
                  ],
                ),
                style: style,
                textAlign: TextAlign.center,
              )
            : Text(p.text, style: style, textAlign: TextAlign.center),
      ),
      const SizedBox(height: 16),
      for (final (i, o) in p.options.indexed) _row(i, _AnswerRow(o, place: i, right: i == p.answer, who: _who(i))),
      const SizedBox(height: 5),
      _gains(),
    ];
  }

  List<Widget> _vote(Prompt p) {
    final counts = _votes(), most = _most(counts);
    final ranked = s.players.where((x) => counts.containsKey(x.id)).toList()..sort((a, b) => counts[b.id]!.compareTo(counts[a.id]!));
    return [
      TopicCard(
        color: whoColor,
        label: 'مين فينا',
        art: GameArt.who,
        artHigh: 62,
        high: 46,
        fit: CardFit.hug,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 9),
        child: Text(p.text, style: AppText.question.copyWith(fontSize: 23, height: 1.4), textAlign: TextAlign.center),
      ),
      const SizedBox(height: 16),
      if (ranked.isEmpty) const Text('ولا أحد صوّت! 😴', style: AppText.body, textAlign: TextAlign.center),
      for (final (i, x) in ranked.indexed) _row(i, _VoteRow(x, votes: counts[x.id]!, most: most, top: most >= 2 && counts[x.id] == most, who: _who(x.id))),
      const SizedBox(height: 5),
      _gains(empty: 'ما في أغلبية… ما أحد أخذ نقاط 🤷'),
    ];
  }

  List<Widget> _act(Prompt p) => [
    const WovenTitle('الكلمات اللي انعرفت', size: 27),
    const SizedBox(height: 10),
    if (p.guessed.isEmpty)
      const Text('ولا كلمة! 😂', style: AppText.body, textAlign: TextAlign.center)
    else
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (i, g) in p.guessed.indexed)
            Slab(
              look: SlabLook.right,
              radius: 18,
              depth: 4,
              padding: const EdgeInsetsDirectional.fromSTEB(6, 3, 13, 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 7,
                children: [
                  Medal.icon(Icons.check_rounded, size: 24),
                  Flexible(child: Text(g, style: AppText.body.copyWith(fontSize: 18, height: 1.35))),
                ],
              ),
            ).animate(delay: (70 * i).ms).fadeIn().scale(begin: const Offset(.7, .7), curve: Curves.easeOutBack),
        ],
      ),
    const SizedBox(height: 18),
    _gains(),
  ];

  List<Widget> _mystery(Prompt p) {
    final c = widget.cases.where((x) => x.id == p.caseId).firstOrNull;
    if (c == null) {
      return [const HostRow(mood: HostMood.sad, line: 'هالقضية ما عندك… حدّث اللعبة عشان تشوف الحل', size: 100), const SizedBox(height: 14), _gains()];
    }
    final culprit = c.culpritSuspect, lineup = c.lineup;
    Color color(Suspect x) => suspectColors[lineup.indexOf(x) % suspectColors.length];
    final said = s.players.where((x) => s.picks[x.id] != null).toList();
    return [
      CulpritCard(suspect: culprit, color: color(culprit), solution: c.solution, caught: s.picks.containsValue(c.culprit)),
      const SizedBox(height: 14),
      if (said.isNotEmpty) ...[const WovenTitle('مين اتّهم مين', size: 27), const SizedBox(height: 8)],
      for (final (i, x) in said.indexed)
        _row(i, () {
          final whom = c.suspects.firstWhere((y) => y.id == s.picks[x.id], orElse: () => culprit);
          return AccusedRow(face: RoomAvatar(x, size: 42), name: x.name, picked: whom, color: color(whom), right: s.picks[x.id] == c.culprit);
        }(), gap: 7),
    ];
  }

  /// Everybody who got points, and how many.
  Widget _gains({String empty = 'ولا أحد جابها! 😅'}) {
    final won = s.players.where((x) => (s.gains[x.id] ?? 0) > 0).toList()..sort((a, b) => s.gains[b.id]!.compareTo(s.gains[a.id]!));
    if (won.isEmpty) return Text(empty, style: AppText.body, textAlign: TextAlign.center);
    return Padding(
      // The faces stand out a little, and what scrolls is cut off at its edges.
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 7,
        children: [
          for (final (i, x) in won.indexed)
            NamePlate(
              emoji: x.emoji,
              avatar: x.avatar,
              name: x.name,
              color: x.tint,
              score: s.gains[x.id],
              won: true,
            ).animate(delay: (420 + 90 * i).ms).fadeIn(duration: 160.ms).scale(begin: const Offset(.5, .5), curve: Curves.easeOutBack, duration: 340.ms),
        ],
      ),
    );
  }
}

/// An answer, whether it was the right one, and who gave it.
class _AnswerRow extends StatelessWidget {
  const _AnswerRow(this.text, {required this.place, required this.right, required this.who});
  final String text;
  final int place;
  final bool right;
  final List<RoomPlayer> who;

  @override
  Widget build(BuildContext context) {
    final look = right
        ? SlabLook.right
        : who.isEmpty
        ? SlabLook.off
        : SlabLook.violet;
    return Slab(
      look: look,
      radius: 19,
      padding: const EdgeInsetsDirectional.fromSTEB(8, 3, 9, 3),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 42),
        child: Row(
          spacing: 10,
          children: [
            right
                ? Medal.icon(Icons.check_rounded, size: 34)
                : Medal.text(AnswerSlab.letters[place % AnswerSlab.letters.length], size: 31, look: who.isEmpty ? SlabLook.off : SlabLook.gold),
            Expanded(
              child: Text(text, style: AppText.button.copyWith(fontSize: 19.5, height: 1.3, color: look.text)),
            ),
            if (who.isNotEmpty) RoomFacesRow(who, size: 32),
          ],
        ),
      ),
    );
  }
}

/// How many voted for somebody, and who.
class _VoteRow extends StatelessWidget {
  const _VoteRow(this.player, {required this.votes, required this.most, required this.top, required this.who});
  final RoomPlayer player;
  final int votes, most;

  /// Most of them agree on this one.
  final bool top;
  final List<RoomPlayer> who;

  @override
  Widget build(BuildContext context) => Slab(
    look: top ? SlabLook.violet : SlabLook.night,
    rim: top ? AppColors.gold : null,
    wide: top ? 2.6 : 1.8,
    radius: 21,
    padding: const EdgeInsets.fromLTRB(10, 5, 10, 6),
    child: Row(
      children: [
        RoomAvatar(player, size: 48, ring: top ? AppColors.gold : null),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            spacing: 5,
            children: [
              Row(
                spacing: 6,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(player.name, style: AppText.big.copyWith(fontSize: 21, height: 1.25)),
                    ),
                  ),
                  RoomFacesRow(who, size: 27),
                ],
              ),
              FillBar(votes / most, color: player.tint),
            ],
          ),
        ),
        const SizedBox(width: 11),
        Medal.text('$votes', size: 38, look: top ? SlabLook.gold : SlabLook.off),
      ],
    ),
  );
}
