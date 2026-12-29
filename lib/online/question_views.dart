import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../cases/case_file.dart';
import '../cases/case_pieces.dart';
import '../core/theme.dart';
import '../features/host/salloum.dart';
import '../features/rounds/round_widgets.dart';
import '../widgets/answer_slab.dart';
import '../widgets/big_button.dart';
import '../widgets/category_look.dart';
import '../widgets/fit.dart';
import '../widgets/game_icon.dart';
import '../widgets/ink_stamp.dart';
import '../widgets/round_poster.dart';
import '../widgets/round_progress.dart';
import '../widgets/scroll_shade.dart';
import '../widgets/show_card.dart';
import '../widgets/show_title.dart';
import '../widgets/woven_title.dart';
import 'room_faces.dart';
import 'room_pieces.dart';
import 'room_state.dart';

/// What the next round is.
class RoomIntro extends StatelessWidget {
  const RoomIntro({super.key, required this.s, required this.isHost, this.onNext});
  final RoomState s;
  final bool isHost;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final r = s.currentRound!;
    return Column(
      children: [
        SizedBox(height: fitted(context, 6, 14)),
        RoundProgress(current: s.round, total: s.plan.length).animate().fadeIn().slideY(begin: -.5),
        Expanded(
          child: Middle(
            children: [RoundPoster(title: r.label, cover: r.cover, art: r.art, emoji: r.emoji)],
          ),
        ),
        HostRow(
          mood: HostMood.announcing,
          line: r.rule,
          size: fitted(context, 92, 108),
          delay: RoundPoster.named.ms,
        ).animate(delay: RoundPoster.named.ms).fadeIn().slideY(begin: .3),
        SizedBox(height: fitted(context, 8, 14)),
        HostGo(s: s, isHost: isHost, label: 'يلا!', icon: Icons.play_arrow_rounded, onNext: onNext),
        const SizedBox(height: 14),
      ],
    );
  }
}

/// A proverb is asked for by its first half.
String askedIn(RoomState s) => s.currentRound == OnlineRound.proverb ? '${s.prompt!.text.replaceAll('…', '').trim()} …؟' : s.prompt!.text;

/// A question with its answers: everyone picks one on their own phone.
class RoomChoice extends StatelessWidget {
  const RoomChoice({super.key, required this.asking, required this.picked, required this.onPick});
  final Asking asking;

  /// What this phone answered.
  final int? picked;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final Asking(:s, :done) = asking;
    final p = s.prompt!, look = CategoryLook.byLabel(p.label);
    return Column(
      children: [
        const SizedBox(height: 6),
        asking.steps,
        SizedBox(height: fitted(context, 2, 10)),
        AskedCard(
          color: look.color,
          label: CategoryLook.nameIn(p.label),
          art: look.art,
          time: asking.clock(),
          high: fitted(context, 214, 262),
          child: Middle(
            children: [Text(askedIn(s), style: AppText.question.copyWith(fontSize: 30, height: 1.4), textAlign: TextAlign.center)],
          ),
        ),
        SizedBox(height: fitted(context, 14, 22)),
        Expanded(
          child: AnswerGrid(
            count: p.options.length,
            high: fitted(context, 78, 90),
            slab: (i) => AnswerSlab(
              key: ValueKey('option-$i'),
              text: p.options[i],
              place: i,
              state: !done
                  ? AnswerState.open
                  : picked == i
                  ? AnswerState.picked
                  : AnswerState.passed,
              onTap: () => onPick(i),
            ).animate(delay: (70 * i).ms).fadeIn(duration: 180.ms).scaleXY(begin: .86, end: 1, duration: 320.ms, curve: Curves.easeOutBack),
          ),
        ),
        const SizedBox(height: 8),
        asking.status,
        const SizedBox(height: 14),
      ],
    );
  }
}

/// The color of مين فينا؟
const whoColor = Color(0xFFC23A7A);

/// Who of them it is: nobody sees what the others say.
class RoomVote extends StatelessWidget {
  const RoomVote({super.key, required this.asking, required this.picked, required this.onPick});
  final Asking asking;

  /// Whom this phone voted for.
  final String? picked;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final Asking(:s, :done) = asking;
    return Column(
      children: [
        const SizedBox(height: 6),
        asking.steps,
        const SizedBox(height: 2),
        AskedCard(
          color: whoColor,
          label: 'صوّت سرّاً',
          art: GameArt.who,
          time: asking.clock(),
          child: Text(s.prompt!.text, style: AppText.question.copyWith(fontSize: 25, height: 1.35), textAlign: TextAlign.center),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: PlayerGrid(
            players: [for (final (i, p) in s.players.indexed) asPlayer(p, i)],
            itemBuilder: (p, size) {
              final id = s.players[p.id].id;
              return PlayerPick(
                key: ValueKey('vote-$id'),
                player: p,
                size: size,
                selected: picked == id,
                dim: done && picked != id,
                onTap: done ? null : () => onPick(id),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        asking.status,
        const SizedBox(height: 14),
      ],
    );
  }
}

/// A case: the clues and what they say, and then who it was.
class RoomCase extends StatefulWidget {
  const RoomCase({super.key, required this.file, required this.asking, required this.picked, required this.onPick});
  final CaseFile file;
  final Asking asking;

  /// Whom this phone accused.
  final String? picked;
  final ValueChanged<String> onPick;

  @override
  State<RoomCase> createState() => _RoomCaseState();
}

class _RoomCaseState extends State<RoomCase> {
  bool _accusing = false;

  late final _lineup = widget.file.lineup;
  Color _color(Suspect s) => suspectColors[_lineup.indexOf(s) % suspectColors.length];

  @override
  Widget build(BuildContext context) => Column(
    children: widget.asking.done
        ? _accused()
        : [
            const SizedBox(height: 6),
            Row(
              children: [
                Transform.rotate(angle: .06, child: CasePhoto(widget.file, size: 58)),
                const SizedBox(width: 12),
                Expanded(
                  child: Align(alignment: AlignmentDirectional.centerStart, child: ShowTitle(widget.file.title, size: 28)),
                ),
                const SizedBox(width: 8),
                widget.asking.clock(70),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _accusing ? SuspectBoard(suspects: _lineup, colorOf: _color, onTap: (s) => widget.onPick(s.id)) : _clues(),
            ),
            const SizedBox(height: 8),
            BigButton(
              label: _accusing ? 'ارجع للأدلة' : 'اتّهم',
              icon: _accusing ? Icons.search_rounded : Icons.gavel_rounded,
              color: _accusing ? const Color(0xFF6A3FC4) : AppColors.coral,
              height: 58,
              onPressed: () => setState(() => _accusing = !_accusing),
            ),
            const SizedBox(height: 9),
            widget.asking.status,
            const SizedBox(height: 14),
          ],
  );

  Widget _clues() => ScrollShade(
    child: ListView(
      padding: const EdgeInsets.only(bottom: 14),
      children: [
        ShowCard(
          color: const Color(0xFFD9404F),
          fit: CardFit.hug,
          padding: const EdgeInsets.fromLTRB(14, 9, 14, 8),
          child: Text(
            widget.file.intro,
            style: AppText.body.copyWith(fontSize: 17, height: 1.45, fontWeight: FontWeight.w800, color: AppColors.ink),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 14),
        ClueBoard(widget.file.evidence),
        const SizedBox(height: 12),
        const WovenTitle('وش قالوا'),
        const SizedBox(height: 6),
        for (final s in _lineup)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: StatementCard(suspect: s, color: _color(s)),
          ),
      ],
    ),
  );

  List<Widget> _accused() {
    final who = widget.file.suspects.where((x) => x.id == widget.picked).firstOrNull;
    return [
      Expanded(
        child: Middle(
          children: [
            if (who != null) ...[
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  Transform.rotate(
                    angle: .04,
                    child: MugShot(suspect: who, color: _color(who), size: 168),
                  ),
                  Positioned(
                    bottom: -14,
                    child: Transform.rotate(
                      angle: -.12,
                      child: const InkStamp('متّهم', size: 34),
                    ).animate(delay: 260.ms).fadeIn(duration: 90.ms).scale(begin: const Offset(2.4, 2.4), curve: Curves.easeInCubic, duration: 220.ms),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              ShowTitle(who.name, size: 46),
              const SizedBox(height: 14),
            ],
            const HostRow(mood: HostMood.thinking, line: 'تمام… خلّني أشوف وش قال الباقين 🤫', size: 100),
          ],
        ),
      ),
      widget.asking.status,
      const SizedBox(height: 14),
    ];
  }
}

/// A case from a newer app: this phone sits the question out.
class RoomNoCase extends StatelessWidget {
  const RoomNoCase({super.key, required this.asking});
  final Asking asking;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const SizedBox(height: 6),
      asking.clock(),
      const Expanded(
        child: Middle(
          children: [
            Salloum(mood: HostMood.puzzled, size: 170),
            SizedBox(height: 4),
            SpeechBubble(text: 'هالقضية جديدة وما عندك ملفها. حدّث اللعبة، والحين اسمعها من أصحابك بالمكالمة 📞', fromAbove: true, maxWidth: 330),
          ],
        ),
      ),
      asking.status,
      const SizedBox(height: 14),
    ],
  );
}
