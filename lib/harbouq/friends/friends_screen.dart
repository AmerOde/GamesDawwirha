import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../cases/case_file.dart';

import '../../core/nav.dart';
import '../../core/remote.dart';
import '../../core/remote_control.dart';
import '../../core/share.dart';
import '../../core/sfx.dart';
import '../../core/telemetry.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart' show SpeechBubble;
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/gold_panel.dart';
import '../../widgets/load_failed.dart';
import '../../widgets/night_background.dart';
import '../engine/content.dart';
import '../engine/progress.dart';
import '../harbouq_game.dart';
import '../host/harbouq.dart';
import '../screens/play_screen.dart';
import 'challenge_code.dart';
import 'share_challenge.dart';

/// تحدي الأصدقاء: duels by code. A challenge travels inside a message the
/// player shares in any chat app; no server is involved, so there is no live
/// play and no global board, only the friends you trade codes with.
class HarbouqFriendsScreen extends ConsumerStatefulWidget {
  const HarbouqFriendsScreen({super.key});

  @override
  ConsumerState<HarbouqFriendsScreen> createState() => _HarbouqFriendsScreenState();
}

class _HarbouqFriendsScreenState extends ConsumerState<HarbouqFriendsScreen> {
  String _line = 'تحدّى أصحابك… وخلّهم يعرفون مين الداهية 😏';
  HarbouqMood _mood = HarbouqMood.win;

  void _say(String line, [HarbouqMood mood = HarbouqMood.thinking]) => setState(() {
    _line = line;
    _mood = mood;
  });

  /// The levels of [g], or null once it is said that they didn't load.
  Future<List<HarbouqLevel>?> _levels(HarbouqGame g) async {
    try {
      return await ref.read(harbouqLevelsProvider(g).future);
    } catch (e, st) {
      Telemetry.error(e, st, where: 'challenge levels');
      if (!mounted) return null;
      ref.invalidate(harbouqLevelsProvider(g));
      _say(LoadFailed.line, HarbouqMood.shocked);
      return null;
    }
  }

  /// Reads a pasted message and acts on the code inside it.
  Future<void> _openCode() async {
    final text = await showDialog<String>(context: context, builder: (_) => const _PasteDialog());
    if (text == null || !mounted) return;
    final code = ChallengeCode.find(text);
    final store = await ref.read(harbouqStoreProvider.future);
    final p = store.progress;
    if (!mounted) return;
    if (code == null) return _say('ما لقيت كود تحدي بالرسالة… انسخها كاملة وجرّب مرة ثانية', HarbouqMood.shocked);
    if (code.playerId == p.playerId) return _say('هذا كودك أنت 😄 أرسله لصاحبك', HarbouqMood.laugh);
    if (p.seenCodes.contains(code.key)) return _say('هالتحدي لعبته قبل! اطلب منه تحدي جديد', HarbouqMood.thinking);
    final remote = ref.read(remoteProvider);

    // An answer to a challenge this player sent: the duel is decided now.
    if (code.isReply && code.replyTo == p.playerId && code.answering != null) {
      final reward = await store.duel(code: code.key, friendId: code.playerId, friendName: code.name, mine: code.answering!, theirs: code.score);
      ref.invalidate(harbouqStoreProvider);
      if (!mounted) return;
      final mine = code.answering!;
      Sfx.instance.play(mine >= code.score ? Sound.win : Sound.wrong);
      _say(
        mine > code.score
            ? '\u2068${code.name}\u2069 جاب ${code.score} وأنت $mine… غلبته! 🏆 (+${reward.xp} XP)'
            : mine < code.score
            ? '\u2068${code.name}\u2069 جاب ${code.score} وأنت $mine… غلبك هالمرة 😅 (+${reward.xp} XP)'
            : 'تعادل! ${code.score} لكل واحد 🤝 (+${reward.xp} XP)',
        mine >= code.score ? HarbouqMood.cheer : HarbouqMood.lose,
      );
      return;
    }

    if (!remote.isOn(code.game)) return _say('«${code.game.title}» أعدّلها شوي… خلّ الرسالة عندك والصقها بعدين', HarbouqMood.thinking);
    final levels = await _levels(code.game);
    if (levels == null || !mounted) return;
    final level = levels.byId(code.level);
    if (level == null) return _say('هالتحدي من نسخة أحدث من اللعبة… حدّثها وارجع', HarbouqMood.shocked);
    final go = await showDialog<bool>(
      context: context,
      builder: (_) => _ChallengeDialog(code: code, number: level.number),
    );
    if (go != true || !mounted) return;
    await pushScreen(context, HarbouqPlayScreen(game: code.game, level: code.level, challenge: code));
    ref.invalidate(harbouqStoreProvider);
  }

  /// Challenges friends with the best score on the last level played.
  Future<void> _scoreChallenge(HarbouqProgress p) async {
    const playFirst = 'العب أي مرحلة أول، وبعدين تحدّاهم بنتيجتك 😉';
    final g = p.lastGame == null ? null : HarbouqGame.byId(p.lastGame!);
    final last = p.lastLevel;
    final best = g == null || last == null ? 0 : p.record(g, last).best;
    if (g == null || last == null || best == 0 || !ref.read(remoteProvider).isOn(g)) return _say(playFirst);
    final levels = await _levels(g);
    if (levels == null || !mounted) return;
    final level = levels.byId(last);
    if (level == null) return _say(playFirst);
    await shareChallenge(context, ref, game: g, level: level, score: best);
  }

  Future<void> _invite() async {
    await shareOut(
      'harbouq_invite',
      ShareParams(text: 'تعال العب معي «عالم حربوق» في دوّرها 🕵️ ألغاز وتحقيق وتحديات، وخلّنا نشوف مين الداهية!', sharePositionOrigin: shareOrigin(context)),
    );
  }

  Future<void> _shareMine(HarbouqProgress p) async {
    await shareOut(
      'harbouq_profile',
      ShareParams(
        text: [
          '🕵️ أنا «${p.title}» في عالم حربوق!',
          'المستوى ${p.playerLevel} • ⭐ ${p.totalStars + (ref.read(caseStoreProvider).value?.progress.total ?? 0)} • 🏅 ${p.earned.length} إنجاز',
          'تقدر توصل لي؟ العبها في دوّرها',
        ].join('\n'),
        sharePositionOrigin: shareOrigin(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(harbouqStoreProvider).value?.progress ?? const HarbouqProgress();
    final friends = p.friends.values.toList()..sort((a, b) => b.duels.compareTo(a.duels));
    final rival = friends.isEmpty ? null : friends.first;
    return Scaffold(
      body: NightBackground(
        scene: GameScene.harbouq,
        veil: SceneVeil.strong,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Row(
                children: [
                  GameIconButton.back(context),
                  const SizedBox(width: 10),
                  Expanded(child: Text('تحدي الأصدقاء', style: AppText.title.copyWith(fontSize: 30))),
                ],
              ),
              Text(
                'نافس أصحابك وشارك نتيجتك!',
                style: AppText.small.copyWith(color: AppColors.cream),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              _VersusCard(progress: p, rival: rival).animate().fadeIn().scale(begin: const Offset(.9, .9)),
              const SizedBox(height: 10),
              _FriendsRow(friends: friends, onAdd: _openCode),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: SpeechBubble(key: ValueKey(_line), text: _line, maxWidth: 400),
                    ),
                  ),
                  Harbouq(mood: _mood, size: 96),
                ],
              ),
              const SizedBox(height: 10),
              BigButton(label: 'عندي تحدي من صاحبي', icon: Icons.content_paste_rounded, color: AppColors.coral, onPressed: _openCode),
              const SizedBox(height: 8),
              _Action(emoji: '🏆', title: 'تحدي النتيجة', sub: 'تحدّاهم بأعلى نتيجة بآخر مرحلة لعبتها', onTap: () => _scoreChallenge(p)),
              _Action(emoji: '👥', title: 'دعوة أصدقاء', sub: 'ادعهم يلعبون معك', onTap: _invite),
              _Action(emoji: '📤', title: 'مشاركة نتيجتي', sub: 'لقبك ومستواك ونجومك', onTap: () => _shareMine(p)),
              const SizedBox(height: 8),
              const _Rewards(),
            ],
          ),
        ),
      ),
    );
  }
}

class _VersusCard extends StatelessWidget {
  const _VersusCard({required this.progress, required this.rival});
  final HarbouqProgress progress;
  final FriendRecord? rival;

  @override
  Widget build(BuildContext context) {
    final r = rival;
    Widget side({required String badge, required String name, required String sub, required bool crown}) => Expanded(
      child: Column(
        children: [
          SizedBox(
            height: 30,
            child: crown ? const GameIcon(emoji: '👑', asset: GameArt.crown, size: 25) : null,
          ),
          CircleAvatar(
            radius: 34,
            backgroundColor: AppColors.gold,
            child: CircleAvatar(
              radius: 31,
              backgroundColor: const Color(0xFF4A2868),
              child: Text(badge, style: AppText.big.copyWith(fontSize: 28)),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(name, style: AppText.button.copyWith(fontSize: 18)),
          ),
          Text(sub, style: AppText.small.copyWith(fontSize: 13, color: AppColors.gold)),
        ],
      ),
    );
    return GoldPanel(
      child: Row(
        children: [
          side(badge: '🕵️', name: 'أنت', sub: '${progress.title} • ${progress.playerLevel}', crown: r != null && r.wins > r.losses),
          Column(
            children: [
              Text('VS', style: AppText.logo.copyWith(fontSize: 40, color: AppColors.orange)),
              if (r != null) Text('\u2066${r.losses} - ${r.wins}\u2069', style: AppText.big.copyWith(fontSize: 20, color: AppColors.cream)),
            ],
          ),
          if (r == null)
            side(badge: '؟', name: 'منافسك', sub: 'تحدّى أول صاحب', crown: false)
          else
            side(badge: r.name.characters.first, name: r.name, sub: 'آخر نتيجة: ${r.lastScore}', crown: r.losses > r.wins),
        ],
      ),
    );
  }
}

class _FriendsRow extends StatelessWidget {
  const _FriendsRow({required this.friends, required this.onAdd});
  final List<FriendRecord> friends;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return GoldPanel(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'أصدقاؤك',
            textAlign: TextAlign.center,
            style: AppText.button.copyWith(fontSize: 18, color: AppColors.gold),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Bubble(
                  onTap: onAdd,
                  label: 'إضافة صديق',
                  child: const Icon(Icons.add_rounded, color: AppColors.gold, size: 30),
                ),
                for (final f in friends)
                  _Bubble(
                    label: f.name,
                    sub: '\u2066${f.wins}-${f.losses}\u2069',
                    child: Text(f.name.characters.first, style: AppText.big.copyWith(fontSize: 26)),
                  ),
              ],
            ),
          ),
          if (friends.isEmpty)
            Text(
              'لما تلعب تحدي صاحب، يطلع هنا',
              textAlign: TextAlign.center,
              style: AppText.small.copyWith(fontSize: 13, color: Colors.white60),
            ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.label, required this.child, this.sub, this.onTap});
  final String label;
  final String? sub;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 86,
        child: Column(
          children: [
            Container(
              width: 54,
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF4A2868),
                border: Border.all(color: AppColors.gold, width: 2),
              ),
              child: child,
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: AppText.small.copyWith(fontSize: 12)),
              ),
            ),
            if (sub != null) Text(sub!, style: AppText.small.copyWith(fontSize: 11, color: AppColors.gold)),
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.emoji, required this.title, required this.sub, required this.onTap});
  final String emoji, title, sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: () {
          Sfx.instance.tap();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.gold, width: 2.5),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .3), offset: const Offset(0, 4))],
          ),
          child: Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 32)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.button.copyWith(fontSize: 19, color: AppColors.ink)),
                    Text(sub, style: AppText.small.copyWith(fontSize: 13, color: AppColors.ink.withValues(alpha: .7))),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _Rewards extends ConsumerWidget {
  const _Rewards();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remote = ref.watch(remoteProvider);
    return GoldPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('🎁 مكافآت الأصدقاء', style: AppText.button.copyWith(fontSize: 18, color: AppColors.gold)),
          const SizedBox(height: 4),
          for (final line in [
            'كل تحدي تلعبه: \u2066+${remote[Dial.xpDuel] * remote.xpTimes} XP\u2069',
            'إذا غلبت صاحبك: \u2066+${remote[Dial.xpDuelWin] * remote.xpTimes} XP\u2069 زيادة',
            'إنجاز «غلبت صاحبك» و«الشلّة» لما تتحدى ٥ أصحاب',
          ])
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text('• $line', style: AppText.small.copyWith(fontSize: 14, color: AppColors.cream)),
            ),
        ],
      ),
    );
  }
}

/// A box to paste the friend's message into.
class _PasteDialog extends StatefulWidget {
  const _PasteDialog();

  @override
  State<_PasteDialog> createState() => _PasteDialogState();
}

class _PasteDialogState extends State<_PasteDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) _c.text = data!.text!;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF2E1846),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.gold, width: 2),
      ),
      title: Text('الصق رسالة التحدي', style: AppText.big.copyWith(fontSize: 22, color: AppColors.gold)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _c,
            minLines: 3,
            maxLines: 5,
            style: AppText.small.copyWith(color: AppColors.ink),
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.cream,
              hintText: 'الرسالة اللي فيها HRB-…',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _paste,
            icon: const Icon(Icons.content_paste_rounded, color: AppColors.gold),
            label: Text('لصق', style: AppText.button.copyWith(fontSize: 16, color: AppColors.gold)),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('إلغاء', style: AppText.button.copyWith(fontSize: 16, color: Colors.white60)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_c.text),
          child: Text('افتح', style: AppText.button.copyWith(fontSize: 18, color: AppColors.turquoise)),
        ),
      ],
    );
  }
}

class _ChallengeDialog extends StatelessWidget {
  const _ChallengeDialog({required this.code, required this.number});
  final ChallengeCode code;

  /// The level's, as this version counts them.
  final int number;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF2E1846),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.gold, width: 2),
      ),
      title: Text('⚔️ ${code.name} يتحدّاك!', style: AppText.big.copyWith(fontSize: 22, color: AppColors.gold)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(code.game.asset, width: 150, height: 110, fit: BoxFit.cover),
          ),
          const SizedBox(height: 8),
          Text('${code.game.title} • المرحلة $number', style: AppText.button.copyWith(fontSize: 18)),
          Text('نتيجته: ${code.score} نقطة', style: AppText.big.copyWith(fontSize: 24, color: AppColors.turquoise)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('بعدين', style: AppText.button.copyWith(fontSize: 16, color: Colors.white60)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text('قبلت التحدي!', style: AppText.button.copyWith(fontSize: 18, color: AppColors.coral)),
        ),
      ],
    );
  }
}
