import 'dart:async';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../cases/case_file.dart';
import '../cases/case_screen.dart';
import '../core/music.dart';
import '../core/nav.dart';
import '../core/numbers.dart';
import '../core/remote_control.dart';
import '../core/sfx.dart';
import '../core/telemetry.dart';
import '../core/theme.dart';
import '../features/host/salloum.dart';
import '../features/rounds/round_widgets.dart';
import '../game/models.dart';
import '../widgets/big_button.dart';
import '../widgets/fit.dart';
import '../widgets/game_icon.dart';
import '../widgets/background_theme.dart';
import '../widgets/keep_awake.dart';
import '../widgets/music_spot.dart';
import '../widgets/night_background.dart';
import '../widgets/player_avatar.dart';
import '../widgets/round_poster.dart';
import 'room_backend.dart';
import 'room_session.dart';
import 'room_state.dart';
import '../widgets/game_icon_button.dart';
import '../core/share.dart';
import '../widgets/show_title.dart';

Color colorOf(RoomPlayer p) => playerColors[p.color % playerColors.length];

/// A room player as a game [Player], for the shared player widgets.
Player asPlayer(RoomPlayer p, int i) => Player(id: i, name: p.name, emoji: p.emoji, color: colorOf(p));

/// One phone in an online room. The host's phone also runs the game.
class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key, required this.client, required this.cases, this.name = '', this.emoji = '', this.host, this.bots = false});
  final RoomClient client;
  final RoomHost? host;
  final List<CaseFile> cases;

  /// Who a guest comes in as. The host is in from the start.
  final String name;
  final String emoji;

  /// Rooms inside this app (dev builds): bots can join and be watched.
  final bool bots;

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> with WidgetsBindingObserver {
  RoomState? _s;
  bool _closed = false;
  RoomUnreadable? _trouble;

  StreamSubscription<RoomState?>? _sub;
  StreamSubscription<bool>? _reach;
  Timer? _relisten;
  int _fails = 0;

  /// This phone has no connection (for more than a moment).
  bool _offline = false;
  Timer? _offlineSoon;

  /// Time ran out and the host's phone still says nothing.
  bool _hostSilent = false;
  Timer? _silence;

  /// The game is on this phone's screen, not behind another app.
  bool _inFront = true;

  /// Asking the host to be let in.
  int _asks = 0;
  Timer? _askAgain;

  /// Dev builds: bots, and whose phone this screen shows.
  final _bots = <RoomBot>[];
  late String _viewAs = widget.client.id;

  /// What this phone picked, per question.
  final _mine = <String, Map<String, Object>>{};

  /// The act word this phone already called, until the next one shows up.
  String? _called;

  RoomBackend get _backend => widget.client.backend;
  bool get _isHost => widget.host != null && _viewAs == widget.client.id;
  RoomClient get _me => _viewAs == widget.client.id ? widget.client : RoomClient(_backend, widget.client.code, _viewAs);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listen();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    _reach?.cancel();
    for (final t in [_relisten, _offlineSoon, _silence, _askAgain]) {
      t?.cancel();
    }
    for (final b in _bots) {
      b.stop();
    }
    widget.host?.close();
    super.dispose();
  }

  // What the room says -------------------------------------------------------

  void _listen() {
    _sub = widget.client.states.listen(_show, onError: _lost);
    _reach = widget.client.reachable.listen(_reached, onError: (_) {});
  }

  void _show(RoomState? s) {
    if (!mounted) return;
    final before = _s;
    _fails = 0;
    _silence?.cancel();
    setState(() {
      _hostSilent = false;
      _trouble = null;
      if (s == null) {
        _closed = true;
      } else {
        _s = s;
      }
    });
    if (s == null) return;
    final id = widget.client.id;
    if (s.player(id) == null) {
      _ask();
      return;
    }
    _askAgain?.cancel();
    if (s.phase != before?.phase || before?.player(id) == null) _sound(s.phase);
    if (before == null) {
      // Back in a room this phone was in before: tell the host.
      if (widget.host == null) _quiet(widget.client.join(widget.name, widget.emoji), 'room rejoin');
      return;
    }
    // A question went by without an answer from here, or the host gave up on
    // this phone. Its player is right here, so say so.
    final passed = before.phase == RoomPhase.question && s.phase == RoomPhase.reveal && s.picks[id] == null;
    final givenUp = s.away.contains(id) && !before.away.contains(id);
    if (_inFront && (passed || givenUp)) _quiet(widget.client.here(), 'room here');
  }

  void _lost(Object e, StackTrace st) {
    if (!mounted) return;
    if (e is RoomUnreadable) {
      // Still listening: the next state may read fine.
      setState(() => _trouble = e);
      return;
    }
    if (_fails == 0) Telemetry.error(e, st, where: 'room watch');
    _sub?.cancel();
    _reach?.cancel();
    _reached(false);
    // Again in 1, 2, 4… seconds, at most 15.
    _relisten = Timer(Duration(seconds: min(15, 1 << min(_fails++, 4))), _listen);
  }

  void _reached(bool ok) {
    _offlineSoon?.cancel();
    if (!mounted || ok == !_offline) return;
    if (ok) {
      setState(() => _offline = false);
    } else {
      // Not for a hiccup.
      _offlineSoon = Timer(const Duration(seconds: 2), () => setState(() => _offline = true));
    }
  }

  /// Asks to be let in, and again while nothing comes back. The same goes
  /// for whoever came too late, once the others are back in the lobby.
  void _ask() {
    final s = _s!;
    if (s.phase != RoomPhase.lobby || s.players.length >= OnlineNumbers.maxPlayers) {
      _askAgain?.cancel();
      _asks = 0;
      return;
    }
    if (_askAgain?.isActive ?? false) return;
    if (_asks < 4) _quiet(widget.client.join(widget.name, widget.emoji), 'room join');
    _askAgain = Timer(const Duration(seconds: 10), () {
      if (!mounted) return;
      setState(() => _asks++);
      _ask();
    });
  }

  /// The countdown is over: the host's phone should show the answer any
  /// moment now.
  void _timeUp() {
    if (widget.host != null) return;
    _silence?.cancel();
    _silence = Timer(const Duration(seconds: 8), () => setState(() => _hostSilent = true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // "Inactive" is a call or a share sheet over the game: still here.
    final front = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    if (front == _inFront) return;
    _inFront = front;
    widget.host?.setAway(!front);
    if (front && (_s?.away.contains(widget.client.id) ?? false)) _quiet(widget.client.here(), 'room here');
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

  // What this phone says ------------------------------------------------------

  /// Sends something the game can go on without.
  void _quiet(Future<void> sending, String where) => sending.catchError((Object e, StackTrace st) => Telemetry.error(e, st, where: where));

  /// Sends something the player did; [undo] if it can't get there.
  void _deliver(Future<void> sending, String where, VoidCallback undo) {
    sending.catchError((Object e, StackTrace st) {
      Telemetry.error(e, st, where: where);
      if (!mounted) return;
      setState(undo);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ما وصلت 📶 جرّب مرة ثانية', style: AppText.body)));
    });
  }

  void _answer(Object value) {
    final s = _s!, mine = _mine[_viewAs] ??= {};
    if (mine[s.stepKey] != null) return;
    Sfx.instance
      ..play(Sound.pop)
      ..medium();
    setState(() => mine[s.stepKey] = value);
    _deliver(_me.answer(s.stepKey, value), 'room answer', () => mine.remove(s.stepKey));
  }

  /// The actor's call on [word]: who got it, or null for another word.
  void _call(RoomState s, String word, String? got) {
    if (_called == word) return;
    setState(() => _called = word);
    _deliver(_me.act(s.stepKey, word, got), 'room act', () => _called = null);
  }

  /// The host moves on from [seen]. A second tap, meant for what is already
  /// gone, does nothing.
  void _next(RoomState seen) {
    final s = _s;
    if (s == null || s.phase != seen.phase || s.stepKey != seen.stepKey) return;
    widget.host!.next();
  }

  void _addBot() {
    final i = _bots.length + 1;
    final client = RoomClient(_backend, widget.client.code, 'bot$i');
    _bots.add(RoomBot(client, widget.cases, rightAnswer: () => widget.host?.engine.state.prompt?.answer)..run());
    client.join('بوت $i', const ['🤖', '👾', '🦾', '🛸', '🎲', '🧩', '🪀', '🎈', '🪁'][(i - 1) % 9]);
  }

  Future<bool> _confirmLeave() async {
    final s = _s;
    if (_closed || s?.player(widget.client.id) == null) return true;
    if (_trouble == null && s!.phase != RoomPhase.finished) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: AppColors.cream,
          title: Text(widget.host != null ? 'تسكّر الغرفة؟' : 'تطلع من الغرفة؟', style: AppText.big.copyWith(color: AppColors.ink)),
          content: Text(widget.host != null ? 'اللعبة بتخلص عند الكل.' : 'تقدر ترجع بنفس الكود.', style: AppText.body.copyWith(color: AppColors.ink)),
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
      if (ok != true) return false;
    }
    // Nobody waits for this phone then. No need to wait for it to get there.
    if (widget.host == null) _quiet(widget.client.leave(), 'room leave');
    return true;
  }

  // The screen -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final (key, body) = _body();
    final notice = _notice();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmLeave() && nav.mounted) nav.pop();
      },
      // They are all on a call while they play.
      child: MusicSpot(
        MusicLevel.none,
        child: KeepAwake(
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
                      AnimatedSize(
                        duration: const Duration(milliseconds: 250),
                        child: notice == null ? const SizedBox(width: double.infinity) : _Notice(text: notice),
                      ),
                      if (widget.bots && widget.host != null && _s != null && _bots.isNotEmpty) _viewBar(),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 350),
                          transitionBuilder: zoomFadeTransition,
                          child: KeyedSubtree(key: ValueKey('$key-$_viewAs'), child: body),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// What is holding things up, if anything.
  String? _notice() {
    final s = _s;
    if (_closed || _trouble != null) return null;
    if (_offline) return '📶 النت مقطوع عندك… نحاول نرجعك';
    if (s == null || widget.host != null) return null;
    final host = s.player(s.hostId)!.name;
    if (s.hostAway) return '👑 $host طلع من اللعبة شوي… الوقت واقف ⏸';
    if (_hostSilent) return '👑 جوال $host ما يرد… ننتظره يرجع';
    return null;
  }

  Widget _topBar() {
    final s = _s;
    return Row(
      children: [
        GameIconButton.back(context),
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
          GameIconButton(icon: Icons.skip_next_rounded, tooltip: 'خلّص الحين', onPressed: () => _next(s)),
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
                  label: Text('${s.player(id)!.emoji} ${s.player(id)!.name}', style: AppText.small.copyWith(fontSize: 13, color: AppColors.ink)),
                  selected: id == _viewAs,
                  onSelected: (_) => setState(() => _viewAs = id),
                  visualDensity: VisualDensity.compact,
                ),
              ),
        ],
      ),
    );
  }

  /// The view for right now, and a key that changes when it becomes another.
  (String, Widget) _body() {
    void back() => Navigator.of(context).maybePop();
    final s = _s;
    if (_closed) return ('closed', _Outside(mood: HostMood.sad, line: 'الغرفة تسكّرت… صاحبها طلع 😢', onBack: back));
    if (_trouble case final t?) {
      return (
        'trouble',
        _Outside(
          mood: HostMood.puzzled,
          line: switch (t.why) {
            RoomTrouble.newerHost => 'صاحب الغرفة عنده نسخة أجدد. حدّث لعبتك وتعال! ⬆️',
            RoomTrouble.olderHost => 'صاحب الغرفة عنده نسخة قديمة. خلّه يحدّث اللعبة ويفتح غرفة ثانية ⬆️',
            RoomTrouble.garbled => 'هالغرفة فيها شي غلط 🤔 افتحوا غرفة جديدة',
          },
          onBack: back,
        ),
      );
    }
    if (s == null) return ('loading', const Center(child: CircularProgressIndicator(color: AppColors.gold)));
    if (s.player(_viewAs) == null) return _doorstep(s, back);
    final onNext = widget.host == null ? null : () => _next(s);
    final view = switch (s.phase) {
      RoomPhase.lobby => _LobbyView(
        s: s,
        isHost: _isHost,
        onStart: (plan) => widget.host!.start(plan),
        onBot: widget.bots && widget.host != null && s.players.length < OnlineNumbers.maxPlayers ? () => setState(_addBot) : null,
      ),
      RoomPhase.intro => _IntroView(s: s, isHost: _isHost, onNext: onNext),
      RoomPhase.question => _question(s),
      RoomPhase.act => _ActView(
        s: s,
        me: _viewAs,
        called: _called == s.prompt!.word,
        onGot: (id) => _call(s, s.prompt!.word, id),
        timer: _Countdown(key: ValueKey(s.stepKey), s: s, onEnd: _timeUp),
      ),
      RoomPhase.reveal => _RevealView(s: s, me: _viewAs, isHost: _isHost, cases: widget.cases, onNext: onNext),
      RoomPhase.scores => _ScoresView(s: s, isHost: _isHost, onNext: onNext),
      RoomPhase.finished => _FinishedView(s: s, onBack: back, onAgain: _isHost ? widget.host!.again : null),
    };
    return ('${s.phase.name}-${s.stepKey}', view);
  }

  /// This phone is watching the room but not in it (yet).
  (String, Widget) _doorstep(RoomState s, VoidCallback back) {
    final host = s.player(s.hostId)!.name;
    if (s.phase != RoomPhase.lobby) {
      return ('late', _Outside(mood: HostMood.cheeky, line: 'بدأوا قبل توصل 😅 خلّك هنا، وأول ما يخلصون هاللعبة ندخّلك معهم', onBack: back));
    }
    if (s.players.length >= OnlineNumbers.maxPlayers) {
      return ('full', _Outside(mood: HostMood.shocked, line: 'الغرفة مليانة! 😅 أكثر شي ${OnlineNumbers.maxPlayers} لاعبين', onBack: back));
    }
    return (
      'door-${_asks > 0}',
      _Outside(
        mood: HostMood.happy,
        line: _asks == 0 ? 'ندقّ الباب… 🚪 لحظة وتدخل عند $host' : 'ما ردّ علينا… خلّ $host يفتح اللعبة على جواله، وتدخل على طول',
        waiting: true,
        onBack: back,
      ),
    );
  }

  Widget _question(RoomState s) {
    final p = s.prompt!;
    final mine = _mine[_viewAs]?[s.stepKey];
    final done = mine != null || s.answered.contains(_viewAs);
    final timer = _Countdown(key: ValueKey(s.stepKey), s: s, onEnd: _timeUp);
    final status = _Waiting(s: s, done: done);
    return switch (p.kind) {
      'choice' => _ChoiceView(s: s, picked: mine as int?, done: done, onPick: _answer, timer: timer, status: status),
      'vote' => _VoteView(s: s, picked: mine as String?, done: done, onPick: _answer, timer: timer, status: status),
      _ => switch (widget.cases.where((c) => c.id == p.caseId).firstOrNull) {
        final file? => _MysteryView(file: file, picked: mine as String?, done: done, onPick: _answer, timer: timer, status: status),
        // The host's app knows a case this one doesn't.
        null => _NoCase(timer: timer, status: status),
      },
    };
  }
}

// Shared bits ----------------------------------------------------------------

/// A line on top about what everyone is waiting for.
class _Notice extends StatelessWidget {
  const _Notice({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(16)),
      child: Text(
        text,
        style: AppText.button.copyWith(fontSize: 16, color: AppColors.ink),
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// Seconds left. Counted on this phone, and set by the host's clock whenever
/// the two drift apart: after a lost connection, or coming in mid-question.
class _Countdown extends StatefulWidget {
  const _Countdown({super.key, required this.s, required this.onEnd});
  final RoomState s;
  final VoidCallback onEnd;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  /// What was left at [_since]; the clock stands still while that is null.
  late Duration _rest;
  DateTime? _since;
  late int _shown;
  Timer? _t;

  Duration get _left {
    final since = _since;
    final left = since == null ? _rest : _rest - clock.now().difference(since);
    return left.isNegative ? Duration.zero : left;
  }

  void _set(Duration left) {
    _rest = left;
    _since = widget.s.hostAway ? null : clock.now();
    _shown = (left.inMilliseconds / 1000).round();
  }

  static Duration? _hosts(RoomState s) => s.left == null ? null : Duration(milliseconds: s.left!);

  @override
  void initState() {
    super.initState();
    _set(_hosts(widget.s) ?? Duration(seconds: widget.s.seconds));
    _t = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void didUpdateWidget(_Countdown old) {
    super.didUpdateWidget(old);
    if (widget.s.version == old.s.version) return;
    final mine = _left, hosts = _hosts(widget.s) ?? mine;
    // A second or so is only the news travelling.
    _set((hosts - mine).inMilliseconds.abs() > 1500 ? hosts : mine);
  }

  void _tick() {
    final now = (_left.inMilliseconds / 1000).round();
    if (now == _shown) return;
    setState(() => _shown = now);
    if (now == 0) widget.onEnd();
    if (now <= 5 && now > 0) Sfx.instance.play(Sound.tickUrgent);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urgent = _shown <= 5;
    return SizedBox(
      width: 58,
      height: 58,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: widget.s.seconds == 0 ? 0 : (_shown / widget.s.seconds).clamp(0, 1),
            strokeWidth: 6,
            color: urgent ? AppColors.coral : AppColors.turquoise,
            backgroundColor: Colors.white12,
          ),
          Text(
            '$_shown',
            style: AppText.big.copyWith(fontSize: _shown >= 100 ? 17 : 24, color: urgent ? AppColors.coral : AppColors.cream),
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
    final of = s.players.where((p) => s.answered.contains(p.id) || !s.away.contains(p.id)).length;
    return Column(
      children: [
        Text(done ? 'تم ✅ ننتظر الباقين (${s.answered.length}/$of)' : 'جاوبوا ${s.answered.length} من $of', style: AppText.small),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            spacing: 4,
            children: [
              for (final p in s.players)
                Opacity(
                  opacity: s.answered.contains(p.id) ? 1 : .25,
                  child: PlayerAvatar(emoji: s.away.contains(p.id) ? '💤' : p.emoji, color: colorOf(p), size: 30),
                ),
            ],
          ),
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
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              children: [
                if (label.isNotEmpty) InfoChip(text: label),
                const SizedBox(width: 6),
                if (s.steps > 1) Text('${s.step + 1}/${s.steps}', style: AppText.big.copyWith(fontSize: 20, color: AppColors.sand)),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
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

class _LobbyView extends ConsumerStatefulWidget {
  const _LobbyView({required this.s, required this.isHost, required this.onStart, this.onBot});
  final RoomState s;
  final bool isHost;
  final ValueChanged<List<OnlineRound>> onStart;
  final VoidCallback? onBot;

  @override
  ConsumerState<_LobbyView> createState() => _LobbyViewState();
}

class _LobbyViewState extends ConsumerState<_LobbyView> {
  /// Last game's rounds, when this is not the first.
  late final _rounds = (widget.s.plan.isEmpty ? OnlineRound.values : widget.s.plan).toSet();

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final offered = OnlineRound.offered(ref.watch(remoteProvider));
    if (_rounds.intersection(offered.toSet()).isEmpty) _rounds.addAll(offered);
    final picked = offered.where(_rounds.contains).toList();
    final enough = s.players.length >= OnlineNumbers.minPlayers;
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
                  onPressed: () => shareOut(
                    'room_invite',
                    ShareParams(
                      text: 'تعال العب معنا دوّرها 🎉\nافتح اللعبة ← العب عن بعد، واكتب الكود: ${s.code}\nونتكلم بمكالمة واتساب 📞',
                      sharePositionOrigin: shareOrigin(context),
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
                          if (p.id == s.hostId)
                            const Padding(
                              padding: EdgeInsetsDirectional.only(start: 5),
                              child: GameIcon(emoji: '👑', asset: GameArt.crown, size: 20),
                            ),
                          if (s.away.contains(p.id)) const Text(' 💤', style: TextStyle(fontSize: 16)),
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
                    for (final r in offered)
                      FilterChip(
                        label: Text(r.title, style: AppText.button.copyWith(fontSize: 16, color: AppColors.ink)),
                        selected: _rounds.contains(r),
                        selectedColor: AppColors.gold,
                        backgroundColor: Colors.white24,
                        onSelected: (on) => setState(() => on ? _rounds.add(r) : (picked.length > 1 ? _rounds.remove(r) : null)),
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
            onPressed: enough ? () => widget.onStart(picked) : null,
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
        Expanded(
          child: Middle(
            children: [
              Text('الجولة ${s.round + 1} من ${s.plan.length}', style: AppText.big.copyWith(color: AppColors.sand, fontSize: 22)),
              const SizedBox(height: 14),
              RoundPoster(title: r.label, cover: r.cover, art: r.art, emoji: r.emoji),
              const SizedBox(height: 14),
              HostRow(mood: HostMood.announcing, line: r.rule, size: 84),
            ],
          ),
        ),
        if (isHost) BigButton(label: 'يلا!', icon: Icons.play_arrow_rounded, onPressed: onNext) else _HostWait(s: s),
        const SizedBox(height: 14),
      ],
    );
  }
}

// Questions -------------------------------------------------------------------

class _ChoiceView extends StatelessWidget {
  const _ChoiceView({required this.s, required this.picked, required this.done, required this.onPick, required this.timer, required this.status});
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
        Expanded(
          child: Middle(
            alignment: Alignment.topCenter,
            children: [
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
            ],
          ),
        ),
        status,
        const SizedBox(height: 14),
      ],
    );
  }
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({super.key, required this.text, required this.color, this.selected = false, this.dim = false, this.onTap, this.trailing});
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
  const _VoteView({required this.s, required this.picked, required this.done, required this.onPick, required this.timer, required this.status});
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
  const _MysteryView({required this.file, required this.picked, required this.done, required this.onPick, required this.timer, required this.status});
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
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text('${c.emoji} ${c.title}', style: AppText.big.copyWith(fontSize: 24)),
              ),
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
  const _ActView({required this.s, required this.me, required this.called, required this.onGot, required this.timer});
  final RoomState s;
  final String me;

  /// This word is done; the next one is on its way.
  final bool called;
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
          Expanded(
            child: Middle(
              alignment: Alignment.topCenter,
              children: [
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
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 150),
                  opacity: called ? .4 : 1,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final o in others)
                        GestureDetector(
                          key: ValueKey('got-${o.id}'),
                          onTap: called
                              ? null
                              : () {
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
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          BigButton(
            label: 'صعبة! كلمة ثانية',
            icon: Icons.skip_next_rounded,
            color: AppColors.coral,
            height: 56,
            onPressed: called
                ? null
                : () {
                    Sfx.instance.play(Sound.flip);
                    onGot(null);
                  },
          ),
        ] else
          Expanded(
            child: Middle(
              children: [
                PlayerAvatar(
                  emoji: actor.emoji,
                  color: colorOf(actor),
                  size: 110,
                  glow: true,
                ).animate(onPlay: (c) => c.repeat(reverse: true)).rotate(begin: -.03, end: .03, duration: 500.ms),
                Text(
                  '${actor.name} يمثّل!',
                  style: AppText.logo.copyWith(fontSize: 46, color: AppColors.gold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const HostRow(mood: HostMood.happy, line: 'طالعوا الكاميرا وصيحوا الجواب بالمكالمة! 📞🔊', size: 76),
              ],
            ),
          ),
        const SizedBox(height: 10),
        if (p.guessed.isNotEmpty)
          Text('عرفوا ${p.guessed.length} ${p.guessed.length == 1 ? 'كلمة' : 'كلمات'} 🔥', style: AppText.body.copyWith(color: AppColors.turquoise)),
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
    final c = cases.where((x) => x.id == p.caseId).firstOrNull;
    if (c == null) {
      return [const HostRow(mood: HostMood.sad, line: 'هالقضية ما عندك… حدّث اللعبة عشان تشوف الحل', size: 84), const SizedBox(height: 10), _gainsList()];
    }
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
                  child: Text('${p.name}${s.away.contains(p.id) ? ' 💤' : ''}', style: AppText.button.copyWith(fontSize: 20, color: AppColors.cream)),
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
        const ScreenTitle('النتائج', art: GameArt.bigTrophy, size: 42),
        HostRow(mood: HostMood.happy, line: last ? 'الجولة الأخيرة خلصت… مين الفايز؟ 🥁' : '${top.name} بالصدارة ${top.emoji}… بس اللعب ما خلص!', size: 70),
        const SizedBox(height: 10),
        Expanded(
          child: SingleChildScrollView(child: _Standings(s: s)),
        ),
        if (isHost) BigButton(label: last ? 'شوف الفايز 👑' : 'الجولة الجاية', icon: Icons.west_rounded, onPressed: onNext) else _HostWait(s: s),
        const SizedBox(height: 14),
      ],
    );
  }
}

class _FinishedView extends StatelessWidget {
  const _FinishedView({required this.s, required this.onBack, this.onAgain});
  final RoomState s;
  final VoidCallback onBack;

  /// Host only: everyone back to the lobby for another game.
  final VoidCallback? onAgain;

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
                child: const GameIcon(emoji: '👑', asset: GameArt.crown, size: 64).animate(onPlay: (c) => c.repeat(reverse: true)).moveY(begin: 0, end: -8),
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
        if (onAgain != null) ...[
          BigButton(label: 'لعبة ثانية', icon: Icons.replay_rounded, onPressed: onAgain),
          const SizedBox(height: 10),
        ] else ...[
          Text('تبون بعد؟ خلّوا ${s.player(s.hostId)!.name} يضغط «لعبة ثانية»', style: AppText.small, textAlign: TextAlign.center),
          const SizedBox(height: 8),
        ],
        BigButton(label: 'ارجع للرئيسية', icon: Icons.home_rounded, color: AppColors.turquoise, textColor: AppColors.ink, onPressed: onBack),
        const SizedBox(height: 14),
      ],
    );
  }
}

/// Not in the game (yet, or any more): why, and the way back.
class _Outside extends StatelessWidget {
  const _Outside({required this.mood, required this.line, required this.onBack, this.waiting = false});
  final HostMood mood;
  final String line;
  final VoidCallback onBack;
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Spacer(),
        HostRow(mood: mood, line: line, size: 100),
        if (waiting) ...[const SizedBox(height: 26), const CircularProgressIndicator(color: AppColors.gold)],
        const Spacer(),
        BigButton(label: 'ارجع', icon: Icons.home_rounded, onPressed: onBack),
        const SizedBox(height: 14),
      ],
    );
  }
}

/// A case from a newer app: this phone sits the question out.
class _NoCase extends StatelessWidget {
  const _NoCase({required this.timer, required this.status});
  final Widget timer;
  final Widget status;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Align(alignment: AlignmentDirectional.centerEnd, child: timer),
        const Spacer(),
        const HostRow(mood: HostMood.puzzled, line: 'هالقضية جديدة وما عندك ملفها. حدّث اللعبة، والحين اسمعها من أصحابك بالمكالمة 📞', size: 90),
        const Spacer(),
        status,
        const SizedBox(height: 14),
      ],
    );
  }
}
