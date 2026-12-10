import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cases/case_file.dart';
import 'room_backend.dart';
import 'room_engine.dart';
import 'room_state.dart';

int _now() => DateTime.now().millisecondsSinceEpoch;

/// Runs a room on the host's phone: reads the inbox, feeds the engine,
/// checks the clock and publishes every change.
class RoomHost {
  RoomHost._(this.backend, this.engine, this._clock);

  final RoomBackend backend;
  final RoomEngine engine;
  final int Function() _clock;
  StreamSubscription<RoomMessage>? _inbox;
  Timer? _ticker;
  int _published = -1;

  String get code => engine.state.code;

  static Future<RoomHost> open(
    RoomBackend backend,
    RoomPlayer host,
    RoomContent content, {
    int Function() clock = _now,
    Duration tick = const Duration(milliseconds: 250),
  }) async {
    final code = await backend.create(RoomState(code: '', hostId: host.id, players: [host]).toJson());
    final h = RoomHost._(backend, RoomEngine(code: code, host: host, content: content), clock);
    await h._publish();
    h._inbox = backend.inbox(code).listen((m) {
      h.engine.receive(m.from, m.body, h._clock());
      h._publish();
    });
    h._ticker = Timer.periodic(tick, (_) {
      h.engine.tick(h._clock());
      h._publish();
    });
    return h;
  }

  Future<void> _publish() async {
    final s = engine.state;
    if (s.version == _published) return;
    _published = s.version;
    await backend.publish(code, s.toJson());
  }

  Future<void> start(List<OnlineRound> plan) {
    engine.start(plan);
    return _publish();
  }

  Future<void> next() {
    engine.next(_clock());
    return _publish();
  }

  Future<void> close() async {
    _ticker?.cancel();
    unawaited(_inbox?.cancel() ?? Future<void>.value());
    await backend.close(code);
  }
}

/// One phone in a room: what it sees and what it sends.
class RoomClient {
  RoomClient(this.backend, this.code, this.id);
  final RoomBackend backend;
  final String code;
  final String id;

  Stream<RoomState?> get states => backend.watch(code).map((j) => j == null ? null : RoomState.fromJson(j));

  Future<void> join(String name, String emoji) => backend.send(code, id, {'type': 'join', 'name': name, 'emoji': emoji});
  Future<void> leave() => backend.send(code, id, {'type': 'leave'});
  Future<void> answer(String step, Object value) => backend.send(code, id, {'type': 'answer', 'step': step, 'value': value});

  /// The actor's call: [got] guessed the word, or null to skip it.
  Future<void> act(String step, String? got) => backend.send(code, id, {'type': 'act', 'step': step, 'got': got});
}

/// A pretend player for trying rooms out on one phone (dev builds only).
/// Answers after a short wait; right more often than not.
class RoomBot {
  RoomBot(this.client, this.cases, {Random? rnd, this.speed = 1}) : _rnd = rnd ?? Random();
  final RoomClient client;
  final List<CaseFile> cases;
  final Random _rnd;

  /// Scales every wait: 0 answers at once (tests).
  final double speed;
  StreamSubscription<RoomState?>? _sub;
  String _handled = '';
  Timer? _actTimer;

  void run() {
    _sub = client.states.listen((s) {
      if (s == null) return stop();
      if (s.phase == RoomPhase.question && _handled != s.stepKey) {
        _handled = s.stepKey;
        _later(1000 + _rnd.nextInt(5000), () => _answer(s));
      }
      if (s.phase == RoomPhase.act && s.prompt?.actor == client.id && _actTimer == null) {
        _actTimer = Timer.periodic(Duration(milliseconds: max(1, (5000 * speed).round())), (_) {
          final others = s.players.where((p) => p.id != client.id).toList();
          client.act(s.stepKey, _rnd.nextInt(3) == 0 ? null : others[_rnd.nextInt(others.length)].id);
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
      'choice' => _rnd.nextInt(10) < 6 ? p.answer : _rnd.nextInt(p.options.length),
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

/// For now rooms live inside the app; Firestore comes later.
final roomBackendProvider = Provider<RoomBackend>((ref) => MemoryRoomBackend());
