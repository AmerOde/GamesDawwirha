import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ads/ads.dart';
import '../../content/items.dart';
import '../../core/music.dart';
import '../../core/nav.dart';
import '../../core/numbers.dart';
import '../../core/theme.dart';
import '../../features/game/winner_show.dart';
import '../../features/host/host_lines.dart';
import '../../features/host/salloum.dart';
import '../../features/rounds/round_widgets.dart';
import '../../game/game_controller.dart' show Standing;
import '../../game/titles.dart' show count;
import '../../harbouq/engine/progress.dart';
import '../../harbouq/widgets/level_up.dart';
import '../../harbouq/widgets/rank_plate.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/medal.dart';
import '../../widgets/music_spot.dart';
import '../../widgets/night_background.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../rival.dart';
import '../solo_game.dart';
import '../solo_lines.dart';
import '../solo_record.dart';
import '../solo_setup.dart';
import '../solo_widgets.dart';

/// The end of an evening against سلّوم: who wears the crown, what every round
/// brought, what it is worth, and who waits next.
class SoloWinnerView extends ConsumerStatefulWidget {
  const SoloWinnerView({super.key});

  @override
  ConsumerState<SoloWinnerView> createState() => _SoloWinnerViewState();
}

class _SoloWinnerViewState extends ConsumerState<SoloWinnerView> with SingleTickerProviderStateMixin, WinnerShow {
  late final SoloState game = ref.read(soloProvider)!;
  late final SoloRecord _record = ref.read(soloRecordProvider);
  bool get _won => game.lead > 0;

  /// The next of him, when this evening brought him.
  late final RivalForm? _new = _won && _record.tally(game.form).won == SoloNumbers.winsToOpen ? game.form.next : null;

  HarbouqStore? _store;
  LevelReward? _reward;
  bool _levelSeen = false;

  @override
  late final List<Standing> ranking = [
    for (final side in game.lead < 0 ? const [Side.him, Side.me] : Side.values)
      () {
        final p = game.playerOf(side);
        return Standing(
          label: p.name,
          emoji: p.emoji,
          avatar: side == Side.him ? HostMood.celebrating.asset : p.avatar,
          color: side.color,
          score: game.scoreOf(side),
          players: [p],
        );
      }(),
  ];

  late String _line = HostLines.pick(HostLines.drumroll);

  @override
  void initState() {
    super.initState();
    Ads.instance.partyFinished();
    _pay();
  }

  /// What it is worth in عالم حربوق: beating a better one is worth more, and
  /// playing at all is worth a little.
  int get _xp {
    final k = game.plan.length / SoloLength.normal.rounds;
    return switch (game.lead) {
      > 0 => (game.form.xp * k).round(),
      0 => (game.form.xp * k / 2).round(),
      _ => 10,
    };
  }

  Future<void> _pay() async {
    final store = await ref.read(harbouqStoreProvider.future);
    final reward = await store.bonus(_xp);
    if (!mounted) return;
    setState(() {
      _store = store;
      _reward = reward;
    });
  }

  @override
  void onReveal() => _line = HostLines.pick(
    game.lead == 0
        ? SoloLines.drawn
        : _won
        ? SoloLines.youWon
        : SoloLines.iWon,
    game.me.name,
  );

  Future<void> _again() async {
    await Ads.instance.betweenGames();
    if (!mounted) return;
    await beginSolo(ref, game.me, ref.read(soloRecordProvider).rival);
  }

  Future<void> _change() async {
    await Ads.instance.betweenGames();
    if (!mounted) return;
    ref.read(soloProvider.notifier).quit();
    swapScreen(context, const SoloSetupScreen());
  }

  Future<void> _home() async {
    await Ads.instance.betweenGames();
    if (!mounted) return;
    ref.read(soloProvider.notifier).quit();
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) => MusicSpot(
    MusicLevel.low,
    after: Duration(milliseconds: plan.all + 2000),
    child: Material(
      type: MaterialType.transparency,
      child: NightBackground(
        scene: GameScene.stage,
        veil: SceneVeil.soft,
        glow: revealed && !nobody ? AppColors.gold : null,
        child: Stack(
          children: [
            SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 6),
                  _header(),
                  // Up to the XP all is seen at once, and that there is more.
                  Expanded(
                    child: stage(keep: fitted(context, 214, 236) + (_new == null ? 0 : 46), under: _under()),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        HostRow(
                          mood: !revealed
                              ? HostMood.thinking
                              : _won
                              ? HostMood.sad
                              : game.lead == 0
                              ? HostMood.puzzled
                              : HostMood.laughing,
                          line: _line,
                          size: fitted(context, 80, 104),
                        ),
                        const SizedBox(height: 12),
                        _buttons(),
                        const SizedBox(height: 18),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ...overAll,
            if (_reward case LevelReward(:final levelUp?, :final gifts) when revealed && clock.isCompleted && !_levelSeen)
              Positioned.fill(
                child: LevelUp(level: levelUp, gifts: gifts, onTap: () => setState(() => _levelSeen = true)),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _header() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: SizedBox(
      height: 60,
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: AnimatedOpacity(
              opacity: revealed ? 1 : 0,
              duration: const Duration(milliseconds: 400),
              child: GameIconButton(icon: Icons.home_rounded, tooltip: 'الرئيسية', onPressed: revealed ? _home : null),
            ),
          ),
          Expanded(child: showTitle),
          const SizedBox(width: 52),
        ],
      ),
    ),
  );

  Widget _buttons() => AnimatedOpacity(
    opacity: revealed ? 1 : 0,
    duration: const Duration(milliseconds: 400),
    child: Row(
      spacing: 10,
      children: [
        Expanded(
          flex: 3,
          child: _new != null
              ? BigButton(
                  label: 'تحدّى ${_new.title}!',
                  sign: GameArt.duel,
                  shine: true,
                  color: AppColors.orange,
                  height: 60,
                  onPressed: revealed ? _again : null,
                )
              : BigButton(
                  label: switch (game.lead) {
                    > 0 => 'مرة ثانية',
                    0 => 'نحسمها!',
                    _ => 'أبي ثأري!',
                  },
                  icon: Icons.replay_rounded,
                  shine: true,
                  color: AppColors.orange,
                  height: 60,
                  onPressed: revealed ? _again : null,
                ),
        ),
        Expanded(
          flex: 2,
          child: BigButton(label: 'غيّر التحدي', color: const Color(0xFF6A3FC4), height: 60, onPressed: revealed ? _change : null),
        ),
      ],
    ),
  );

  // What is under the winner ------------------------------------------------

  List<Widget> _under() {
    var i = 0;
    Widget come(Widget child) => Padding(
      padding: EdgeInsets.only(bottom: fitted(context, 8, 12)),
      child: child.animate(delay: (1100 + 160 * i++).ms).fadeIn(duration: 240.ms).slideY(begin: .25, curve: Curves.easeOutBack),
    );
    final next = game.form.next, left = _record.winsLeft(game.form);
    return [
      come(_Scores(game)),
      if (_new != null)
        come(_Opened(_new))
      else if (next != null && left > 0)
        come(_note('🔒 ${next.full} ينتظرك: ${left == 1 ? 'فوز واحد وتوصله' : 'فوزين وتوصله'}'))
      else if (next == null && _won)
        come(
          _note(
            '👑 غلبت الأسطورة ${_record.tally(game.form).won == 1 ? 'لأول مرة! اسمك صار بالتاريخ' : '${count(_record.tally(game.form).won, 'مرة', 'مرتين', 'مرات')}!'}',
          ),
        ),
      if ((_reward, _store) case (final reward?, final store?)) come(_Worth(reward: reward, progress: store.progress)),
      come(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            _tile('${game.right}', game.right >= 3 && game.right <= 10 ? 'مرات نجحت' : 'مرة نجحت', AppColors.turquoise),
            _tile('${game.bestStreak}', 'ورا بعض', AppColors.orange),
            _tile('${_record.best}', game.mine >= _record.best && game.mine > 0 ? 'رقم جديد!' : 'أعلى نقاطك', AppColors.gold),
          ],
        ),
      ),
      come(_Log(game)),
      if (_record.traits.length >= 3) come(_File(_record.traits)),
    ];
  }

  Widget _note(String words) => Slab(
    look: SlabLook.night,
    radius: 20,
    rim: AppColors.orange,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
    child: SizedBox(
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(words, style: AppText.button.copyWith(fontSize: 18.5, color: AppColors.cream)),
      ),
    ),
  );

  Widget _tile(String value, String label, Color color) => Expanded(
    child: Slab(
      look: SlabLook.night,
      rim: color,
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: AppText.logo.copyWith(fontSize: 34, height: 1.3, color: color)),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, style: AppText.small.copyWith(color: AppColors.sand)),
          ),
        ],
      ),
    ),
  );
}

/// Both scores, big.
class _Scores extends StatelessWidget {
  const _Scores(this.game);
  final SoloState game;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _side(context, Side.me),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: ShowTitle.cream('ضد', size: 26)),
      _side(context, Side.him),
    ],
  );

  Widget _side(BuildContext context, Side side) {
    final ahead = game.scoreOf(side) >= game.scoreOf(side.other);
    return Expanded(
      child: Slab(
        look: ahead ? side.look : SlabLook.night,
        rim: ahead ? AppColors.gold : side.color,
        radius: 24,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            spacing: 9,
            children: [
              SideFace(game, side, size: fitted(context, 44, 50)),
              Text('${game.scoreOf(side)}', style: AppText.logo.copyWith(fontSize: 38, height: 1.3, color: Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The next of him has come.
class _Opened extends StatelessWidget {
  const _Opened(this.form);
  final RivalForm form;

  @override
  Widget build(BuildContext context) => Slab(
    look: SlabLook.gold,
    radius: 24,
    depth: 6,
    padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 14, 6),
    child: Row(
      spacing: 12,
      children: [
        Medal(
          size: 74,
          look: Side.him.look,
          core: SlabLook.night,
          child: SizedBox.square(dimension: 58, child: Salloum(mood: form.mood, size: 58)),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('خصم جديد!', style: AppText.button.copyWith(fontSize: 17, height: 1.25, color: const Color(0xFF8A3B06))),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(form.full, style: AppText.logo.copyWith(fontSize: 32, height: 1.25, color: AppColors.ink)),
              ),
              Text(form.about, style: AppText.small.copyWith(fontSize: 16, height: 1.25, color: AppColors.ink)),
            ],
          ),
        ),
      ],
    ),
  ).animate(delay: 1300.ms).shimmer(duration: 900.ms, color: Colors.white54);
}

/// The XP, on the plate with the rank.
class _Worth extends StatelessWidget {
  const _Worth({required this.reward, required this.progress});
  final LevelReward reward;
  final HarbouqProgress progress;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      Expanded(child: RankPlate(progress, gained: reward.xp)),
      Slab(
        look: SlabLook.violet,
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        child: Text(
          '+${reward.xp} XP',
          textDirection: TextDirection.ltr,
          style: AppText.big.copyWith(fontSize: 22, height: 1.3, color: AppColors.gold),
        ),
      ),
    ],
  );
}

/// What every round brought.
class _Log extends StatelessWidget {
  const _Log(this.game);
  final SoloState game;

  @override
  Widget build(BuildContext context) => Slab(
    look: SlabLook.night,
    radius: 24,
    gloss: false,
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text('حكاية السهرة', style: AppText.big.copyWith(fontSize: 21, color: AppColors.gold)),
            ),
            for (final side in Side.values) SizedBox(width: 62, child: Center(child: SideFace(game, side, size: 30))),
          ],
        ),
        for (final (i, line) in game.log.indexed)
          Container(
            margin: const EdgeInsets.only(top: 5),
            padding: const EdgeInsetsDirectional.fromSTEB(8, 2, 0, 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: i.isEven ? .07 : .03),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              spacing: 6,
              children: [
                SizedBox(
                  width: 26,
                  child: Text(line.emoji, style: const TextStyle(fontSize: 18, height: 1.3), textAlign: TextAlign.center),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(line.label, style: AppText.button.copyWith(fontSize: 17, color: AppColors.cream)),
                  ),
                ),
                _points(line.mine, line.mine > line.his, Side.me),
                _points(line.his, line.his > line.mine, Side.him),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _points(int n, bool more, Side side) => SizedBox(
    width: 56,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        '$n',
        textDirection: TextDirection.ltr,
        style: AppText.big.copyWith(fontSize: 19, height: 1.35, color: more ? Color.lerp(side.color, Colors.white, .3) : AppColors.sand.withValues(alpha: .7)),
      ),
    ),
  );
}

/// What he has found out about the player by now.
class _File extends StatelessWidget {
  const _File(this.traits);
  final Map<String, int> traits;

  @override
  Widget build(BuildContext context) {
    final top = traits.entries.toList()..sort((a, b) => b.value - a.value);
    return Slab(
      look: SlabLook.paper,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(14, 7, 14, 10),
      child: Column(
        children: [
          Text('🗂️ ملفّك عند سلّوم', style: AppText.big.copyWith(fontSize: 21, color: AppColors.ink)),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in top.take(3))
                Slab(
                  look: SlabLook.of(Side.him.color, text: Colors.white),
                  radius: 16,
                  depth: 3,
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 1),
                  child: Text(PairItem.traits[t.key]!, style: AppText.button.copyWith(fontSize: 18, color: Colors.white)),
                ),
            ],
          ),
          const SizedBox(height: 5),
          Text('كل ما لعبتوا «أقرا أفكارك»، يعرفك أكثر', style: AppText.small.copyWith(color: AppColors.ink.withValues(alpha: .7))),
        ],
      ),
    );
  }
}
