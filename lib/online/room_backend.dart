import 'dart:async';
import 'dart:math';

/// Where rooms live. The host publishes the room's state; every phone
/// watches it, and sends messages that only the host reads.
///
/// [MemoryRoomBackend] keeps rooms inside this app: for tests and the
/// prototype. A Firestore backend will implement the same calls: a room
/// document `rooms/{code}` and an `inbox` collection under it.
abstract class RoomBackend {
  /// Creates a room with a fresh code and returns the code.
  Future<String> create(Map<String, dynamic> state);

  Future<bool> exists(String code);

  /// The host replaces the room's state.
  Future<void> publish(String code, Map<String, dynamic> state);

  /// The room's state as it changes; null once the room is closed.
  Stream<Map<String, dynamic>?> watch(String code);

  /// A message to the host.
  Future<void> send(String code, String from, Map<String, dynamic> msg);

  /// The host's inbox: messages in the order they arrived.
  Stream<RoomMessage> inbox(String code);

  Future<void> close(String code);
}

class RoomMessage {
  const RoomMessage(this.from, this.body);
  final String from;
  final Map<String, dynamic> body;
}

/// Room codes: 4 digits, easy to read out over a call.
String newRoomCode(Random rnd) => (1000 + rnd.nextInt(9000)).toString();

class MemoryRoomBackend implements RoomBackend {
  MemoryRoomBackend({Random? rnd}) : _rnd = rnd ?? Random();
  final Random _rnd;
  final _rooms = <String, _Room>{};

  @override
  Future<String> create(Map<String, dynamic> state) async {
    String code;
    do {
      code = newRoomCode(_rnd);
    } while (_rooms.containsKey(code));
    _rooms[code] = _Room(Map.of(state)..['code'] = code);
    return code;
  }

  @override
  Future<bool> exists(String code) async => _rooms.containsKey(code);

  @override
  Future<void> publish(String code, Map<String, dynamic> state) async {
    final r = _rooms[code];
    if (r == null) return;
    r.state = state;
    r.states.add(state);
  }

  @override
  Stream<Map<String, dynamic>?> watch(String code) async* {
    final r = _rooms[code];
    if (r == null) {
      yield null;
      return;
    }
    yield r.state;
    yield* r.states.stream;
  }

  @override
  Future<void> send(String code, String from, Map<String, dynamic> msg) async {
    final r = _rooms[code];
    if (r == null) return;
    r.inbox.add(RoomMessage(from, msg));
  }

  @override
  Stream<RoomMessage> inbox(String code) {
    final r = _rooms[code];
    if (r == null) return const Stream.empty();
    return r.inbox.stream;
  }

  @override
  Future<void> close(String code) async {
    final r = _rooms.remove(code);
    if (r == null) return;
    r.states.add(null);
    unawaited(r.states.close());
    unawaited(r.inbox.close());
  }
}

class _Room {
  _Room(this.state);
  Map<String, dynamic>? state;
  final states = StreamController<Map<String, dynamic>?>.broadcast();
  // Not broadcast: messages wait here until the host listens. Only the
  // host ever reads the inbox.
  final inbox = StreamController<RoomMessage>();
}
