import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:share_plus/share_plus.dart';

import '../cases/case_file.dart';
import '../cases/case_screen.dart';
import '../core/nav.dart';
import '../core/sfx.dart';
import '../core/theme.dart';
import '../features/host/salloum.dart';
import '../features/rounds/round_widgets.dart';
import '../game/models.dart';
import '../widgets/big_button.dart';
import '../widgets/game_icon.dart';
import '../widgets/background_theme.dart';
import '../widgets/night_background.dart';
import '../widgets/player_avatar.dart';
import 'room_backend.dart';
import 'room_session.dart';
import 'room_state.dart';

Color colorOf(RoomPlayer p) => playerColors[p.color % playerColors.length];

/// A room player as a game [Player], for the shared player widgets.
Player asPlayer(RoomPlayer p, int i) => Player(id: i, name: p.name, emoji: p.emoji, color: colorOf(p));

/// One phone in an online room. The host's phone also runs the game.
class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key, required this.client, required this.cases, this.host, this.bots = false});
  final RoomClient client;
  final RoomHost? host;
  final List<CaseFile> cases;

  /// Rooms inside this app (dev builds): bots can join and be watched.
  final bool bots;

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  RoomState? _s;
  bool _closed = false;
  StreamSubscription<RoomState?>? _sub;
  int _lastPhase = -1;

  /// Dev builds: bots, and whose phone this screen shows.
  final _bots = <RoomBot>[];
  late String _viewAs = widget.client.id;

  /// What this phone picked, per question.
  final _mine = <String, Map<String, Object>>{};

  RoomBackend get _backend => widget.client.backend;
  bool get _isHost => widget.host != null && _viewAs == widget.client.id;
  RoomClient get _me => _viewAs == widget.client.id ? widget.client : RoomClient(_backend, widget.client.code, _viewAs);

  @override
  void initState() {
    super.initState();
    _sub = widget.client.states.listen((s) {
      if (!mounted) return;
      if (s == null) {
        setState(() => _closed = true);
        return;
      }
      if (s.phase.index != _lastPhase) {
        _lastPhase = s.phase.index;
        _sound(s.phase);
      }
      setState(() => _s = s);
    });
  }

  void _sound(RoomPhase p) {
    switch (p) {
      case RoomPhase.question || RoomPhase.act:
        Sfx.instance.play(Sound.flip);
      case RoomPhase.reveal:
        Sfx.instance.play(Sound.pop);
      case RoomPhase.finished:
        Sfx.instance.play(Sound.win);
      default:
        Sfx.instance.play(Sound.whoosh);
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    for (final b in _bots) {
      b.stop();
    }
    widget.host?.close();
    super.dispose();
  }

  void _answer(Object value) {
    final s = _s!;
    if (_mine[_viewAs]?[s.stepKey] != null) return;
    Sfx.instance
      ..play(Sound.pop)
      ..medium();
    setState(() => (_mine[_viewAs] ??= {})[s.stepKey] = value);
    _me.answer(s.stepKey, value);
  }

  void _addBot() {
    final i = _bots.length + 1;
    final id = 'bot$i';
    final client = RoomClient(_backend, widget.client.code, id);
    _bots.add(RoomBot(client, widget.cases)..run());
    client.join('بوت $i', const ['🤖', '👾', '🦾', '🛸', '🎲', '🧩', '🪀', '🎈', '🪁'][(i - 1) % 9]);
  }

  Future<bool> _confirmLeave() async {
    final s = _s;
    if (_closed || s == null || s.phase == RoomPhase.finished) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.cream,
        title: Text(widget.host != null ? 'تسكّر الغرفة؟' : 'تطلع من الغرفة؟', style: AppText.big.copyWith(color: AppColors.ink)),
        content: Text(
          widget.host != null ? 'اللعبة بتخلص عند الكل.' : 'تقدر ترجع بنفس الكود.',
          style: AppText.body.copyWith(color: AppColors.ink),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text('لا', style: AppText.button.copyWith(color: AppColors.ink)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text('إي', style: AppText.button.copyWith(color: AppColors.coral)),
          ),
        ],
      ),
    );
    if (ok == true && widget.host == null && s.phase == RoomPhase.lobby) await widget.client.leave();
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmLeave()) nav.pop();
      },
      child: Scaffold(
        body: NightBackground(
          scene: GameScene.city,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                children: [
                  const SizedBox(height: 4),
                  _topBar(),
                  if (widget.bots && widget.host != null && _s != null && _bots.isNotEmpty) _viewBar(),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      transitionBuilder: zoomFadeTransition,
                      child: KeyedSubtree(key: ValueKey('${_s?.phase}-${_s?.stepKey}-$_viewAs-$_closed'), child: _body()),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    final s = _s;
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_forward_rounded, color: AppColors.cream, size: 30),
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              s?.currentRound != null && s!.phase != RoomPhase.lobby && s.phase != RoomPhase.finished ? s.currentRound!.title : '🌐 غرفة',
              style: AppText.title.copyWith(fontSize: 28),
            ),
          ),
        ),
        if (s != null && _isHost && (s.phase == RoomPhase.question || s.phase == RoomPhase.act))
          IconButton(
            tooltip: 'خلّص الحين',
            onPressed: () => widget.host!.next(),
            icon: const Icon(Icons.skip_next_rounded, color: AppColors.sand, size: 30),
          ),
        if (s != null) InfoChip(text: '🔑 ${s.code}'),
      ],
    );
  }

  Widget _viewBar() {
    final s = _s!;
    final ids = [widget.client.id, ..._bots.map((b) => b.client.id)];
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          Center(child: Text('🛠 شوف جوال: ', style: AppText.small.copyWith(fontSize: 13))),
          for (final id in ids)
            if (s.player(id) != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: ChoiceChip(
                  backgroundColor: AppColors.sand,
                  selectedColor: AppColors.gold,
                  label: Text(
                    '${s.player(id)!.emoji} ${s.player(id)!.name}',
                    style: AppText.small.copyWith(fontSize: 13, color: AppColors.ink),
                  ),
                  selected: id == _viewAs,
                  onSelected: (_) => setState(() => _viewAs = id),
                  visualDensity: VisualDensity.compact,
                ),
              ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_closed) return _ClosedView(onBack: () => Navigator.of(context).pop());
    final s = _s;
    if (s == null) return const Center(child: CircularProgressIndicator(color: AppColors.gold));
    return switch (s.phase) {
      RoomPhase.lobby => _LobbyView(
        s: s,
        isHost: _isHost,
        onStart: (plan) => widget.host!.start(plan),
        onBot: widget.bots && widget.host != null && s.players.length < 10 ? () => setState(_addBot) : null,
      ),
      RoomPhase.intro => _IntroView(s: s, isHost: _isHost, onNext: widget.host?.next),
      RoomPhase.question => _question(s),
      RoomPhase.act => _ActView(
        s: s,
        me: _viewAs,
        onGot: (id) => _me.act(s.stepKey, id),
        timer: _Countdown(key: ValueKey(s.stepKey), seconds: s.seconds),
      ),
      RoomPhase.reveal => _RevealView(s: s, me: _viewAs, isHost: _isHost, cases: widget.cases, onNext: widget.host?.next),
      RoomPhase.scores => _ScoresView(s: s, isHost: _isHost, onNext: widget.host?.next),
      RoomPhase.finished => _FinishedView(s: s, onBack: () => Navigator.of(context).pop()),
    };
  }

  Widget _question(RoomState s) {
    final p = s.prompt!;
    final mine = _mine[_viewAs]?[s.stepKey];
    final done = mine != null || s.answered.contains(_viewAs);
    final timer = _Countdown(key: ValueKey(s.stepKey), seconds: s.seconds);
    final status = _Waiting(s: s, done: done);
    return switch (p.kind) {
      'choice' => _ChoiceView(s: s, picked: mine as int?, done: done, onPick: _answer, timer: timer, status: status),
      'vote' => _VoteView(s: s, picked: mine as String?, done: done, onPick: _answer, timer: timer, status: status),
      _ => _MysteryView(
        file: widget.cases.firstWhere((c) => c.id == p.caseId),
        picked: mine as String?,
        done: done,
        onPick: _answer,
        timer: timer,
        status: status,
      ),
    };
  }
}

// Shared bits ----------------------------------------------------------------

/// Seconds left, counted on this phone from when the question showed up.
class _Countdown extends StatefulWidget {
  const _Countdown({super.key, required this.seconds});
  final int seconds;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  late int _left = widget.seconds;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_left <= 0) return;
      setState(() => _left--);
      if (_left <= 5 && _left > 0) Sfx.instance.play(Sound.tickUrgent);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urgent = _left <= 5;
    return SizedBox(
      width: 58,
      height: 58,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: widget.seconds == 0 ? 0 : _left / widget.seconds,
            strokeWidth: 6,
            color: urgent ? AppColors.coral : AppColors.turquoise,
            backgroundColor: Colors.white12,
          ),
          Text(
            '$_left',
            style: AppText.big.copyWith(fontSize: _left >= 100 ? 17 : 24, color: urgent ? AppColors.coral : AppColors.cream),
          ),
        ],
      ),
    );
  }
}

/// Who answered so far, or "waiting for the others" once this phone did.
class _Waiting extends StatelessWidget {
  const _Waiting({required this.s, required this.done});
  final RoomState s;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          done ? 'تم ✅ ننتظر الباقين (${s.answered.length}/${s.players.length})' : 'جاوبوا ${s.answered.length} من ${s.players.length}',
          style: AppText.small,
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 4,
          children: [
            for (final p in s.players)
              Opacity(
                opacity: s.answered.contains(p.id) ? 1 : .25,
                child: PlayerAvatar(emoji: p.emoji, color: colorOf(p), size: 30),
              ),
          ],
        ),
      ],
    );
  }
}

/// A line for the phones that wait for the host.
class _HostWait extends StatelessWidget {
  const _HostWait({required this.s});
  final RoomState s;

  @override
  Widget build(BuildContext context) {
    final host = s.player(s.hostId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Text('ننتظر ${host?.emoji ?? ''} ${host?.name ?? 'صاحب الغرفة'} يكمّل…', style: AppText.body, textAlign: TextAlign.center),
    );
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.s, required this.timer, this.label = ''});
  final RoomState s;
  final Widget timer;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (label.isNotEmpty) InfoChip(text: label),
        const SizedBox(width: 6),
        if (s.steps > 1) Text('${s.step + 1}/${s.steps}', style: AppText.big.copyWith(fontSize: 20, color: AppColors.sand)),
        const Spacer(),
        timer,
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.gold, width: 3),
      ),
      child: Text(text, style: AppText.question.copyWith(fontSize: 24), textAlign: TextAlign.center),
    ).animate().fadeIn().scale(begin: const Offset(.92, .92), curve: Curves.easeOutBack);
  }
}

// Lobby ----------------------------------------------------------------------

class _LobbyView extends StatefulWidget {
  const _LobbyView({required this.s, required this.isHost, required this.onStart, this.onBot});
  final RoomState s;
  final bool isHost;
  final ValueChanged<List<OnlineRound>> onStart;
  final VoidCallback? onBot;

  @override
  State<_LobbyView> createState() => _LobbyViewState();
}

class _LobbyViewState extends State<_LobbyView> {
  final _rounds = OnlineRound.values.toSet();

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final enough = s.players.length >= 2;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              const SizedBox(height: 6),
              Center(child: Text('كود الغرفة', style: AppText.small)),
              Center(
                child: Text(
                  s.code,
                  textDirection: TextDirection.ltr,
                  style: AppText.logo.copyWith(fontSize: 72, color: AppColors.gold, letterSpacing: 10),
                ).animate().scale(begin: const Offset(.5, .5), curve: Curves.elasticOut, duration: 900.ms),
              ),
              Center(
                child: TextButton.icon(
                  onPressed: () => SharePlus.instance.share(
                    ShareParams(
                      text: 'تعال العب معنا دوّرها 🎉\nافتح اللعبة ← العب عن بعد، واكتب الكود: ${s.code}\nونتكلم بمكالمة واتساب 📞',
                    ),
                  ),
                  icon: const Icon(Icons.ios_share_rounded, color: AppColors.turquoise),
                  label: Text('ابعت الكود لأصحابك', style: AppText.button.copyWith(fontSize: 18, color: AppColors.turquoise)),
                ),
              ),
              const SizedBox(height: 6),
              Text('📞 افتحوا مكالمة واتساب جماعية قبل لا تبدأون', style: AppText.small, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Text('اللاعبين (${s.players.length})', style: AppText.big.copyWith(fontSize: 22)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in s.players)
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
                      decoration: BoxDecoration(
                        color: colorOf(p).withValues(alpha: .2),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: colorOf(p), width: 2),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PlayerAvatar(emoji: p.emoji, color: colorOf(p), size: 36),
                          const SizedBox(width: 6),
                          Text(p.name, style: AppText.button.copyWith(fontSize: 18, color: AppColors.cream)),
                          if (p.id == s.hostId) const Text(' 👑', style: TextStyle(fontSize: 16)),
                        ],
                      ),
                    ).animate().fadeIn().scale(begin: const Offset(.7, .7), curve: Curves.easeOutBack),
                  if (widget.onBot != null)
                    ActionChip(
                      backgroundColor: AppColors.sand,
                      label: Text('+ بوت 🤖', style: AppText.small.copyWith(color: AppColors.ink)),
                      onPressed: widget.onBot,
                    ),
                ],
              ),
              if (widget.isHost) ...[
                const SizedBox(height: 16),
                Text('الجولات', style: AppText.big.copyWith(fontSize: 22)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in OnlineRound.values)
                      FilterChip(
                        label: Text(r.title, style: AppText.button.copyWith(fontSize: 16, color: AppColors.ink)),
                        selected: _rounds.contains(r),
                        selectedColor: AppColors.gold,
                        backgroundColor: Colors.white24,
                        onSelected: (on) => setState(() => on ? _rounds.add(r) : (_rounds.length > 1 ? _rounds.remove(r) : null)),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (widget.isHost)
          BigButton(
            label: enough ? 'يلا نبدأ!' : 'ننتظر أصحابك يدخلون…',
            icon: Icons.play_arrow_rounded,
            onPressed: enough
                ? () => widget.onStart([
                    for (final r in OnlineRound.values)
                      if (_rounds.contains(r)) r,
                  ])
                : null,
          )
        else
          HostRow(mood: HostMood.happy, line: 'دخلت! 🎉 ننتظر ${s.player(s.hostId)?.name ?? ''} يبدأ', size: 70),
        const SizedBox(height: 14),
      ],
    );
  }
}

// Round intro -----------------------------------------------------------------

class _IntroView extends StatelessWidget {
  const _IntroView({required this.s, required this.isHost, this.onNext});
  final RoomState s;
  final bool isHost;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final r = s.currentRound!;
    return Column(
      children: [
        const Spacer(),
        Text('الجولة ${s.round + 1} من ${s.plan.length}', style: AppText.big.copyWith(color: AppColors.sand, fontSize: 22)),
        GameIcon(
          emoji: r.emoji,
          asset: r.art,
          size: 100,
        ).animate().scale(begin: const Offset(.2, .2), curve: Curves.elasticOut, duration: 1.seconds),
        Text(r.label, style: AppText.logo.copyWith(fontSize: 52, color: AppColors.gold)),
        const SizedBox(height: 10),
        HostRow(mood: HostMood.announcing, line: r.rule, size: 84),
        const Spacer(),
        if (isHost) BigButton(label: 'يلا!', icon: Icons.play_arrow_rounded, onPressed: onNext) else _HostWait(s: s),
        const SizedBox(height: 14),
      ],
    );
  }
}

// Questions -------------------------------------------------------------------

class _ChoiceView extends StatelessWidget {
  const _ChoiceView({
    required this.s,
    required this.picked,
    required this.done,
    required this.onPick,
    required this.timer,
    required this.status,
  });
  final RoomState s;
  final int? picked;
  final bool done;
  final ValueChanged<int> onPick;
  final Widget timer;
  final Widget status;

  @override
  Widget build(BuildContext context) {
    final p = s.prompt!;
    final proverb = s.currentRound == OnlineRound.proverb;
    return Column(
      children: [
        _StepHeader(s: s, timer: timer, label: p.label),
        const SizedBox(height: 10),
        _QuestionCard(text: proverb ? '${p.text.replaceAll('…', '').trim()} …؟' : p.text),
        const SizedBox(height: 14),
        for (final (i, o) in p.options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _OptionButton(
              key: ValueKey('option-$i'),
              text: o,
              color: suspectColors[i % suspectColors.length],
              selected: picked == i,
              dim: done && picked != i,
              onTap: done ? null : () => onPick(i),
            ).animate(delay: (80 * i).ms).fadeIn().slideX(begin: .2),
          ),
        const Spacer(),
        status,
        const SizedBox(height: 14),
      ],
    );
  }
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    super.key,
    required this.text,
    required this.color,
    this.selected = false,
    this.dim = false,
    this.onTap,
    this.trailing,
  });
  final String text;
  final Color color;
  final bool selected;
  final bool dim;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: dim ? .4 : 1,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? color : color.withValues(alpha: .18),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color, width: selected ? 4 : 2.5),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(text, style: AppText.button.copyWith(fontSize: 20, color: selected ? AppColors.ink : AppColors.cream)),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _VoteView extends StatelessWidget {
  const _VoteView({
    required this.s,
    required this.picked,
    required this.done,
    required this.onPick,
    required this.timer,
    required this.status,
  });
  final RoomState s;
  final String? picked;
  final bool done;
  final ValueChanged<String> onPick;
  final Widget timer;
  final Widget status;

  @override
  Widget build(BuildContext context) {
    final players = [for (final (i, p) in s.players.indexed) asPlayer(p, i)];
    return Column(
      children: [
        _StepHeader(s: s, timer: timer, label: '🤫 تصويت سرّي'),
        const SizedBox(height: 10),
        _QuestionCard(text: s.prompt!.text),
        const SizedBox(height: 12),
        Expanded(
          child: PlayerGrid(
            players: players,
            itemBuilder: (p, size) => PlayerPick(
              key: ValueKey('vote-${s.players[p.id].id}'),
              player: p,
              size: size,
              selected: picked == s.players[p.id].id,
              dim: done && picked != s.players[p.id].id,
              onTap: done ? null : () => onPick(s.players[p.id].id),
            ),
          ),
        ),
        const SizedBox(height: 8),
        status,
        const SizedBox(height: 14),
      ],
    );
  }
}

class _MysteryView extends StatefulWidget {
  const _MysteryView({
    required this.file,
    required this.picked,
    required this.done,
    required this.onPick,
    required this.timer,
    required this.status,
  });
  final CaseFile file;
  final String? picked;
  final bool done;
  final ValueChanged<String> onPick;
  final Widget timer;
  final Widget status;

  @override
  State<_MysteryView> createState() => _MysteryViewState();
}

class _MysteryViewState extends State<_MysteryView> {
  bool _accusing = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.file;
    final lineup = c.lineup;
    Color color(Suspect s) => suspectColors[lineup.indexOf(s) % suspectColors.length];
    if (widget.done) {
      final s = c.suspects.where((x) => x.id == widget.picked).firstOrNull;
      return Column(
        children: [
          const Spacer(),
          if (s != null) ...[
            Text('اتّهمت', style: AppText.big),
            PlayerAvatar(emoji: s.emoji, color: color(s), size: 110, glow: true),
            Text(s.name, style: AppText.logo.copyWith(fontSize: 48, color: AppColors.gold)),
          ],
          const SizedBox(height: 10),
          const HostRow(mood: HostMood.thinking, line: 'تمام… خلّني أشوف وش قال الباقين 🤫', size: 76),
          const Spacer(),
          widget.status,
          const SizedBox(height: 14),
        ],
      );
    }
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text('${c.emoji} ${c.title}', style: AppText.big.copyWith(fontSize: 24), overflow: TextOverflow.ellipsis),
            ),
            widget.timer,
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _accusing
              ? SuspectGrid(suspects: lineup, colorOf: color, cleared: const {}, onTap: (s) => widget.onPick(s.id))
              : ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: BorderRadius.circular(18)),
                      child: Text(c.intro, style: AppText.body),
                    ),
                    Text('📌 الأدلة', style: AppText.big.copyWith(fontSize: 22)),
                    for (final e in c.evidence) EvidenceCard(evidence: e),
                    Text('🗣 وش قالوا', style: AppText.big.copyWith(fontSize: 22)),
                    for (final s in lineup) StatementCard(suspect: s, color: color(s), cleared: false),
                  ],
                ),
        ),
        const SizedBox(height: 8),
        BigButton(
          label: _accusing ? 'ارجع للأدلة' : 'اتّهم 👉',
          color: _accusing ? AppColors.turquoise : AppColors.coral,
          textColor: _accusing ? AppColors.ink : Colors.white,
          height: 58,
          onPressed: () => setState(() => _accusing = !_accusing),
        ),
        const SizedBox(height: 6),
        widget.status,
        const SizedBox(height: 10),
      ],
    );
  }
}

class _ActView extends StatelessWidget {
  const _ActView({required this.s, required this.me, required this.onGot, required this.timer});
  final RoomState s;
  final String me;
  final void Function(String?) onGot;
  final Widget timer;

  @override
  Widget build(BuildContext context) {
    final p = s.prompt!;
    final actor = s.player(p.actor!)!;
    final mine = actor.id == me;
    final others = s.players.where((x) => x.id != actor.id).toList();
    return Column(
      children: [
        _StepHeader(s: s, timer: timer, label: mine ? p.label : '🎭 دور ${actor.name}'),
        const SizedBox(height: 10),
        if (mine) ...[
          Text('مثّل هالكلمة قدّام الكاميرا 🎥', style: AppText.body),
          const SizedBox(height: 6),
          Container(
            key: ValueKey(p.word),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: AppColors.gold, width: 4),
            ),
            child: Text(
              p.word,
              textAlign: TextAlign.center,
              style: AppText.logo.copyWith(fontSize: 46, color: AppColors.ink),
            ),
          ).animate(key: ValueKey(p.word)).flipH(duration: 350.ms),
          const SizedBox(height: 14),
          Text('مين عرفها؟', style: AppText.big.copyWith(fontSize: 22)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final o in others)
                GestureDetector(
                  key: ValueKey('got-${o.id}'),
                  onTap: () {
                    Sfx.instance
                      ..play(Sound.correct)
                      ..medium();
                    onGot(o.id);
                  },
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
                    decoration: BoxDecoration(color: colorOf(o), borderRadius: BorderRadius.circular(30)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(o.emoji, style: const TextStyle(fontSize: 24)),
                        const SizedBox(width: 6),
                        Text(o.name, style: AppText.button.copyWith(fontSize: 19, color: AppColors.ink)),
                        const Text(' ✅', style: TextStyle(fontSize: 18)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const Spacer(),
          BigButton(
            label: 'صعبة! كلمة ثانية',
            icon: Icons.skip_next_rounded,
            color: AppColors.coral,
            height: 56,
            onPressed: () {
              Sfx.instance.play(Sound.flip);
              onGot(null);
            },
          ),
        ] else ...[
          const Spacer(),
          PlayerAvatar(
            emoji: actor.emoji,
            color: colorOf(actor),
            size: 110,
            glow: true,
          ).animate(onPlay: (c) => c.repeat(reverse: true)).rotate(begin: -.03, end: .03, duration: 500.ms),
          Text('${actor.name} يمثّل!', style: AppText.logo.copyWith(fontSize: 46, color: AppColors.gold)),
          const SizedBox(height: 8),
          const HostRow(mood: HostMood.happy, line: 'طالعوا الكاميرا وصيحوا الجواب بالمكالمة! 📞🔊', size: 76),
          const Spacer(),
        ],
        const SizedBox(height: 10),
        if (p.guessed.isNotEmpty)
          Text(
            'عرفوا ${p.guessed.length} ${p.guessed.length == 1 ? 'كلمة' : 'كلمات'} 🔥',
            style: AppText.body.copyWith(color: AppColors.turquoise),
          ),
        const SizedBox(height: 14),
      ],
    );
  }
}

// Reveal ----------------------------------------------------------------------

class _RevealView extends StatelessWidget {
  const _RevealView({required this.s, required this.me, required this.isHost, required this.cases, this.onNext});
  final RoomState s;
  final String me;
  final bool isHost;
  final List<CaseFile> cases;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final p = s.prompt!;
    final last = s.step + 1 >= s.steps;
    final myGain = s.gains[me] ?? 0;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              const SizedBox(height: 4),
              Center(
                child: Text(
                  myGain > 0 ? '🎉 \u200E+$myGain' : (p.kind == 'act' && p.actor == me ? 'خلص دورك 👏' : 'ما جبتها هالمرة 😅'),
                  style: AppText.logo.copyWith(fontSize: 44, color: myGain > 0 ? AppColors.gold : AppColors.sand),
                ).animate().scale(begin: const Offset(.4, .4), curve: Curves.elasticOut, duration: 800.ms),
              ),
              const SizedBox(height: 8),
              ...switch (p.kind) {
                'choice' => _choice(p),
                'vote' => _vote(p),
                'act' => _act(p),
                _ => _mystery(p),
              },
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (isHost) BigButton(label: last ? 'النتائج 📊' : 'التالي', icon: Icons.west_rounded, onPressed: onNext) else _HostWait(s: s),
        const SizedBox(height: 14),
      ],
    );
  }

  List<RoomPlayer> _who(Object value) => [
    for (final e in s.picks.entries)
      if (e.value == value) ?s.player(e.key),
  ];

  Widget _faces(List<RoomPlayer> ps) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final x in ps.take(5))
        Padding(
          padding: const EdgeInsets.only(left: 2),
          child: PlayerAvatar(emoji: x.emoji, color: colorOf(x), size: 30),
        ),
    ],
  );

  List<Widget> _choice(Prompt p) => [
    _QuestionCard(text: s.currentRound == OnlineRound.proverb ? '${p.text} ${p.options[p.answer]}' : p.text),
    const SizedBox(height: 12),
    for (final (i, o) in p.options.indexed)
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: _OptionButton(
          text: i == p.answer ? '✅ $o' : o,
          color: i == p.answer ? AppColors.turquoise : Colors.white38,
          selected: i == p.answer,
          dim: i != p.answer && _who(i).isEmpty,
          trailing: _faces(_who(i)),
        ),
      ),
    _gainsList(),
  ];

  List<Widget> _vote(Prompt p) {
    final counts = <String, int>{};
    for (final v in s.picks.values) {
      counts[v as String] = (counts[v] ?? 0) + 1;
    }
    final most = counts.values.fold(0, (a, b) => a > b ? a : b);
    bool top(RoomPlayer x) => most >= 2 && counts[x.id] == most;
    final ranked = s.players.where((x) => counts.containsKey(x.id)).toList()..sort((a, b) => counts[b.id]!.compareTo(counts[a.id]!));
    return [
      _QuestionCard(text: p.text),
      const SizedBox(height: 12),
      if (ranked.isEmpty) Center(child: Text('ولا أحد صوّت! 😴', style: AppText.body)),
      for (final (i, x) in ranked.indexed)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: colorOf(x).withValues(alpha: top(x) ? .35 : .15),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: top(x) ? AppColors.gold : Colors.white12, width: top(x) ? 3 : 2),
          ),
          child: Row(
            children: [
              PlayerAvatar(emoji: x.emoji, color: colorOf(x), size: 44),
              const SizedBox(width: 10),
              Expanded(
                child: Text(x.name, style: AppText.button.copyWith(fontSize: 20, color: AppColors.cream)),
              ),
              _faces(_who(x.id)),
              const SizedBox(width: 8),
              Text('${counts[x.id]} 🗳', style: AppText.big.copyWith(fontSize: 22)),
            ],
          ),
        ).animate(delay: (120 * i).ms).fadeIn().slideX(begin: .2),
      _gainsList(empty: 'ما في أغلبية… ما أحد أخذ نقاط 🤷'),
    ];
  }

  List<Widget> _act(Prompt p) => [
    Center(child: Text('الكلمات اللي انعرفت', style: AppText.big.copyWith(fontSize: 22))),
    if (p.guessed.isEmpty) Center(child: Text('ولا كلمة! 😂', style: AppText.body)),
    for (final g in p.guessed) Center(child: Text('✅ $g', style: AppText.body)),
    const SizedBox(height: 10),
    _gainsList(),
  ];

  List<Widget> _mystery(Prompt p) {
    final c = cases.firstWhere((x) => x.id == p.caseId);
    final culprit = c.culpritSuspect;
    return [
      CulpritCard(suspect: culprit, color: AppColors.coral, solution: c.solution),
      const SizedBox(height: 10),
      for (final x in s.players)
        if (s.picks[x.id] != null)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: (s.picks[x.id] == c.culprit ? AppColors.turquoise : AppColors.coral).withValues(alpha: .16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                PlayerAvatar(emoji: x.emoji, color: colorOf(x), size: 34),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(x.name, style: AppText.button.copyWith(fontSize: 18, color: AppColors.cream)),
                ),
                Text('اتّهم ${c.suspects.firstWhere((y) => y.id == s.picks[x.id], orElse: () => culprit).name}', style: AppText.small),
                Text(s.picks[x.id] == c.culprit ? ' ✅' : ' ❌', style: const TextStyle(fontSize: 20)),
              ],
            ),
          ),
    ];
  }

  Widget _gainsList({String empty = 'ولا أحد جابها! 😅'}) {
    final winners = s.players.where((x) => (s.gains[x.id] ?? 0) > 0).toList()..sort((a, b) => s.gains[b.id]!.compareTo(s.gains[a.id]!));
    if (winners.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Center(child: Text(empty, style: AppText.body)),
      );
    }
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [for (final x in winners) InfoChip(text: '${x.emoji} ${x.name} \u200E+${s.gains[x.id]}', color: AppColors.turquoise)],
    );
  }
}

// Scores and the end -----------------------------------------------------------

class _Standings extends StatelessWidget {
  const _Standings({required this.s});
  final RoomState s;

  @override
  Widget build(BuildContext context) {
    final rows = s.standings;
    return Column(
      children: [
        for (final (i, p) in rows.indexed)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: colorOf(p).withValues(alpha: i == 0 ? .35 : .14),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: i == 0 ? AppColors.gold : Colors.white12, width: i == 0 ? 3 : 2),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 36,
                  child: GameArt.medal(i + 1) == null
                      ? Text('${i + 1}', style: AppText.big.copyWith(fontSize: 22))
                      : GameIcon(emoji: '🏅', asset: GameArt.medal(i + 1), size: 26),
                ),
                PlayerAvatar(emoji: p.emoji, color: colorOf(p), size: 42),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(p.name, style: AppText.button.copyWith(fontSize: 20, color: AppColors.cream)),
                ),
                Text(
                  '${p.score}',
                  textDirection: TextDirection.ltr,
                  style: AppText.big.copyWith(fontSize: 26, color: AppColors.gold),
                ),
              ],
            ),
          ).animate(delay: (100 * i).ms).fadeIn().slideX(begin: .25),
      ],
    );
  }
}

class _ScoresView extends StatelessWidget {
  const _ScoresView({required this.s, required this.isHost, this.onNext});
  final RoomState s;
  final bool isHost;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final last = s.round + 1 >= s.plan.length;
    final top = s.standings.first;
    return Column(
      children: [
        const SizedBox(height: 6),
        Text('📊 النتائج', style: AppText.title),
        HostRow(
          mood: HostMood.happy,
          line: last ? 'الجولة الأخيرة خلصت… مين الفايز؟ 🥁' : '${top.name} بالصدارة ${top.emoji}… بس اللعب ما خلص!',
          size: 70,
        ),
        const SizedBox(height: 10),
        Expanded(
          child: SingleChildScrollView(child: _Standings(s: s)),
        ),
        if (isHost)
          BigButton(label: last ? 'شوف الفايز 👑' : 'الجولة الجاية', icon: Icons.west_rounded, onPressed: onNext)
        else
          _HostWait(s: s),
        const SizedBox(height: 14),
      ],
    );
  }
}

class _FinishedView extends StatelessWidget {
  const _FinishedView({required this.s, required this.onBack});
  final RoomState s;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final w = s.standings.first;
    final tie = s.standings.length > 1 && s.standings[1].score == w.score;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              const SizedBox(height: 10),
              Center(
                child: const GameIcon(
                  emoji: '👑',
                  asset: GameArt.crown,
                  size: 64,
                ).animate(onPlay: (c) => c.repeat(reverse: true)).moveY(begin: 0, end: -8),
              ),
              Center(
                child: PlayerAvatar(emoji: w.emoji, color: colorOf(w), size: 120, glow: true, ring: AppColors.gold),
              ),
              Center(
                child: Text(
                  tie ? 'تعادل! 🤝' : w.name,
                  style: AppText.logo.copyWith(fontSize: 56, color: AppColors.gold),
                ).animate().scale(begin: const Offset(.3, .3), curve: Curves.elasticOut, duration: 1.seconds),
              ),
              HostRow(mood: HostMood.celebrating, line: tie ? 'ما قدرت أفرّق بينكم! 😂' : 'مبروك يا ${w.name}! سهرة ولا أحلى 🎉', size: 76),
              const SizedBox(height: 12),
              _Standings(s: s),
            ],
          ),
        ),
        BigButton(
          label: 'ارجع للرئيسية',
          icon: Icons.home_rounded,
          color: AppColors.turquoise,
          textColor: AppColors.ink,
          onPressed: onBack,
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}

class _ClosedView extends StatelessWidget {
  const _ClosedView({required this.onBack});
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Spacer(),
        const HostRow(mood: HostMood.sad, line: 'الغرفة تسكّرت… صاحبها طلع 😢', size: 100),
        const Spacer(),
        BigButton(label: 'ارجع', icon: Icons.home_rounded, onPressed: onBack),
        const SizedBox(height: 14),
      ],
    );
  }
}
