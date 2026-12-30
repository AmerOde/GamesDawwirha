import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/music.dart';
import '../core/nav.dart';
import '../core/sfx.dart';
import '../core/telemetry.dart';
import '../core/theme.dart';
import '../features/host/host_lines.dart';
import '../features/rounds/round_widgets.dart';
import '../game/models.dart';
import '../game/setup_providers.dart';
import '../harbouq/engine/progress.dart';
import '../harbouq/host/harbouq.dart';
import '../harbouq/widgets/gift_picture.dart';
import '../harbouq/widgets/hint_pill.dart';
import '../harbouq/widgets/landing_stars.dart';
import '../harbouq/widgets/loot.dart';
import '../harbouq/widgets/rank_plate.dart';
import '../harbouq/widgets/thing.dart';
import '../widgets/art_image.dart';
import '../widgets/background_theme.dart';
import '../widgets/big_button.dart';
import '../widgets/fit.dart';
import '../widgets/game_icon.dart';
import '../widgets/game_icon_button.dart';
import '../widgets/ink_stamp.dart';
import '../widgets/juice.dart';
import '../widgets/medal.dart';
import '../widgets/music_spot.dart';
import '../widgets/name_plate.dart';
import '../widgets/night_background.dart';
import '../widgets/player_avatar.dart';
import '../widgets/scroll_shade.dart';
import '../widgets/show_card.dart';
import '../widgets/show_title.dart';
import '../widgets/slab.dart';
import '../widgets/woven_title.dart';
import 'case_file.dart';
import 'case_pieces.dart';

enum _Stage { intro, investigate, accuse, groupSetup, pass, pick, reveal, done }

/// One case: the story, the evidence and the statements, then the
/// accusation. Alone it is a detective game with stars; with friends the
/// phone goes round and everyone accuses in secret.
class CaseScreen extends ConsumerStatefulWidget {
  const CaseScreen({super.key, required this.cases, required this.index, required this.store});
  final List<CaseFile> cases;
  final int index;
  final CaseStore store;

  @override
  ConsumerState<CaseScreen> createState() => _CaseScreenState();
}

class _CaseScreenState extends ConsumerState<CaseScreen> {
  late final CaseFile _c = widget.cases[widget.index];
  late final CaseAttempt _a = CaseAttempt(_c);
  late final List<Suspect> _lineup = _c.lineup;
  _Stage _stage = _Stage.intro;
  bool _group = false;
  late String _line = HostLines.pick(HostLines.caseIntro);
  HarbouqMood _mood = HarbouqMood.thinking;
  int _shake = 0;

  /// What a solved case paid into عالم حربوق, and how far the player is with it.
  LevelReward? _reward;
  HarbouqProgress? _progress;

  /// Group mode: the detectives and what each one picked.
  List<Player> _detectives = [];
  final List<String> _picks = [];
  bool _revealed = false;

  /// What is still to come at the end.
  Timer? _soon;

  @override
  void dispose() {
    _soon?.cancel();
    super.dispose();
  }

  Color _colorOf(Suspect s) => suspectColors[_lineup.indexOf(s) % suspectColors.length];

  void _go(_Stage s) => setState(() => _stage = s);

  void _start(bool group) {
    _group = group;
    _turn(_Stage.investigate);
  }

  /// Over to the clues, or to the suspects. A hint is not forgotten there.
  void _turn(_Stage to) {
    _line = _a.hintUsed ? _hinted : HostLines.pick(to == _Stage.accuse ? HostLines.caseAccuse : HostLines.caseLook);
    _mood = _a.hintUsed ? HarbouqMood.idea : HarbouqMood.thinking;
    _go(to);
  }

  String get _hinted => '💡 ${_c.hint}';

  void _hint() {
    Sfx.instance
      ..play(Sound.flip)
      ..light();
    setState(() {
      _a.hint();
      _line = _hinted;
      _mood = HarbouqMood.idea;
    });
  }

  void _accuse(Suspect s) {
    final right = _a.accuse(s.id);
    if (right) {
      // The stars land first, each with a sound of its own.
      Sfx.instance.heavy();
      _soon = Timer(const Duration(milliseconds: 1300), () => Sfx.instance.play(Sound.win));
    } else {
      Sfx.instance
        ..play(Sound.wrong)
        ..medium();
    }
    setState(() {
      if (_a.done) {
        _line = HostLines.pick(right ? HostLines.caseSolved : HostLines.caseFailed);
        _mood = right ? HarbouqMood.win : HarbouqMood.lose;
        _stage = _Stage.done;
      } else {
        _shake++;
        _line = HostLines.pick(HostLines.caseWrong);
        _mood = HarbouqMood.shocked;
      }
    });
    if (_a.done) _settle();
  }

  /// Saves the case's stars and pays its XP into عالم حربوق.
  Future<void> _settle() async {
    Telemetry.event('case_done', {'case': _c.id, 'solved': _a.outcome == CaseOutcome.solved, 'stars': _a.stars, 'detectives': 1});
    final old = widget.store.progress.starsFor(_c.id);
    await widget.store.record(_c.id, _a.stars);
    if (_a.outcome != CaseOutcome.solved) return;
    final harbouq = await ref.read(harbouqStoreProvider.future);
    final reward = await harbouq.solveCase(oldStars: old, stars: _a.stars);
    ref.invalidate(harbouqStoreProvider);
    if (!mounted) return;
    setState(() {
      _reward = reward;
      _progress = harbouq.progress;
    });
  }

  void _startGroup(List<Player> detectives) {
    _detectives = detectives;
    _picks.clear();
    _go(_Stage.pass);
  }

  void _pick(Suspect s) {
    Sfx.instance
      ..play(Sound.pop)
      ..medium();
    _picks.add(s.id);
    if (_picks.length < _detectives.length) {
      _go(_Stage.pass);
      return;
    }
    widget.store.record(_c.id, 0);
    Telemetry.event('case_done', {'case': _c.id, 'solved': _picks.contains(_c.culprit), 'stars': 0, 'detectives': _detectives.length});
    Sfx.instance.play(Sound.drumroll);
    setState(() {
      _stage = _Stage.reveal;
      _line = HostLines.pick(HostLines.caseReveal);
      _mood = HarbouqMood.thinking;
    });
    _soon = Timer(const Duration(milliseconds: 1800), () {
      if (!mounted) return;
      Sfx.instance
        ..play(Sound.win)
        ..heavy();
      setState(() {
        _revealed = true;
        _mood = HarbouqMood.win;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _stage == _Stage.intro || _stage == _Stage.done || _revealed,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_stage == _Stage.accuse || _stage == _Stage.groupSetup) _turn(_Stage.investigate);
        if (_stage == _Stage.investigate) _go(_Stage.intro);
        if (_stage == _Stage.pass || _stage == _Stage.pick) {
          _picks.clear();
          _go(_Stage.investigate);
        }
      },
      child: MusicSpot(
        MusicLevel.none,
        child: Scaffold(
          body: NightBackground(
            scene: GameScene.investigation,
            veil: SceneVeil.strong,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    const SizedBox(height: 8),
                    _TopBar(file: _c, number: widget.index + 1),
                    const SizedBox(height: 8),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 350),
                        transitionBuilder: zoomFadeTransition,
                        child: KeyedSubtree(key: ValueKey('$_stage-${_picks.length}'), child: _body()),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() => switch (_stage) {
    _Stage.intro => _IntroView(file: _c, line: _line, onSolo: () => _start(false), onGroup: () => _start(true)),
    _Stage.investigate => _investigate(),
    _Stage.accuse => _accuseView(),
    _Stage.groupSetup => _GroupSetup(roster: ref.read(rosterProvider), onStart: _startGroup),
    _Stage.pass => HandOffPanel(player: _detectives[_picks.length], title: 'عطوا الجوال لـ', hint: 'والباقين لا يطالعون 🙈', onReady: () => _go(_Stage.pick)),
    _Stage.pick => _pickView(),
    _Stage.reveal => _revealView(),
    _Stage.done => _doneView(),
  };

  Widget _investigate() {
    return Column(
      children: [
        Expanded(
          child: ScrollShade(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 14),
              children: [
                ClueBoard(_c.evidence),
                const SizedBox(height: 12),
                const WovenTitle('وش قالوا'),
                const SizedBox(height: 6),
                for (final (i, s) in _lineup.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: StatementCard(suspect: s, color: _colorOf(s), cleared: _a.wrong.contains(s.id)),
                  ).animate(delay: (260 + 80 * i).ms).fadeIn(duration: 200.ms).slideX(begin: .15, curve: Curves.easeOutBack),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        HarbouqRow(
          mood: _mood,
          line: _line,
          size: fitted(context, 80, 92),
          below: _group ? null : HintPill.own(on: !_a.hintUsed, onTap: _hint),
        ),
        const SizedBox(height: 9),
        BigButton(
          label: _group ? 'اتّهموا سرّاً' : 'اتّهم',
          icon: Icons.gavel_rounded,
          color: AppColors.coral,
          height: 60,
          onPressed: () => _group ? _go(_Stage.groupSetup) : _turn(_Stage.accuse),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _accuseView() {
    return Column(
      children: [
        Expanded(
          child: SuspectBoard(
            suspects: _lineup,
            colorOf: _colorOf,
            cleared: _a.wrong,
            onTap: _accuse,
          ).animate(key: ValueKey(_shake), target: _shake == 0 ? 0 : 1).shake(hz: 5, offset: const Offset(10, 0), duration: 450.ms),
        ),
        const SizedBox(height: 6),
        if (_a.wrong.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: const InfoChip(text: 'بقت لك محاولة وحدة ☝️', color: AppColors.coral).animate().scale(curve: Curves.elasticOut, duration: 700.ms),
          ),
        HarbouqRow(mood: _mood, line: _line, size: fitted(context, 78, 92)),
        const SizedBox(height: 10),
        BigButton(label: 'ارجع للأدلة', icon: Icons.search_rounded, color: const Color(0xFF6A3FC4), height: 58, onPressed: () => _turn(_Stage.investigate)),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _pickView() {
    final detective = _detectives[_picks.length];
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: NamePlate(
            emoji: detective.emoji,
            avatar: detective.avatar,
            name: detective.name,
            color: detective.color,
            high: 40,
            look: SlabLook.violet,
            ring: AppColors.gold,
          ),
        ),
        const SizedBox(height: 4),
        Text('اختار بسرّية 🤫', style: AppText.body.copyWith(height: 1.3)),
        const SizedBox(height: 6),
        Expanded(
          child: SuspectBoard(suspects: _lineup, colorOf: _colorOf, onTap: _pick),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _revealView() {
    final culprit = _c.culpritSuspect;
    final right = rightDetectives(_c, _picks).toSet();
    if (!_revealed) {
      return Middle(
        children: [
          const ArtImage(
            GameArt.drum,
            height: 150,
          ).restless((a) => a.scaleXY(begin: .9, end: 1.12, duration: 250.ms).rotate(begin: -.02, end: .02, duration: 250.ms)),
          const SizedBox(height: 22),
          HarbouqRow(mood: _mood, line: _line),
        ],
      );
    }
    return Column(
      children: [
        Expanded(
          child: ScrollShade(
            child: ListView(
              padding: const EdgeInsets.only(top: 10, bottom: 14),
              children: [
                CulpritCard(suspect: culprit, color: _colorOf(culprit), solution: _c.solution, caught: right.isNotEmpty),
                const SizedBox(height: 14),
                WovenTitle(right.isEmpty ? 'ولا واحد كشفه!' : 'المحققين الشاطرين'),
                const SizedBox(height: 8),
                for (final (i, p) in _detectives.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: AccusedRow(
                      face: PlayerAvatar(emoji: p.emoji, avatar: p.avatar, color: p.color, size: 42, ring: right.contains(i) ? AppColors.gold : null),
                      name: p.name,
                      picked: _c.suspects.firstWhere((s) => s.id == _picks[i]),
                      color: _colorOf(_c.suspects.firstWhere((s) => s.id == _picks[i])),
                      right: right.contains(i),
                    ),
                  ).animate(delay: (300 + 120 * i).ms).fadeIn(duration: 200.ms).slideX(begin: .2, curve: Curves.easeOutBack),
              ],
            ),
          ),
        ),
        _NextButtons(cases: widget.cases, index: widget.index, store: widget.store),
      ],
    );
  }

  Widget _doneView() => Column(
    children: [
      Expanded(
        child: LayoutBuilder(
          builder: (context, room) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: room.maxHeight),
              child: Center(
                child: Squeeze(high: room.maxHeight, least: .74, child: _story()),
              ),
            ),
          ),
        ),
      ),
      _NextButtons(cases: widget.cases, index: widget.index, store: widget.store),
    ],
  );

  /// How it ended: the stars on the card with who it was, and what it brought.
  Widget _story() {
    final solved = _a.outcome == CaseOutcome.solved, culprit = _c.culpritSuspect, reward = _reward;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.topCenter,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: LandingStars.high - 38),
              child: ShowCard(
                color: solved ? const Color(0xFF7A45D8) : const Color(0xFF574A7C),
                fit: CardFit.hug,
                high: 80,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                band: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 32, 12, 2),
                  child: Center(child: ShowTitle.cream(solved ? 'كشفته!' : 'فلت منك!', size: 35)),
                ),
                child: Column(
                  spacing: 9,
                  children: [
                    CulpritFacts(suspect: culprit, color: _colorOf(culprit), solution: _c.solution, caught: solved),
                    if (reward != null && reward.xp > 0) ...[
                      const WovenTitle.onPaper('مكافآتك'),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final (i, loot) in _loot(reward).indexed)
                            loot
                                .animate(delay: (1400 + 130 * i).ms)
                                .fadeIn(duration: 100.ms)
                                .scale(begin: const Offset(.3, .3), curve: Curves.easeOutBack, duration: 380.ms),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ).animate().fadeIn(duration: 160.ms).scale(begin: const Offset(.85, .85), curve: Curves.easeOutBack, duration: 350.ms),
            LandingStars(_a.stars),
          ],
        ),
        if (_progress case final progress? when reward != null) ...[
          const SizedBox(height: 9),
          RankPlate(progress, gained: reward.xp, high: 46).animate(delay: 1500.ms).fadeIn().slideY(begin: .2),
        ],
        const SizedBox(height: 6),
        HarbouqRow(mood: _mood, line: _line, size: 88),
      ],
    );
  }

  static List<Widget> _loot(LevelReward reward) => [
    Loot(art: GameArt.lightning, text: '\u2066+${reward.xp} XP\u2069'),
    if (reward.times > 1) Loot(art: GameArt.gift, text: 'الخبرة ×${reward.times}'),
    if (reward.levelUp case final level?)
      Loot(
        head: Medal.text('$level', size: 30, core: RankPlate.core),
        text: 'مستوى جديد',
      ),
    for (final gift in reward.gifts) Loot(head: GiftPicture(gift, size: 30), text: gift.title),
    for (final a in reward.achievements) Loot(look: SlabLook.gold, head: Thing(a.emoji, size: 25), text: a.title),
  ];
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.file, required this.number});
  final CaseFile file;
  final int number;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      GameIconButton.back(context),
      const SizedBox(width: 9),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShowTitle(file.title, size: 28),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 3),
              child: Text('قضية $number', style: AppText.small),
            ),
          ],
        ),
      ),
      Transform.rotate(angle: -.07, child: CasePhoto(file, size: 52)),
      const SizedBox(width: 4),
    ],
  );
}

/// What has happened, and to whom it could be put down.
class _IntroView extends StatelessWidget {
  const _IntroView({required this.file, required this.line, required this.onSolo, required this.onGroup});
  final CaseFile file;
  final String line;
  final VoidCallback onSolo;
  final VoidCallback onGroup;

  @override
  Widget build(BuildContext context) {
    final lineup = file.lineup;
    return Column(
      children: [
        Expanded(
          child: Center(
            child: ScrollShade(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(top: 14, bottom: 14),
                children: [
                  TopicCard(
                    color: const Color(0xFFD9404F),
                    label: 'بلاغ جديد!',
                    art: GameArt.magnifier,
                    fit: CardFit.hug,
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 9),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.bottomCenter,
                              children: [
                                Transform.rotate(angle: .05, child: CasePhoto(file, size: 112)),
                                Positioned(
                                  bottom: -9,
                                  child: Transform.rotate(angle: -.14, child: const InkStamp('عاجل', size: 22))
                                      .animate(delay: 650.ms)
                                      .fadeIn(duration: 90.ms)
                                      .scale(begin: const Offset(2.4, 2.4), curve: Curves.easeInCubic, duration: 220.ms),
                                ),
                              ],
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                file.intro,
                                style: AppText.body.copyWith(fontSize: 18, height: 1.5, fontWeight: FontWeight.w800, color: AppColors.ink),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const WovenTitle.onPaper('المشتبه فيهم'),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (i, s) in lineup.indexed)
                              Expanded(
                                child: Column(
                                  children: [
                                    Transform.rotate(
                                      angle: i.isEven ? .035 : -.04,
                                      child: MugShot(suspect: s, color: suspectColors[i % suspectColors.length], size: 58),
                                    ),
                                    const SizedBox(height: 5),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(s.name, style: AppText.big.copyWith(fontSize: 16, height: 1.3, color: AppColors.ink)),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ).animate().fadeIn(duration: 200.ms).scale(begin: const Offset(.85, .85), curve: Curves.easeOutBack, duration: 450.ms),
                ],
              ),
            ),
          ),
        ),
        HarbouqRow(mood: HarbouqMood.thinking, line: line, size: fitted(context, 80, 96)),
        const SizedBox(height: 10),
        BigButton(label: 'ألعبها لحالي', sign: GameArt.magnifier, shine: true, onPressed: onSolo),
        const SizedBox(height: 10),
        BigButton(label: 'مع الجماعة', icon: Icons.groups_rounded, color: const Color(0xFF6A3FC4), height: 58, onPressed: onGroup),
        const SizedBox(height: 14),
      ],
    );
  }
}

/// Group mode: who is playing. Uses the evening's players when there are
/// any; otherwise just a number of detectives.
class _GroupSetup extends StatefulWidget {
  const _GroupSetup({required this.roster, required this.onStart});
  final List<Player> roster;
  final ValueChanged<List<Player>> onStart;

  @override
  State<_GroupSetup> createState() => _GroupSetupState();
}

class _GroupSetupState extends State<_GroupSetup> {
  int _count = 4;
  final _line = HostLines.pick(HostLines.caseGroup);

  bool get _useRoster => widget.roster.length >= 2;

  List<Player> get _detectives => _useRoster
      ? widget.roster
      : [for (var i = 0; i < _count; i++) Player(id: i + 1, name: 'محقق ${i + 1}', emoji: playerEmojis[i], color: playerColors[i], avatar: playerAvatars[i])];

  @override
  Widget build(BuildContext context) {
    final faces = Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final p in _detectives)
          _useRoster
              ? NamePlate(emoji: p.emoji, avatar: p.avatar, name: p.name, color: p.color, look: SlabLook.violet)
              : PlayerAvatar(
                  key: ValueKey(p.id),
                  emoji: p.emoji,
                  avatar: p.avatar,
                  color: p.color,
                  size: 46,
                ).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 600.ms),
      ],
    );
    return Column(
      children: [
        Expanded(
          child: Middle(
            children: [
              const SizedBox(height: 10),
              TopicCard(
                color: const Color(0xFF3F63D8),
                label: _useRoster ? 'المحققين' : 'كم محقق عندنا؟',
                art: GameArt.magnifier,
                fit: CardFit.hug,
                padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
                child: _useRoster
                    ? faces
                    : Column(
                        spacing: 14,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            spacing: 18,
                            children: [
                              _Step(icon: Icons.remove_rounded, onTap: _count > 2 ? () => setState(() => _count--) : null),
                              Medal.text(
                                '$_count',
                                size: 104,
                                core: SlabLook.paper,
                              ).animate(key: ValueKey(_count)).scale(begin: const Offset(1.18, 1.18), duration: 260.ms, curve: Curves.easeOutBack),
                              _Step(icon: Icons.add_rounded, onTap: _count < 10 ? () => setState(() => _count++) : null),
                            ],
                          ),
                          faces,
                        ],
                      ),
              ),
              const SizedBox(height: 14),
              Text(
                'كل واحد ياخذ الجوال بدوره ويتّهم بدون ما أحد يشوف',
                style: AppText.small.copyWith(color: AppColors.cream),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        HarbouqRow(mood: HarbouqMood.idea, line: _line),
        const SizedBox(height: 10),
        BigButton(label: 'يلا نتّهم!', icon: Icons.gavel_rounded, color: AppColors.coral, onPressed: () => widget.onStart(_detectives)),
        const SizedBox(height: 14),
      ],
    );
  }
}

/// One more, or one less.
class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final look = onTap == null ? const SlabLook(light: Color(0xFFD9CDB8), face: Color(0xFFC3B49A), side: Color(0xFF8D7C60)) : SlabLook.violet;
    return PressSlab(
      onTap: onTap,
      look: look,
      radius: 22,
      child: SizedBox.square(dimension: 56, child: Icon(icon, size: 38, color: Colors.white)),
    );
  }
}

/// After a case: the next one, or back to the list.
class _NextButtons extends StatelessWidget {
  const _NextButtons({required this.cases, required this.index, required this.store});
  final List<CaseFile> cases;
  final int index;
  final CaseStore store;

  @override
  Widget build(BuildContext context) {
    final next = index + 1;
    final hasNext = next < cases.length && store.progress.isOpen(cases, next);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 14),
      child: Row(
        spacing: 10,
        children: [
          if (hasNext)
            Expanded(
              flex: 3,
              child: BigButton(
                label: 'القضية الجاية',
                icon: Icons.fast_forward_rounded,
                color: const Color(0xFF3FBF6B),
                height: 62,
                shine: true,
                onPressed: () => replaceScreen(context, CaseScreen(cases: cases, index: next, store: store)),
              ),
            ),
          Expanded(
            flex: 2,
            child: BigButton(
              label: 'كل القضايا',
              icon: hasNext ? null : Icons.folder_open_rounded,
              color: const Color(0xFF6A3FC4),
              height: 62,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ],
      ),
    );
  }
}
