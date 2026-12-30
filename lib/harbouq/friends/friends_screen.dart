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
import '../../features/host/salloum.dart' show Talk;
import '../../widgets/art_image.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_dialog.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/gold_frame.dart';
import '../../widgets/juice.dart';
import '../../widgets/load_failed.dart';
import '../../widgets/medal.dart';
import '../../widgets/night_background.dart';
import '../../widgets/sadu.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../../widgets/still_paint.dart';
import '../engine/content.dart';
import '../engine/progress.dart';
import '../engine/ranks.dart';
import '../harbouq_game.dart';
import '../host/harbouq.dart';
import '../road/road.dart';
import '../screens/play_screen.dart';
import '../widgets/loot.dart';
import '../widgets/note_card.dart';
import '../widgets/rank_plate.dart';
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

  /// The road, or null once it is said that it didn't load.
  Future<Road?> _road() async {
    try {
      return await ref.read(roadProvider.future);
    } catch (e, st) {
      Telemetry.error(e, st, where: 'challenge road');
      if (!mounted) return null;
      ref.invalidate(roadProvider);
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

    final game = code.game;
    if (game == null || !code.isPlayable) return _say('هالتحدي من نسخة قديمة من اللعبة… خلّه يتحداك من جديد!', HarbouqMood.thinking);
    if (!remote.isOn(game)) return _say('«${game.title}» أعدّلها شوي… خلّ الرسالة عندك والصقها بعدين', HarbouqMood.thinking);
    HarbouqLevel? stop;
    if (game == HarbouqGame.road) {
      final road = await _road();
      if (road == null || !mounted) return;
      stop = road.byId(code.level);
      if (stop == null) return _say('هالتحدي من نسخة أحدث من اللعبة… حدّثها وارجع', HarbouqMood.shocked);
    }
    final go = await showDialog<bool>(
      context: context,
      builder: (_) => _ChallengeDialog(code: code, game: game, stop: stop),
    );
    if (go != true || !mounted) return;
    await pushScreen(context, stop == null ? HarbouqPlayScreen.run(game, challenge: code) : HarbouqPlayScreen.road(stop.id, challenge: code));
    ref.invalidate(harbouqStoreProvider);
  }

  /// Challenges friends with the best score on the last stop that was played.
  Future<void> _scoreChallenge(HarbouqProgress p) async {
    const playFirst = 'العب أي محطة أول، وبعدين تحدّاهم بنتيجتك 😉';
    final last = p.lastGame == HarbouqGame.road.id ? p.lastLevel : null;
    final best = last == null ? 0 : p.record(HarbouqGame.road, last).best;
    if (last == null || best == 0) return _say(playFirst);
    final road = await _road();
    if (road == null || !mounted) return;
    final stop = road.byId(last);
    if (stop == null) return _say(playFirst);
    await shareChallenge(
      context,
      ref,
      game: HarbouqGame.road,
      level: stop,
      score: best,
      aids: {
        for (final perk in Perk.values)
          if (p.has(perk)) perk,
      },
    );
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
          'المستوى ${p.playerLevel} • ⭐ ${p.totalStars + (ref.read(caseStoreProvider).value?.progress.total ?? 0)} • 🏅 ${p.achieved} إنجاز',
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
    // It scrolls on behind the bars of the phone.
    final bars = MediaQuery.paddingOf(context);
    return Scaffold(
      body: NightBackground(
        scene: GameScene.harbouq,
        veil: SceneVeil.strong,
        child: ListView(
          padding: EdgeInsets.fromLTRB(14, bars.top + 8, 14, bars.bottom + 24),
          children: [
            Row(
              children: [
                GameIconButton.back(context),
                Expanded(
                  child: Column(
                    children: [
                      const ShowTitle('تحدي الأصدقاء', size: 38),
                      Text('نافس أصحابك وشارك نتيجتك!', style: AppText.small.copyWith(color: AppColors.cream)),
                    ],
                  ),
                ),
                // As wide as the button on the other side.
                const SizedBox(width: 44),
              ],
            ),
            const SizedBox(height: 14),
            _VersusCard(
              progress: p,
              rival: friends.firstOrNull,
            ).animate().fadeIn(duration: 200.ms).scale(begin: const Offset(.9, .9), curve: Curves.easeOutBack),
            const SizedBox(height: 14),
            _FriendsRow(friends: friends, onAdd: _openCode),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: Talk(_line, tailOnRight: false)),
                const SizedBox(width: 4),
                HarbouqMedal(mood: _mood, size: 100),
              ],
            ),
            const SizedBox(height: 12),
            BigButton(label: 'عندي تحدي من صاحبي', icon: Icons.content_paste_rounded, color: AppColors.coral, shine: true, onPressed: _openCode),
            const SizedBox(height: 12),
            _Action(
              art: GameArt.bigTrophy,
              color: const Color(0xFF3F63D8),
              title: 'تحدي النتيجة',
              sub: 'تحدّاهم بأعلى نتيجة بآخر محطة لعبتها',
              onTap: () => _scoreChallenge(p),
            ),
            _Action(art: GameArt.chat, color: const Color(0xFF2A9E58), title: 'دعوة أصدقاء', sub: 'ادعهم يلعبون معك', onTap: _invite),
            _Action(art: GameArt.star, color: const Color(0xFFD9691B), title: 'مشاركة نتيجتي', sub: 'لقبك ومستواك ونجومك', onTap: () => _shareMine(p)),
            const SizedBox(height: 10),
            const _Rewards(),
          ],
        ),
      ),
    );
  }
}

/// You against the friend you have played most, on two halves of a stage.
class _VersusCard extends StatelessWidget {
  const _VersusCard({required this.progress, required this.rival});
  final HarbouqProgress progress;
  final FriendRecord? rival;

  static const _medal = 86.0;

  @override
  Widget build(BuildContext context) {
    final r = rival;
    Widget side({required Widget medal, required String name, required String sub, required bool crown}) => Expanded(
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              medal,
              if (crown) Positioned(top: -25, child: const ArtImage(GameArt.crown, height: 38)),
            ],
          ),
          const SizedBox(height: 5),
          ShowTitle.cream(name, size: 25),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(sub, style: AppText.small.copyWith(fontSize: 14, height: 1.2, color: const Color(0xFFFFEFC9))),
          ),
        ],
      ),
    );
    return GoldFrame(
      radius: 26,
      child: StillPaint(
        painter: const _StagePainter(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 24, 8, 12),
          child: Row(
            children: [
              side(
                medal: Medal(
                  size: _medal,
                  core: RankPlate.core,
                  child: const ArtImage(GameArt.magnifier, height: _medal * .56),
                ),
                name: 'أنت',
                sub: '${progress.title} • ${progress.playerLevel}',
                crown: r != null && r.wins > r.losses,
              ),
              Column(
                children: [
                  const ArtImage(GameArt.duel, height: 66).restless((a) => a.scaleXY(begin: 1, end: 1.08, duration: 900.ms, curve: Curves.easeInOut)),
                  if (r != null)
                    Slab(
                      look: SlabLook.gold,
                      radius: 13,
                      depth: 4,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        '${r.losses} - ${r.wins}',
                        textDirection: TextDirection.ltr,
                        style: AppText.big.copyWith(fontSize: 21, height: 1.35, color: AppColors.ink),
                      ),
                    ),
                ],
              ),
              if (r == null)
                side(
                  medal: Medal.text('؟', size: _medal, core: SlabLook.night),
                  name: 'منافسك',
                  sub: 'تحدّى أول صاحب',
                  crown: false,
                )
              else
                side(
                  medal: Medal.text(r.name.characters.first, size: _medal, core: SlabLook.wrong),
                  name: r.name,
                  sub: 'آخر نتيجة: ${r.lastScore}',
                  crown: r.losses > r.wins,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The two halves: yours is violet, theirs red, with a slanted golden edge
/// between them.
class _StagePainter extends StillPainter {
  const _StagePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size, slant = size.height * .16, middle = size.width / 2;
    Paint light(Color near, Color far, Alignment from) => Paint()..shader = RadialGradient(center: from, radius: 1.1, colors: [near, far]).createShader(box);
    final theirs = Path()..addPolygon([Offset.zero, Offset(middle + slant, 0), Offset(middle - slant, size.height), Offset(0, size.height)], true);
    canvas
      ..drawRect(box, light(const Color(0xFF9A63F2), const Color(0xFF3C1C82), const Alignment(.55, -.3)))
      ..save()
      ..clipPath(theirs)
      ..drawRect(box, light(const Color(0xFFF0586A), const Color(0xFF7C1530), const Alignment(-.55, -.3)))
      ..restore();
    Sadu.field(canvas, box, Colors.white.withValues(alpha: .07), step: 26);
    Paint edge(Color color, double wide) => Paint()
      ..color = color
      ..strokeWidth = wide;
    final from = Offset(middle + slant * 1.1, -size.height * .05), to = Offset(middle - slant * 1.1, size.height * 1.05);
    canvas
      ..drawLine(from, to, edge(const Color(0xFF3A1206), 9))
      ..drawLine(from, to, edge(AppColors.gold, 4.5));
  }

  @override
  Object get traits => _StagePainter;

  @override
  double over(Size size) => 0;
}

/// The colors of the friends, one after the other.
const _friendLooks = [SlabLook.wrong, SlabLook.right, RankPlate.core, SlabLook.violet];

class _FriendsRow extends StatelessWidget {
  const _FriendsRow({required this.friends, required this.onAdd});
  final List<FriendRecord> friends;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.topCenter,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 15),
        child: Slab(
          look: SlabLook.night,
          rim: AppColors.gold,
          radius: 24,
          padding: const EdgeInsets.fromLTRB(6, 22, 6, 9),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Bubble(onTap: onAdd, label: 'إضافة صديق', child: Medal.icon(Icons.add_rounded, size: 60)),
                      for (final (i, f) in friends.indexed)
                        _Bubble(
                          label: f.name,
                          sub: '${f.wins}-${f.losses}',
                          child: Medal.text(f.name.characters.first, size: 60, core: _friendLooks[i % _friendLooks.length]),
                        ),
                    ],
                  ),
                ),
                if (friends.isEmpty) Text('لما تلعب تحدي صاحب، يطلع هنا', style: AppText.small.copyWith(fontSize: 14, color: const Color(0xFFC3B6E0))),
              ],
            ),
          ),
        ),
      ),
      Slab(
        look: SlabLook.gold,
        radius: 14,
        depth: 4,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Text('أصدقاؤك', style: AppText.big.copyWith(fontSize: 19, height: 1.45, color: AppColors.ink)),
      ),
    ],
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.label, required this.child, this.sub, this.onTap});
  final String label;
  final String? sub;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => PressScale(
    onTap: onTap,
    child: SizedBox(
      width: 88,
      child: Column(
        children: [
          child,
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: AppText.small.copyWith(fontSize: 14, height: 1.2, color: AppColors.cream)),
            ),
          ),
          if (sub case final sub?)
            Text(
              sub,
              textDirection: TextDirection.ltr,
              style: AppText.big.copyWith(fontSize: 15, height: 1.2, color: AppColors.gold),
            ),
        ],
      ),
    ),
  );
}

class _Action extends StatelessWidget {
  const _Action({required this.art, required this.color, required this.title, required this.sub, required this.onTap});
  final String art, title, sub;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: PressSlab(
      look: SlabLook.of(color, text: Colors.white),
      radius: 21,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Row(
        spacing: 12,
        children: [
          ArtImage(art, width: 50, height: 50),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.big.copyWith(fontSize: 22, height: 1.25, color: Colors.white)),
                Text(sub, style: AppText.small.copyWith(fontSize: 14, height: 1.25, color: const Color(0xFFFFEFC9))),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 30),
        ],
      ),
    ),
  );
}

class _Rewards extends ConsumerWidget {
  const _Rewards();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remote = ref.watch(remoteProvider);
    Widget line(Widget sign, String text) => Row(
      spacing: 10,
      children: [
        SizedBox(
          width: 104,
          child: FittedBox(fit: BoxFit.scaleDown, child: sign),
        ),
        Expanded(
          child: Text(text, style: AppText.button.copyWith(fontSize: 16, height: 1.35, color: AppColors.ink)),
        ),
      ],
    );
    return NoteCard(
      color: const Color(0xFF7A45D8),
      label: 'مكافآت الأصدقاء',
      art: GameArt.gift,
      padding: const EdgeInsets.fromLTRB(10, 26, 12, 10),
      child: Column(
        spacing: 8,
        children: [
          line(Loot(art: GameArt.lightning, text: '\u2066+${remote[Dial.xpDuel] * remote.xpTimes} XP\u2069'), 'كل تحدي تلعبه'),
          line(Loot(art: GameArt.lightning, text: '\u2066+${remote[Dial.xpDuelWin] * remote.xpTimes} XP\u2069'), 'زيادة إذا غلبت صاحبك'),
          line(const ArtImage(GameArt.trophy, height: 38), 'إنجاز «غلبت صاحبك»، و«الشلّة» لما تتحدى 5 أصحاب'),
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
  Widget build(BuildContext context) => GameDialog(
    title: 'الصق رسالة التحدي',
    color: const Color(0xFFD9404F),
    choices: [DialogChoice('افتح', () => Navigator.of(context).pop(_c.text)), DialogChoice.quiet('إلغاء', () => Navigator.of(context).pop())],
    child: Column(
      spacing: 10,
      children: [
        PaperField(controller: _c, lines: 3, hint: 'الرسالة اللي فيها HRB-…'),
        PressSlab(
          look: SlabLook.gold,
          radius: 15,
          depth: 4,
          onTap: _paste,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 7,
            children: [
              const Icon(Icons.content_paste_rounded, color: AppColors.ink, size: 21),
              Text('لصق', style: AppText.button.copyWith(fontSize: 18, color: AppColors.ink)),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ChallengeDialog extends StatelessWidget {
  const _ChallengeDialog({required this.code, required this.game, required this.stop});
  final ChallengeCode code;
  final HarbouqGame game;

  /// Of the road; null for a run.
  final HarbouqLevel? stop;

  @override
  Widget build(BuildContext context) => GameDialog(
    title: '${code.name} يتحدّاك!',
    color: const Color(0xFFD9404F),
    art: GameArt.duel,
    choices: [DialogChoice('قبلت التحدي!', () => Navigator.of(context).pop(true)), DialogChoice.quiet('بعدين', () => Navigator.of(context).pop(false))],
    child: Column(
      spacing: 6,
      children: [
        SizedBox(
          width: 206,
          height: 136,
          child: GoldFrame(
            wide: 6,
            radius: 18,
            child: Image.asset(game.asset, fit: BoxFit.cover, width: double.infinity, height: double.infinity, filterQuality: FilterQuality.medium),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          stop == null ? game.title : 'محطة «${stop!.title}»',
          textAlign: TextAlign.center,
          style: AppText.button.copyWith(fontSize: 18, color: AppColors.ink),
        ),
        Text(
          'نتيجته: ${code.score} نقطة${code.solved == null ? '' : '، وحل ${code.solved}'}',
          textAlign: TextAlign.center,
          style: AppText.big.copyWith(fontSize: 27, height: 1.25, color: SlabLook.right.side),
        ),
        if (stop == null) Text('نفس ألغازه بالضبط', style: AppText.small.copyWith(fontSize: 15, color: const Color(0xFF8A5A1E))),
      ],
    ),
  );
}
