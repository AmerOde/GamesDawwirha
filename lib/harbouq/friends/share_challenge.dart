import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/numbers.dart';
import '../../core/share.dart';
import '../../widgets/game_dialog.dart';
import '../engine/content.dart';
import '../engine/progress.dart';
import '../engine/ranks.dart';
import '../harbouq_game.dart';
import 'challenge_code.dart';

/// The player's progress with a name for challenges, asking for one the first
/// time. Null if the player backs out.
Future<HarbouqProgress?> ensurePlayerName(BuildContext context, WidgetRef ref) async {
  final store = await ref.read(harbouqStoreProvider.future);
  if (store.progress.name != null) return store.progress;
  if (!context.mounted) return null;
  final name = await showDialog<String>(context: context, builder: (_) => const _NameDialog());
  if (name == null || name.trim().isEmpty) return null;
  final rnd = Random.secure();
  const abc = 'abcdefghijkmnpqrstuvwxyz23456789';
  final id = String.fromCharCodes([for (var i = 0; i < 10; i++) abc.codeUnitAt(rnd.nextInt(abc.length))]);
  await store.update((p) => p.named(name.trim(), id));
  ref.invalidate(harbouqStoreProvider);
  return store.progress;
}

/// Shares a challenge on [level] of [game] at [score], or on a run in which
/// that many were [solved]; with [answering], as the answer to that friend's
/// challenge. [aids] is what made it easier: the friend gets the same.
Future<void> shareChallenge(
  BuildContext context,
  WidgetRef ref, {
  required HarbouqGame game,
  required HarbouqLevel level,
  required int score,
  int? solved,
  Set<Perk> aids = const {},
  ChallengeCode? answering,
}) async {
  final origin = shareOrigin(context);
  final p = await ensurePlayerName(context, ref);
  if (p == null) return;
  final code = ChallengeCode(
    gameId: game.id,
    level: level.id,
    score: score,
    solved: solved,
    aids: aids,
    name: p.name!,
    playerId: p.playerId!,
    replyTo: answering?.playerId,
    answering: answering?.score,
  );
  await shareOut(
    'harbouq_challenge',
    ShareParams(
      text: challengeText(code, title: game == HarbouqGame.road ? level.title : null),
      sharePositionOrigin: origin,
    ),
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameDialog(
    title: 'وش اسمك؟',
    text: 'أصحابك بيشوفونه على التحدي',
    choices: [DialogChoice('تمام', () => Navigator.of(context).pop(_c.text)), DialogChoice.quiet('بعدين', () => Navigator.of(context).pop())],
    child: PaperField(controller: _c, autofocus: true, maxLength: NameNumbers.friend, hint: 'اسمك', onSubmitted: (v) => Navigator.of(context).pop(v)),
  );
}
