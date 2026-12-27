import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:majlis/cases/case_file.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/online/room_backend.dart';
import 'package:majlis/online/room_engine.dart';
import 'package:majlis/online/room_state.dart';

List<T> load<T>(String file, T Function(Map<String, dynamic>, ContentPack) parse) {
  final raw = jsonDecode(File('assets/content/$file').readAsStringSync()) as Map<String, dynamic>;
  return [for (final j in (raw['items'] as List).cast<Map<String, dynamic>>()) parse(j, ContentPack.base)];
}

final cases = () {
  final raw = jsonDecode(File('assets/content/cases_base.json').readAsStringSync()) as Map<String, dynamic>;
  return [for (final j in (raw['items'] as List).cast<Map<String, dynamic>>()) CaseFile.fromJson(j)];
}();

final bank = QuestionBank(
  trivia: load('trivia_base.json', TriviaItem.fromJson),
  who: load('who_base.json', WhoItem.fromJson),
  words: load('act_base.json', ActWord.fromJson),
  proverbs: load('proverbs_base.json', ProverbItem.fromJson),
);

RoomContent content([int seed = 1]) => RoomContent(bank: bank, cases: cases, rnd: Random(seed));

const host = RoomPlayer(id: 'h', name: 'سارة', emoji: '🌸');

/// A room with the host and p1, p2…
RoomEngine room({int players = 3}) {
  final e = RoomEngine(code: '1234', host: host, content: content(), rnd: Random(2));
  for (var i = 1; i < players; i++) {
    e.join('p$i', 'لاعب $i', '😎');
  }
  return e;
}

/// What a phone would get: through JSON, as over the network.
Map<String, dynamic> wire(RoomState s, {int? left}) => jsonDecode(jsonEncode(s.toJson(left: left))) as Map<String, dynamic>;

/// Rooms in memory that count what a game costs, and break on request.
class TestRooms extends MemoryRoomBackend {
  TestRooms() : super(rnd: Random(3));

  final published = <Map<String, dynamic>>[];
  final sent = <RoomMessage>[];

  /// How long an update takes to get through.
  Duration delay = Duration.zero;

  /// While true, sending and publishing fail.
  bool failing = false;

  int inboxes = 0;
  StreamController<RoomMessage>? brokenInbox;
  final _line = StreamController<bool>.broadcast();

  void online(bool yes) => _line.add(yes);

  @override
  Future<void> publish(String code, Map<String, dynamic> state) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (failing) throw StateError('no connection');
    published.add(state);
    await super.publish(code, jsonDecode(jsonEncode(state)) as Map<String, dynamic>);
  }

  @override
  Future<void> send(String code, String from, Map<String, dynamic> msg) async {
    if (failing) throw StateError('no connection');
    sent.add(RoomMessage(from, msg));
    await super.send(code, from, msg);
  }

  /// Breaks the first inbox listener when [brokenInbox] is set.
  @override
  Stream<RoomMessage> inbox(String code) => inboxes++ == 0 && brokenInbox != null ? brokenInbox!.stream : super.inbox(code);

  @override
  Stream<bool> reachable(String code) => _line.stream;
}
