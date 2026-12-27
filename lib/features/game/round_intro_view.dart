import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/numbers.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../game/models.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/juice.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/night_background.dart';
import '../../widgets/round_progress.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';

/// "الجولة 2 من 5": سلّوم presents the round and its rules.
class RoundIntroView extends ConsumerStatefulWidget {
  const RoundIntroView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<RoundIntroView> createState() => _RoundIntroViewState();
}

class _RoundIntroViewState extends ConsumerState<RoundIntroView> {
  late final _line = widget.game.multiplier > 1
      ? HostLines.pick(HostLines.lastRound)
      : HostLines.pick(switch (widget.game.round) {
          RoundType.trivia => HostLines.triviaIntro,
          RoundType.whoAmongUs => HostLines.whoIntro,
          RoundType.actIt => HostLines.actIntro,
          RoundType.proverb => HostLines.proverbIntro,
          RoundType.fingers => HostLines.fingersIntro,
          RoundType.dialect => HostLines.dialectIntro,
          RoundType.wheel => HostLines.triviaIntro,
        });

  @override
  void initState() {
    super.initState();
    Sfx.instance.play(Sound.drumroll);
    // The title lands with a thump you can feel.
    Future<void>.delayed(const Duration(milliseconds: 520), () {
      if (!mounted) return;
      Sfx.instance
        ..play(Sound.slam)
        ..heavy();
    });
  }

  @override
  void dispose() {
    Sfx.instance.stop(Sound.drumroll);
    super.dispose();
  }

  static const _fourChoices = '${PartyNumbers.triviaOptions} خيارات و${PartyNumbers.triviaSeconds} ثانية، والأسرع ياخذ أكثر';

  /// Point values follow the last round's ×2, so the rules match the banner.
  static List<String> _rules(RoundType t, int x, {bool solo = false}) => switch (t) {
    RoundType.dialect when solo => const ['تسمع جملة بلهجة، وتخمّن من وين', _fourChoices, '🔇 الجوال صامت؟ الجملة تنكتب بدال ما تنسمع'],
    RoundType.trivia when solo => const ['${PartyNumbers.soloTurns} أسئلة ورا بعض', _fourChoices, '⭐ واحد منهم سؤال ذهبي: دبل'],
    RoundType.proverb when solo => [
      'سلّوم يقول أول المثل',
      'كمّله بصوت عالي، وبعدها اكشف الجواب',
      'عرفته؟ اكبس على صورتك: ${PartyNumbers.proverbPoints * x} نقطة',
    ],
    RoundType.dialect => const [
      'كل واحد يسمع جملة بلهجة، والجوال يلفّ',
      'خمّن من وين: ${PartyNumbers.triviaOptions} خيارات و${PartyNumbers.triviaSeconds} ثانية',
      '🔇 الجوال صامت؟ الجملة تنكتب بدال ما تنسمع',
    ],
    RoundType.trivia => const ['كل واحد يجيه سؤال، والجوال يلفّ', _fourChoices, '⭐ واحد منكم يجيه السؤال الذهبي: دبل'],
    RoundType.whoAmongUs => [
      'سؤال للكل، والجوال يلفّ للتصويت',
      'كل واحد يصوّت سرّاً لواحد من القعدة',
      'اللي يصوّت مع الأغلبية ياخذ ${PartyNumbers.whoPoints * x}',
    ],
    RoundType.actIt => [
      'اللي معه الجوال يحطه على جبينه',
      'الباقين يمثّلون الكلمة بدون ما يقولونها',
      'ميّل لتحت = صح  •  لفوق = تخطّي',
      '${PartyNumbers.actSeconds} ثانية، وكل كلمة بـ${PartyNumbers.actPoints * x}',
      '🎲 بعض الأدوار فيها تحدّي: الكلمة بـ${PartyNumbers.twistPoints * x}',
    ],
    RoundType.proverb => ['سلّوم يقول أول المثل', 'أسرع واحد يصرخ بالكمّلة', 'ماسك الجوال يختار مين سبق: ${PartyNumbers.proverbPoints * x} نقطة'],
    RoundType.fingers => const [
      'حطّوا الجوال بالنص، وكل واحد يحط إصبع وحدة',
      '⚡ أسرع واحد • 💣 القنبلة • 🍀 إصبع الحظ',
      'سلّوم يشرح كل تحدي قبل لا يبدأ',
      'بعدها قولوا له إصبع مين فاز 👑',
    ],
    RoundType.wheel => const [],
  };

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    // Small phones (about 640dp tall) get tighter art and type so the start
    // button stays on screen.
    final compact = MediaQuery.sizeOf(context).height < 700;
    return NightBackground(
      scene: g.round.scene,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Column(
            children: [
              SizedBox(height: compact ? 10 : 24),
              RoundProgress(current: g.roundIndex, total: g.roundCount).animate().fadeIn().slideY(begin: -.5),
              const Spacer(),
              // The round's icon on turning light rays, then its name slams in.
              SizedBox.square(
                dimension: compact ? 110 : 150,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    OverflowBox(
                      maxWidth: compact ? 260 : 340,
                      maxHeight: compact ? 260 : 340,
                      child: SunRays(size: compact ? 260 : 340, color: g.multiplier > 1 ? AppColors.orange : AppColors.gold),
                    ).animate().fadeIn(duration: 600.ms).scale(begin: const Offset(.3, .3), curve: Curves.easeOutCubic, duration: 700.ms),
                    GameIcon(emoji: g.round.emoji, asset: g.round.art, size: compact ? 66 : 96)
                        .animate()
                        .scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 1000.ms)
                        .then()
                        .shake(hz: 3, rotation: .06, duration: 500.ms)
                        .then()
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .moveY(begin: 0, end: -6, duration: 1300.ms, curve: Curves.easeInOut),
                  ],
                ),
              ),
              Text(
                    g.round.label,
                    style: AppText.logo.copyWith(
                      fontSize: compact ? 44 : 60,
                      color: AppColors.gold,
                      shadows: const [
                        Shadow(color: Color(0xFF7A4A00), offset: Offset(0, 4)),
                        Shadow(color: Colors.black54, blurRadius: 16),
                      ],
                    ),
                  )
                  .animate(delay: 250.ms)
                  .fadeIn(duration: 120.ms)
                  .scale(begin: const Offset(2.6, 2.6), curve: Curves.easeInCubic, duration: 270.ms)
                  .then()
                  .shake(hz: 5, offset: const Offset(0, 4), duration: 260.ms)
                  .then(delay: 300.ms)
                  .shimmer(duration: 1100.ms, color: Colors.white70),
              if (g.multiplier > 1)
                Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                      decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(18)),
                      child: Text('🔥 الجولة الأخيرة: كل النقاط دبل', style: AppText.button.copyWith(fontSize: 20, color: Colors.white)),
                    )
                    .animate(delay: 500.ms)
                    .scale(begin: const Offset(.4, .4), curve: Curves.elasticOut, duration: 900.ms)
                    .then()
                    .shimmer(duration: 1200.ms, color: AppColors.gold),
              SizedBox(height: compact ? 8 : 18),
              for (final (i, r) in _rules(g.round, g.multiplier, solo: g.roster.length == 1).indexed)
                Padding(
                  padding: EdgeInsets.only(bottom: compact ? 4 : 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.star_rounded, color: AppColors.turquoise, size: 22),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(r, style: AppText.body.copyWith(fontSize: compact ? 16 : 19)),
                      ),
                    ],
                  ),
                ).animate(delay: (500 + 120 * i).ms).fadeIn().slideX(begin: .2),
              const Spacer(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Salloum(mood: HostMood.announcing, size: compact ? 76 : 100),
                  const SizedBox(width: 6),
                  Expanded(child: SpeechBubble(text: _line, maxWidth: 400)),
                ],
              ).animate(delay: 700.ms).fadeIn().slideY(begin: .3),
              SizedBox(height: compact ? 8 : 14),
              BigButton(label: 'يلا!', icon: Icons.play_arrow_rounded, shine: true, onPressed: () => ref.read(gameProvider.notifier).beginRound()),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }
}
