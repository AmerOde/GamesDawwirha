import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/numbers.dart';
import '../../core/share.dart';
import '../../core/theme.dart';
import '../engine/content.dart';
import '../engine/progress.dart';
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

/// Shares a challenge on [game]'s [level] at [score]; with [answering], as
/// the answer to that friend's challenge.
Future<void> shareChallenge(
  BuildContext context,
  WidgetRef ref, {
  required HarbouqGame game,
  required HarbouqLevel level,
  required int score,
  ChallengeCode? answering,
}) async {
  final origin = shareOrigin(context);
  final p = await ensurePlayerName(context, ref);
  if (p == null) return;
  final code = ChallengeCode(
    game: game,
    level: level.id,
    score: score,
    name: p.name!,
    playerId: p.playerId!,
    replyTo: answering?.playerId,
    answering: answering?.score,
  );
  await shareOut('harbouq_challenge', ShareParams(text: challengeText(code, level.number), sharePositionOrigin: origin));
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
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF2E1846),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.gold, width: 2),
      ),
      title: Text('وش اسمك؟', style: AppText.big.copyWith(color: AppColors.gold)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('أصحابك بيشوفونه على التحدي', style: AppText.small.copyWith(color: AppColors.cream)),
          const SizedBox(height: 10),
          TextField(
            controller: _c,
            autofocus: true,
            maxLength: NameNumbers.friend,
            style: AppText.body.copyWith(color: AppColors.ink),
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.cream,
              hintText: 'اسمك',
              counterText: '',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onSubmitted: (v) => Navigator.of(context).pop(v),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('بعدين', style: AppText.button.copyWith(fontSize: 16, color: Colors.white60)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_c.text),
          child: Text('تمام', style: AppText.button.copyWith(fontSize: 18, color: AppColors.turquoise)),
        ),
      ],
    );
  }
}
