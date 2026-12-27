import 'dart:async';
import 'dart:math';

import '../cases/case_file.dart';
import '../core/telemetry.dart';
import 'room_backend.dart';
import 'room_engine.dart';
import 'room_state.dart';

int _now() => DateTime.now().millisecondsSinceEpoch;

/// Runs a room on the host's phone: reads the inbox, feeds the engine,
/// checks the clock and publishes every change.
///
/// Every published update is read by every phone in the room, and reads are
/// what an online game costs. So "one more answered" waits [answeredEvery]
/// for company, changes made while an update is on its way go out together,
/// and the host's own phone ([seat]) never goes through the network at all.
class RoomHost {
  RoomHost._(this.backend, this.engine, this._clock);

  final RoomBackend backend;
  final RoomEngine engine;
  final int Function() _clock;
  StreamSubscription<RoomMessage>? _inbox;
  StreamSubscription<bool>? _reach;
  Timer? _ticker;
  Timer? _relisten;
  bool _closed = false;

  /// What keeps this phone from running the game: the app is not in front,
  /// or there is no connection.
  bool _away = false;
  bool _offline = false;
  Timer? _offlineSoon;

  /// A dropped connection this short stops nothing.
  static const _blip = Duration(seconds: 3);

  /// How long an update that only says who answered may wait for the next.
  static const answeredEvery = Duration(milliseconds: 2500);

  /// An update that got no reply for this long no longer holds up the next.
  static const _stuckAfter = 8000;

  final _views = StreamController<RoomState>.broadcast();
  int _shown = -1;

  /// What the other phones have, and what is on its way to them.
  RoomState? _sent;
  Future<void>? _sending;
  int _sendingVersion = -1;
  int _sendingSince = 0;
  int? _waitingSince;
  int _fails = 0;
  int _retryAt = 0;

  String get code => engine.state.code;

  /// The host's own place in the room.
  late final RoomClient seat = _HostSeat(this);

  static Future<RoomHost> open(
    RoomBackend backend,
    RoomPlayer host,
    RoomContent content, {
    int Function() clock = _now,
    Duration tick = const Duration(milliseconds: 250),
  }) async {
    final code = await backend.create(RoomState(code: '', hostId: host.id, players: [host]).toJson());
    final h = RoomHost._(backend, RoomEngine(code: code, host: host, content: content), clock);
    // The room was created with this very state: nothing to publish yet.
    h
      .._sent = h.engine.state
      .._shown = h.engine.state.version
      .._listen()
      .._ticker = Timer.periodic(tick, (_) => h._do(() => h.engine.tick(clock())));
    Telemetry.event('room_open');
    return h;
  }

  /// The room as this phone shows it: straight from the engine.
  Stream<RoomState> get states => Stream.multi((c) {
    c.add(engine.state);
    final sub = _views.stream.listen(c.add, onDone: c.close);
    c.onCancel = sub.cancel;
  });

  void _listen() {
    if (_closed) return;
    _inbox = backend
        .inbox(code)
        .listen(
          (m) => _do(() => engine.receive(m.from, m.body, _clock())),
          onError: (Object e, StackTrace st) {
            // The inbox listener is gone (lost access, a server hiccup).
            // Without it no answer arrives, so open a new one.
            Telemetry.error(e, st, where: 'room inbox');
            _inbox?.cancel();
            _reach?.cancel();
            _relisten = Timer(const Duration(seconds: 2), _listen);
          },
        );
    // Answers can't get here without a connection: stop the clock till it's
    // back, or everyone would lose a question they did answer.
    _reach = backend.reachable(code).listen((ok) {
      _offlineSoon?.cancel();
      if (ok) {
        _offline = false;
        _hold();
      } else {
        _offlineSoon = Timer(_blip, () {
          _offline = true;
          _hold();
        });
      }
    }, onError: (_) {});
  }

  Future<void> _hold() => _do(() => _away || _offline ? engine.pause(_clock()) : engine.resume(_clock()));

  /// One step of the game. An odd message or a bug in one step must not
  /// stop the room for everyone.
  Future<void> _do(void Function() step) {
    if (_closed) return Future.value();
    final before = engine.state.phase;
    try {
      step();
    } catch (e, st) {
      Telemetry.error(e, st, where: 'room step');
    }
    final s = engine.state;
    if (before == RoomPhase.lobby && s.phase != RoomPhase.lobby) _count('room_start', s);
    if (before != RoomPhase.finished && s.phase == RoomPhase.finished) _count('room_finish', s);
    if (s.version != _shown) {
      _shown = s.version;
      _views.add(s);
    }
    return _publish();
  }

  void _count(String event, RoomState s) => Telemetry.event(event, {'players': s.players.length, 'rounds': s.plan.length});

  /// Sends the latest state when there is news, one update at a time.
  /// Completes when the phones have what the engine has now, as far as this
  /// call can tell; the ticker comes back for anything that has to wait.
  Future<void> _publish() {
    final s = engine.state, sent = _sent, now = _clock();
    if (_closed || s.version == sent?.version) return Future.value();
    if (_sending != null && (_sendingVersion == s.version || now - _sendingSince < _stuckAfter)) return _sending!;
    if (now < _retryAt) return Future.value();
    if (sent != null && s.onlyAnsweredSince(sent) && now - (_waitingSince ??= now) < answeredEvery.inMilliseconds) return Future.value();
    _waitingSince = null;
    _sendingSince = now;
    _sendingVersion = s.version;
    late final Future<void> job;
    job = () async {
      await null; // so that [job] is set before anything can finish or fail
      try {
        await backend.publish(code, s.toJson(left: engine.left(now)));
        _sent = s;
        _fails = 0;
      } catch (e, st) {
        if (_closed) return;
        if (_fails++ == 0) Telemetry.error(e, st, where: 'room publish');
        // Try again in 1, 2, 4… seconds, at most 15.
        _retryAt = _clock() + min(15000, 1000 << min(_fails - 1, 4));
      } finally {
        if (identical(_sending, job)) _sending = null;
      }
      // Whatever changed meanwhile goes out now, as one.
      if (_fails == 0) await _publish();
    }();
    return _sending = job;
  }

  Future<void> start(List<OnlineRound> plan) => _do(() => engine.start(plan));
  Future<void> next() => _do(() => engine.next(_clock()));
  Future<void> again() => _do(engine.again);

  /// The host's phone left the app, or came back.
  Future<void> setAway(bool away) {
    _away = away;
    return _hold();
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _ticker?.cancel();
    _relisten?.cancel();
    _offlineSoon?.cancel();
    unawaited(_inbox?.cancel());
    unawaited(_reach?.cancel());
    unawaited(_views.close());
    try {
      await backend.close(code);
    } catch (e, st) {
      Telemetry.error(e, st, where: 'room close');
    }
  }
}

/// One phone in a room: what it sees and what it sends.
class RoomClient {
  RoomClient(this.backend, this.code, this.id);
  final RoomBackend backend;
  final String code;
  final String id;

  /// The room as it changes; null once it is closed. A state this app can't
  /// read comes as a [RoomUnreadable] error.
  Stream<RoomState?> get states => backend.watch(code).map((j) => j == null ? null : RoomState.fromJson(j));

  /// Whether this phone hears from the room: false while it is offline.
  Stream<bool> get reachable => backend.reachable(code);

  Future<void> send(Map<String, dynamic> msg) => backend.send(code, id, msg);

  Future<void> join(String name, String emoji) => send({'type': 'join', 'name': name, 'emoji': emoji});
  Future<void> leave() => send({'type': 'leave'});
  Future<void> answer(String step, Object value) => send({'type': 'answer', 'step': step, 'value': value});

  /// No answer, but this phone is still in the game.
  Future<void> here() => send({'type': 'here'});

  /// The actor's call: [got] guessed [word], or null to skip it.
  Future<void> act(String step, String word, String? got) => send({'type': 'act', 'step': step, 'value': word, 'got': got});
}

/// The host's phone as a player: no network between it and the engine.
class _HostSeat extends RoomClient {
  _HostSeat(this._host) : super(_host.backend, _host.code, _host.engine.state.hostId);
  final RoomHost _host;

  @override
  Stream<RoomState?> get states => _host.states;

  @override
  Future<void> send(Map<String, dynamic> msg) => _host._do(() => _host.engine.receive(id, msg, _host._clock()));
}

/// A pretend player for trying rooms out on one phone (dev builds only).
/// Answers after a short wait; right more often than not when it is told the
/// right answer ([rightAnswer]), which the room itself keeps to the host.
class RoomBot {
  RoomBot(this.client, this.cases, {Random? rnd, this.speed = 1, this.rightAnswer}) : _rnd = rnd ?? Random();
  final RoomClient client;
  final List<CaseFile> cases;
  final int? Function()? rightAnswer;
  final Random _rnd;

  /// Scales every wait: 0 answers at once (tests).
  final double speed;
  StreamSubscription<RoomState?>? _sub;
  late RoomState _s;
  String _handled = '';
  Timer? _actTimer;

  void run() {
    _sub = client.states.listen((s) {
      if (s == null) return stop();
      _s = s;
      if (s.phase == RoomPhase.question && _handled != s.stepKey) {
        _handled = s.stepKey;
        _later(1000 + _rnd.nextInt(5000), () => _answer(s));
      }
      if (s.phase == RoomPhase.act && s.prompt?.actor == client.id && _actTimer == null) {
        _actTimer = Timer.periodic(Duration(milliseconds: max(1, (5000 * speed).round())), (_) {
          final others = _s.players.where((p) => p.id != client.id).toList();
          client.act(_s.stepKey, _s.prompt!.word, _rnd.nextInt(3) == 0 ? null : others[_rnd.nextInt(others.length)].id);
        });
      }
      if (s.phase != RoomPhase.act) {
        _actTimer?.cancel();
        _actTimer = null;
      }
    });
  }

  void _later(int ms, void Function() f) => Timer(Duration(milliseconds: (ms * speed).round()), f);

  void _answer(RoomState s) {
    final p = s.prompt!;
    final Object value = switch (p.kind) {
      'choice' => _rnd.nextInt(10) < 6 ? rightAnswer?.call() ?? _rnd.nextInt(p.options.length) : _rnd.nextInt(p.options.length),
      'vote' => s.players[_rnd.nextInt(s.players.length)].id,
      _ => () {
        final c = cases.firstWhere((c) => c.id == p.caseId);
        return _rnd.nextBool() ? c.culprit : c.suspects[_rnd.nextInt(c.suspects.length)].id;
      }(),
    };
    client.answer(s.stepKey, value);
  }

  void stop() {
    _sub?.cancel();
    _actTimer?.cancel();
  }
}

/// Bots and "view as" in the room screen. Off in store builds.
const onlineDev = bool.fromEnvironment('ONLINE_DEV');
