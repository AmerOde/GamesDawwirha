import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../cases/case_file.dart';
import '../core/music.dart';
import '../core/nav.dart';
import '../core/numbers.dart';
import '../core/sfx.dart';
import '../core/telemetry.dart';
import '../core/theme.dart';
import '../features/host/salloum.dart';
import '../widgets/background_theme.dart';
import '../widgets/game_dialog.dart';
import '../widgets/game_icon.dart';
import '../widgets/game_icon_button.dart';
import '../widgets/keep_awake.dart';
import '../widgets/music_spot.dart';
import '../widgets/night_background.dart';
import '../widgets/show_title.dart';
import '../widgets/slab.dart';
import 'act_view.dart';
import 'lobby_view.dart';
import 'question_views.dart';
import 'reveal_view.dart';
import 'room_backend.dart';
import 'room_pieces.dart';
import 'room_session.dart';
import 'room_state.dart';
import 'score_views.dart';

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

  /// The points as they stood when a round was over, by player, and which
  /// round of which game that was. The scoreboard counts up from there.
  Map<String, int> _points = const {}, _pointsBefore = const {};
  (int game, int round)? _pointsOf;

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
    if (s.phase == RoomPhase.scores) _keepPoints(s);
    final id = widget.client.id;
    if (s.player(id) == null) {
      _ask();
      return;
    }
    _askAgain?.cancel();
    if (s.phase != before?.phase || before?.player(id) == null) _sound(s);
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

  /// What the last scoreboard showed, for the one that is there now.
  void _keepPoints(RoomState s) {
    final of = (s.game, s.round);
    if (_pointsOf == of) return;
    _pointsBefore = s.round == 0
        ? {for (final p in s.players) p.id: 0}
        : _pointsOf == (s.game, s.round - 1)
        ? _points
        : const {};
    _points = {for (final p in s.players) p.id: p.score};
    _pointsOf = of;
  }

  void _sound(RoomState s) {
    final sfx = Sfx.instance;
    switch (s.phase) {
      case RoomPhase.question || RoomPhase.act:
        sfx.play(Sound.flip);
      case RoomPhase.reveal:
        final right = (s.gains[_viewAs] ?? 0) > 0, asked = s.prompt!.kind == 'choice' || s.prompt!.kind == 'mystery';
        sfx.play(
          right
              ? Sound.correct
              : asked && s.picks[_viewAs] != null
              ? Sound.wrong
              : Sound.pop,
        );
        if (right) sfx.medium();
      case RoomPhase.finished:
        // The show has sounds of its own.
        break;
      default:
        sfx.play(Sound.whoosh);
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ما وصلت 😕 جرّب مرة ثانية', style: AppText.body)));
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
        builder: (c) => GameDialog(
          title: widget.host != null ? 'تسكّر الغرفة؟' : 'تطلع من الغرفة؟',
          text: widget.host != null ? 'اللعبة بتخلص عند الكل.' : 'تقدر ترجع بنفس الكود.',
          choices: [
            DialogChoice('لا', () => Navigator.pop(c, false)),
            DialogChoice('إي', () => Navigator.pop(c, true), look: SlabLook.wrong),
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
              // It ends on the stage, like a سهرة on one phone.
              scene: _atTheEnd ? GameScene.stage : GameScene.city,
              veil: _atTheEnd ? SceneVeil.soft : SceneVeil.normal,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Column(
                    children: [
                      if (!_atTheEnd) ...[const SizedBox(height: 4), _topBar()],
                      AnimatedSize(
                        duration: const Duration(milliseconds: 250),
                        child: notice == null ? const SizedBox(width: double.infinity) : RoomNotice(notice.$1, notice.$2),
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
  (IconData, String)? _notice() {
    final s = _s;
    if (_closed || _trouble != null) return null;
    if (_offline) return (Icons.wifi_off_rounded, 'النت مقطوع عندك… نحاول نرجعك');
    if (s == null || widget.host != null) return null;
    final host = s.player(s.hostId)!.name;
    if (s.hostAway) return (Icons.pause_circle_rounded, '$host طلع من اللعبة شوي… الوقت واقف');
    if (_hostSilent) return (Icons.hourglass_top_rounded, 'جوال $host ما يرد… ننتظره يرجع');
    return null;
  }

  /// The game is over, and this phone was in it.
  bool get _atTheEnd => !_closed && _trouble == null && _s?.phase == RoomPhase.finished && _s!.player(_viewAs) != null;

  Widget _topBar() {
    final s = _s, inIt = s?.player(_viewAs) != null, round = inIt && s!.phase != RoomPhase.lobby ? s.currentRound : null;
    return Row(
      children: [
        GameIconButton.back(context),
        const SizedBox(width: 10),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: round == null ? const ScreenTitle('العب عن بعد', art: GameArt.chat, size: 32) : ScreenTitle(round.label, art: round.art, size: 29),
          ),
        ),
        const SizedBox(width: 8),
        if (s != null && _isHost && (s.phase == RoomPhase.question || s.phase == RoomPhase.act)) ...[
          GameIconButton(icon: Icons.keyboard_double_arrow_left_rounded, tooltip: 'خلّص الحين', size: 42, onPressed: () => _next(s)),
          const SizedBox(width: 8),
        ],
        // In the lobby it is there in big letters.
        if (s != null && !(inIt && s.phase == RoomPhase.lobby)) RoomKey(s.code),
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
    if (_closed) return ('closed', RoomOutside(mood: HostMood.sad, line: 'الغرفة تسكّرت… صاحبها طلع 😢', onBack: back));
    if (_trouble case final t?) {
      return (
        'trouble',
        RoomOutside(
          mood: HostMood.puzzled,
          line: switch (t.why) {
            RoomTrouble.newerHost => 'صاحب الغرفة عنده نسخة أجدد. حدّث لعبتك وتعال! 😉',
            RoomTrouble.olderHost => 'صاحب الغرفة عنده نسخة قديمة. خلّه يحدّث اللعبة ويفتح غرفة ثانية 😉',
            RoomTrouble.garbled => 'هالغرفة فيها شي غلط 🤔 افتحوا غرفة جديدة',
          },
          onBack: back,
        ),
      );
    }
    if (s == null) return ('loading', const Center(child: Waiting()));
    if (s.player(_viewAs) == null) return _doorstep(s, back);
    final onNext = widget.host == null ? null : () => _next(s);
    final view = switch (s.phase) {
      RoomPhase.lobby => RoomLobby(
        s: s,
        isHost: _isHost,
        onStart: (plan) => widget.host!.start(plan),
        onBot: widget.bots && widget.host != null && s.players.length < OnlineNumbers.maxPlayers ? () => setState(_addBot) : null,
      ),
      RoomPhase.intro => RoomIntro(s: s, isHost: _isHost, onNext: onNext),
      RoomPhase.question => _question(s),
      RoomPhase.act => RoomAct(
        asking: Asking(s: s, done: false, onTimeUp: _timeUp),
        me: _viewAs,
        called: _called == s.prompt!.word,
        onGot: (id) => _call(s, s.prompt!.word, id),
      ),
      RoomPhase.reveal => RoomReveal(s: s, me: _viewAs, isHost: _isHost, cases: widget.cases, onNext: onNext),
      RoomPhase.scores => RoomScores(s: s, before: _pointsBefore, isHost: _isHost, onNext: onNext),
      RoomPhase.finished => RoomEnd(s: s, onBack: back, onAgain: _isHost ? widget.host!.again : null),
    };
    return ('${s.phase.name}-${s.stepKey}', view);
  }

  /// This phone is watching the room but not in it (yet).
  (String, Widget) _doorstep(RoomState s, VoidCallback back) {
    final host = s.player(s.hostId)!.name;
    if (s.phase != RoomPhase.lobby) {
      return ('late', RoomOutside(mood: HostMood.cheeky, line: 'بدأوا قبل توصل 😅 خلّك هنا، وأول ما يخلصون هاللعبة ندخّلك معهم', onBack: back));
    }
    if (s.players.length >= OnlineNumbers.maxPlayers) {
      return ('full', RoomOutside(mood: HostMood.shocked, line: 'الغرفة مليانة! 😅 أكثر شي ${OnlineNumbers.maxPlayers} لاعبين', onBack: back));
    }
    return (
      'door-${_asks > 0}',
      RoomOutside(
        mood: HostMood.happy,
        line: _asks == 0 ? 'ندقّ الباب… 🚪 لحظة وتدخل عند $host' : 'ما ردّ علينا… خلّ $host يفتح اللعبة على جواله، وتدخل على طول',
        waiting: true,
        onBack: back,
      ),
    );
  }

  Widget _question(RoomState s) {
    final p = s.prompt!, mine = _mine[_viewAs]?[s.stepKey];
    final asking = Asking(s: s, done: mine != null || s.answered.contains(_viewAs), onTimeUp: _timeUp);
    return switch (p.kind) {
      'choice' => RoomChoice(asking: asking, picked: mine as int?, onPick: _answer),
      'vote' => RoomVote(asking: asking, picked: mine as String?, onPick: _answer),
      _ => switch (widget.cases.where((c) => c.id == p.caseId).firstOrNull) {
        final file? => RoomCase(file: file, asking: asking, picked: mine as String?, onPick: _answer),
        // The host's app knows a case this one doesn't.
        null => RoomNoCase(asking: asking),
      },
    };
  }
}
