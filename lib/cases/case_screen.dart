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
import '../widgets/big_button.dart';
import '../widgets/game_icon.dart';
import '../widgets/background_theme.dart';
import '../widgets/music_spot.dart';
import '../widgets/night_background.dart';
import '../widgets/player_avatar.dart';
import '../harbouq/engine/progress.dart';
import '../harbouq/host/harbouq.dart';
import '../widgets/fit.dart';
import 'case_file.dart';
import '../widgets/game_icon_button.dart';

const suspectColors = [AppColors.orange, AppColors.turquoise, AppColors.gold, AppColors.coral];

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

  /// What a solved case paid into عالم حربوق.
  LevelReward? _reward;

  /// Group mode: the detectives and what each one picked.
  List<Player> _detectives = [];
  final List<String> _picks = [];
  bool _revealed = false;

  Color _colorOf(Suspect s) => suspectColors[_lineup.indexOf(s) % suspectColors.length];

  void _go(_Stage s) => setState(() => _stage = s);

  void _start(bool group) {
    _group = group;
    _line = HostLines.pick(HostLines.caseLook);
    _go(_Stage.investigate);
  }

  void _hint() {
    Sfx.instance
      ..play(Sound.flip)
      ..light();
    setState(() {
      _a.hint();
      _line = '💡 ${_c.hint}';
      _mood = HarbouqMood.idea;
    });
  }

  void _accuse(Suspect s) {
    final right = _a.accuse(s.id);
    if (right) {
      Sfx.instance
        ..play(Sound.win)
        ..heavy();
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
    if (mounted) setState(() => _reward = reward);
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
    Future.delayed(const Duration(milliseconds: 1800), () {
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
        if (_stage == _Stage.accuse || _stage == _Stage.groupSetup) _go(_Stage.investigate);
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
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(
                  children: [
                    const SizedBox(height: 6),
                    _TopBar(file: _c, number: widget.index + 1),
                    const SizedBox(height: 6),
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
    _Stage.pass => _PassView(detective: _detectives[_picks.length], onReady: () => _go(_Stage.pick)),
    _Stage.pick => _pickView(),
    _Stage.reveal => _revealView(),
    _Stage.done => _doneView(),
  };

  Widget _investigate() {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              _SectionTitle('📌 الأدلة'),
              for (final (i, e) in _c.evidence.indexed) EvidenceCard(evidence: e).animate(delay: (80 * i).ms).fadeIn().slideX(begin: .15),
              const SizedBox(height: 8),
              _SectionTitle('🗣 وش قالوا'),
              for (final (i, s) in _lineup.indexed)
                StatementCard(suspect: s, color: _colorOf(s), cleared: _a.wrong.contains(s.id)).animate(delay: (240 + 80 * i).ms).fadeIn().slideX(begin: .15),
            ],
          ),
        ),
        const SizedBox(height: 6),
        HarbouqRow(mood: _mood, line: _line, size: fitted(context, 58, 70)),
        const SizedBox(height: 10),
        Row(
          children: [
            if (!_group)
              SizedBox(
                width: 84,
                child: BigButton(
                  label: '',
                  icon: Icons.lightbulb_rounded,
                  color: AppColors.gold,
                  textColor: AppColors.ink,
                  height: 58,
                  onPressed: _a.hintUsed ? null : _hint,
                ),
              ),
            if (!_group) const SizedBox(width: 10),
            Expanded(
              child: BigButton(
                label: _group ? 'اتّهموا سرّاً 🤫' : 'اتّهم 👉',
                color: AppColors.coral,
                height: 58,
                onPressed: () => _go(_group ? _Stage.groupSetup : _Stage.accuse),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _accuseView() {
    return Column(
      children: [
        Text('مين اللي سواها؟', style: AppText.title.copyWith(fontSize: 34)),
        if (_a.wrong.isNotEmpty) Text('بقت لك محاولة وحدة ☝️', style: AppText.small.copyWith(color: AppColors.coral)),
        const SizedBox(height: 10),
        Expanded(
          child: SuspectGrid(
            suspects: _lineup,
            colorOf: _colorOf,
            cleared: _a.wrong,
            onTap: _accuse,
          ).animate(key: ValueKey(_shake), target: _shake == 0 ? 0 : 1).shake(hz: 5, offset: const Offset(10, 0), duration: 450.ms),
        ),
        HarbouqRow(mood: _mood, line: _line, size: 64),
        const SizedBox(height: 10),
        BigButton(
          label: 'ارجع للأدلة',
          icon: Icons.search_rounded,
          color: AppColors.turquoise,
          textColor: AppColors.ink,
          height: 56,
          onPressed: () => _go(_Stage.investigate),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _pickView() {
    final detective = _detectives[_picks.length];
    return Column(
      children: [
        Text.rich(
          TextSpan(
            children: [
              faceIn(detective, size: 38),
              TextSpan(text: ' ${detective.name}'),
            ],
          ),
          style: AppText.title.copyWith(fontSize: 32, color: AppColors.gold),
          textAlign: TextAlign.center,
        ),
        Text('مين سواها؟ اختار بسرّية 🤫', style: AppText.body),
        const SizedBox(height: 10),
        Expanded(
          child: SuspectGrid(suspects: _lineup, colorOf: _colorOf, cleared: const {}, onTap: _pick),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _revealView() {
    final culprit = _c.culpritSuspect;
    final right = rightDetectives(_c, _picks).toSet();
    return ListView(
      padding: const EdgeInsets.only(bottom: 18),
      children: [
        HarbouqRow(mood: _mood, line: _revealed ? 'هو ${culprit.name}! ${culprit.emoji}' : _line, size: 76),
        const SizedBox(height: 10),
        if (!_revealed)
          Center(
            child: const Text(
              '🥁',
              style: TextStyle(fontSize: 90),
            ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: .9, end: 1.15, duration: 250.ms),
          )
        else ...[
          CulpritCard(suspect: culprit, color: _colorOf(culprit), solution: _c.solution),
          const SizedBox(height: 12),
          Center(
            child: Text(right.isEmpty ? 'ولا واحد كشفه! 😂' : 'المحققين الشاطرين 🕵️', style: AppText.big.copyWith(fontSize: 26, color: AppColors.gold)),
          ),
          const SizedBox(height: 6),
          for (final (i, p) in _detectives.indexed)
            _DetectiveRow(
              detective: p,
              picked: _c.suspects.firstWhere((s) => s.id == _picks[i]),
              right: right.contains(i),
            ).animate(delay: (300 + 120 * i).ms).fadeIn().slideX(begin: .2),
          const SizedBox(height: 14),
          _NextButtons(cases: widget.cases, index: widget.index, store: widget.store),
        ],
      ],
    );
  }

  Widget _doneView() {
    final solved = _a.outcome == CaseOutcome.solved;
    final culprit = _c.culpritSuspect;
    return ListView(
      padding: const EdgeInsets.only(bottom: 18),
      children: [
        Center(
          child: Text(
            solved ? '🎉 كشفته!' : '😅 فلت منك',
            style: AppText.logo.copyWith(fontSize: 48, color: solved ? AppColors.gold : AppColors.coral),
          ).animate().scale(begin: const Offset(.4, .4), curve: Curves.elasticOut, duration: 900.ms),
        ),
        if (solved) Center(child: _Stars(count: _a.stars, size: 44)),
        if (_reward case LevelReward(:final xp, :final times, :final levelUp, :final achievements) when xp > 0) ...[
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              InfoChip(text: '\u2066+$xp XP\u2069', color: AppColors.turquoise),
              if (times > 1) InfoChip(text: '✨ الخبرة ×$times', color: AppColors.orange),
              if (levelUp != null) InfoChip(text: '⬆️ المستوى $levelUp', color: AppColors.gold),
              for (final a in achievements) InfoChip(text: '🏅 ${a.emoji} ${a.title}', color: AppColors.orange),
            ],
          ).animate().fadeIn(delay: 400.ms).scale(begin: const Offset(.7, .7)),
        ],
        const SizedBox(height: 10),
        CulpritCard(suspect: culprit, color: _colorOf(culprit), solution: _c.solution),
        const SizedBox(height: 12),
        HarbouqRow(mood: _mood, line: _line, size: 76),
        const SizedBox(height: 12),
        _NextButtons(cases: widget.cases, index: widget.index, store: widget.store),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.file, required this.number});
  final CaseFile file;
  final int number;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GameIconButton.back(context),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text('${file.emoji} ${file.title}', style: AppText.title.copyWith(fontSize: 28)),
          ),
        ),
        InfoChip(text: 'قضية $number'),
      ],
    );
  }
}

class _IntroView extends StatelessWidget {
  const _IntroView({required this.file, required this.line, required this.onSolo, required this.onGroup});
  final CaseFile file;
  final String line;
  final VoidCallback onSolo;
  final VoidCallback onGroup;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Text(file.emoji, style: const TextStyle(fontSize: 96)),
              ).animate().scale(begin: const Offset(.3, .3), curve: Curves.elasticOut, duration: 900.ms),
              const SizedBox(height: 6),
              Center(
                child: Text('بلاغ جديد!', style: AppText.big.copyWith(color: AppColors.coral)),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                decoration: BoxDecoration(
                  color: AppColors.cream,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.gold, width: 3),
                ),
                child: Text(file.intro, style: AppText.question.copyWith(fontSize: 22), textAlign: TextAlign.center),
              ).animate(delay: 300.ms).fadeIn().slideY(begin: .2),
              const SizedBox(height: 14),
              HarbouqRow(mood: HarbouqMood.thinking, line: line, size: 76),
            ],
          ),
        ),
        const SizedBox(height: 10),
        BigButton(label: 'ألعبها لحالي 🕵️', color: AppColors.orange, onPressed: onSolo),
        const SizedBox(height: 10),
        BigButton(label: 'مع الجماعة 👥', color: AppColors.turquoise, textColor: AppColors.ink, height: 58, onPressed: onGroup),
        const SizedBox(height: 14),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6, top: 2),
    child: Text(text, style: AppText.big.copyWith(fontSize: 24)),
  );
}

class EvidenceCard extends StatelessWidget {
  const EvidenceCard({super.key, required this.evidence});
  final Evidence evidence;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold, width: 2.5),
      ),
      child: Row(
        children: [
          Text(evidence.emoji, style: const TextStyle(fontSize: 28)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(evidence.text, style: AppText.body.copyWith(color: AppColors.ink, fontSize: 18)),
          ),
        ],
      ),
    );
  }
}

class StatementCard extends StatelessWidget {
  const StatementCard({super.key, required this.suspect, required this.color, required this.cleared});
  final Suspect suspect;
  final Color color;
  final bool cleared;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: cleared ? .45 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: .7), width: 2),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PlayerAvatar(emoji: suspect.emoji, color: color, size: 50),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: suspect.name,
                          style: AppText.button.copyWith(fontSize: 19, color: color),
                        ),
                        TextSpan(text: '  ${suspect.role}', style: AppText.small.copyWith(fontSize: 13)),
                        if (cleared)
                          TextSpan(
                            text: '  ✅ بريء',
                            style: AppText.small.copyWith(fontSize: 13, color: AppColors.turquoise),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text('«${suspect.statement}»', style: AppText.body.copyWith(fontSize: 18)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The four suspects as big tiles, two by two.
class SuspectGrid extends StatelessWidget {
  const SuspectGrid({super.key, required this.suspects, required this.colorOf, required this.cleared, required this.onTap});
  final List<Suspect> suspects;
  final Color Function(Suspect) colorOf;
  final Set<String> cleared;
  final ValueChanged<Suspect> onTap;

  @override
  Widget build(BuildContext context) {
    Widget tile(Suspect s) {
      final out = cleared.contains(s.id);
      final c = colorOf(s);
      return Expanded(
        child: GestureDetector(
          key: ValueKey('suspect-${s.id}'),
          onTap: out ? null : () => onTap(s),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 250),
            opacity: out ? .35 : 1,
            child: Container(
              margin: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: c.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: c, width: 3),
              ),
              child: Middle(
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      PlayerAvatar(emoji: s.emoji, color: c, size: 78),
                      if (out)
                        const Icon(
                          Icons.close_rounded,
                          size: 84,
                          color: AppColors.coral,
                          shadows: [Shadow(color: Color(0xFF2A0F3A), blurRadius: 6)],
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  FittedBox(child: Text(s.name, style: AppText.big.copyWith(fontSize: 26))),
                  FittedBox(child: Text(s.role, style: AppText.small.copyWith(fontSize: 13))),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (var r = 0; r < suspects.length; r += 2)
          Expanded(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final s in suspects.skip(r).take(2)) tile(s)]),
          ),
      ],
    );
  }
}

class CulpritCard extends StatelessWidget {
  const CulpritCard({super.key, required this.suspect, required this.color, required this.solution});
  final Suspect suspect;
  final Color color;
  final String solution;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.gold, width: 3),
      ),
      child: Column(
        children: [
          PlayerAvatar(emoji: suspect.emoji, color: color, size: 84, glow: true).animate().scale(curve: Curves.elasticOut, duration: 800.ms),
          Text(suspect.name, style: AppText.logo.copyWith(fontSize: 44, color: AppColors.ink, height: 1.3)),
          Text(suspect.role, style: AppText.small.copyWith(color: const Color(0xFFA2501A))),
          const SizedBox(height: 8),
          Text(
            solution,
            style: AppText.body.copyWith(color: AppColors.ink, fontSize: 18),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ).animate(delay: 200.ms).fadeIn().slideY(begin: .2);
  }
}

/// Greyscale, for the stars not earned yet.
const _grey = ColorFilter.matrix([.33, .33, .33, 0, 0, .33, .33, .33, 0, 0, .33, .33, .33, 0, 0, 0, 0, 0, 1, 0]);

class _Stars extends StatelessWidget {
  const _Stars({required this.count, this.size = 22});
  final int count;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Opacity(
            opacity: i < count ? 1 : .35,
            child: ColorFiltered(
              colorFilter: i < count ? const ColorFilter.mode(Colors.transparent, BlendMode.dst) : _grey,
              child: Image.asset(GameArt.star, width: size, height: size, cacheWidth: (size * 3).round()),
            ),
          ).animate(delay: (400 + 150 * i).ms).scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 700.ms),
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
  static const _emojis = ['🕵️', '🧐', '😎', '🤓', '🦊', '🐱', '🦁', '🐼', '🐸', '🦉'];

  bool get _useRoster => widget.roster.length >= 2;

  List<Player> get _detectives =>
      _useRoster ? widget.roster : [for (var i = 0; i < _count; i++) Player(id: i + 1, name: 'محقق ${i + 1}', emoji: _emojis[i], color: playerColors[i])];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 10),
        HarbouqRow(mood: HarbouqMood.idea, line: _line, size: 84),
        Expanded(
          child: Middle(
            children: [
              if (_useRoster)
                Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [for (final p in widget.roster) PlayerChip(p)])
              else ...[
                Text('كم محقق عندنا؟', style: AppText.title.copyWith(fontSize: 32)),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _RoundIcon(icon: Icons.remove_rounded, onTap: _count > 2 ? () => setState(() => _count--) : null),
                    SizedBox(
                      width: 110,
                      child: Text(
                        '$_count',
                        textAlign: TextAlign.center,
                        style: AppText.logo.copyWith(fontSize: 72, color: AppColors.gold),
                      ),
                    ),
                    _RoundIcon(icon: Icons.add_rounded, onTap: _count < 10 ? () => setState(() => _count++) : null),
                  ],
                ),
              ],
            ],
          ),
        ),
        Text('كل واحد ياخذ الجوال بدوره ويتّهم بدون ما أحد يشوف', style: AppText.small, textAlign: TextAlign.center),
        const SizedBox(height: 10),
        BigButton(label: 'يلا نتّهم!', icon: Icons.gavel_rounded, color: AppColors.coral, onPressed: () => widget.onStart(_detectives)),
        const SizedBox(height: 14),
      ],
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              Sfx.instance.tap();
              onTap!();
            },
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(color: onTap == null ? Colors.white12 : AppColors.turquoise, shape: BoxShape.circle),
        child: Icon(icon, size: 38, color: AppColors.ink),
      ),
    );
  }
}

class _PassView extends StatelessWidget {
  const _PassView({required this.detective, required this.onReady});
  final Player detective;
  final VoidCallback onReady;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Middle(
            children: [
              const GameIcon(emoji: '📱', asset: GameArt.phone, size: 92).animate(onPlay: (c) => c.repeat(reverse: true)).rotate(begin: -.04, end: .04),
              const SizedBox(height: 10),
              Text('عطوا الجوال لـ', style: AppText.big),
              Text.rich(
                TextSpan(
                  children: [
                    faceIn(detective, size: 60),
                    TextSpan(text: ' ${detective.name}'),
                  ],
                ),
                style: AppText.logo.copyWith(fontSize: 56, color: AppColors.gold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text('والباقين لا يطالعون 🙈', style: AppText.small),
            ],
          ),
        ),
        BigButton(label: 'أنا ${detective.name}، جاهز', icon: Icons.visibility_rounded, onPressed: onReady),
        const SizedBox(height: 14),
      ],
    );
  }
}

class _DetectiveRow extends StatelessWidget {
  const _DetectiveRow({required this.detective, required this.picked, required this.right});
  final Player detective;
  final Suspect picked;
  final bool right;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: (right ? AppColors.turquoise : AppColors.coral).withValues(alpha: .16),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: right ? AppColors.turquoise : Colors.white12, width: 2),
      ),
      child: Row(
        children: [
          Text.rich(TextSpan(children: [faceIn(detective, size: 32)]), style: const TextStyle(fontSize: 26)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(detective.name, style: AppText.button.copyWith(fontSize: 19, color: AppColors.cream)),
          ),
          Text('اتّهم ${picked.name} ${picked.emoji}', style: AppText.small),
          const SizedBox(width: 8),
          Text(right ? '✅' : '❌', style: const TextStyle(fontSize: 22)),
        ],
      ),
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
    return Column(
      children: [
        if (hasNext)
          BigButton(
            label: 'القضية الجاية',
            icon: Icons.west_rounded,
            onPressed: () => replaceScreen(context, CaseScreen(cases: cases, index: next, store: store)),
          ),
        if (hasNext) const SizedBox(height: 10),
        BigButton(
          label: 'كل القضايا',
          icon: Icons.folder_open_rounded,
          color: AppColors.turquoise,
          textColor: AppColors.ink,
          height: 58,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}

/// Stars for the case list.
class CaseStars extends StatelessWidget {
  const CaseStars({super.key, required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => _Stars(count: count);
}
