import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/online/room_engine.dart';
import 'package:majlis/online/room_state.dart';

import 'frozen_bank.dart';
import 'recording.dart';

/// Whole online games on the host's engine, with two to ten phones that answer,
/// stay silent, walk out, come back, and send nonsense.

String _tell(RoomState s) {
  final p = s.prompt;
  return [
    '${s.phase.name} ${s.stepKey}/${s.steps}',
    if (p != null)
      '${p.kind} ${[if (p.text.isNotEmpty) p.text, if (p.label.isNotEmpty) '(${p.label})', if (p.options.isNotEmpty) '${p.options.join(' | ')} = ${p.answer}', if (p.actor != null) 'actor=${p.actor} word=${p.word} guessed=${p.guessed}', if (p.caseId.isNotEmpty) p.caseId].join(' ')} ${s.seconds}s',
    if (s.answered.isNotEmpty) 'answered ${s.answered.join(' ')}',
    if (s.picks.isNotEmpty) 'picks ${s.picks}',
    if (s.gains.isNotEmpty) 'gains ${s.gains}',
    if (s.away.isNotEmpty) 'away ${s.away.join(' ')}',
    if (s.hostAway) 'host away',
    s.players.map((x) => '${x.id}:${x.score}').join(' '),
  ].join(' | ');
}

/// One online evening: [games] games in a row in the same room.
Recording _play(String name, {required int players, required List<OnlineRound> plan, required int luck, int games = 1, bool wild = false}) {
  final log = Recording(name);
  final e = RoomEngine(
    code: '4821',
    host: const RoomPlayer(id: 'h', name: 'Host', emoji: '🌸'),
    content: RoomContent(
      bank: frozenBank(small: luck % 5 == 4),
      cases: frozenCases,
      rnd: Random(luck),
    ),
    rnd: Random(luck + 1),
  );
  final choice = Random(luck * 17 + 3);
  var now = 1000;
  var wire = '';
  // Each new state as the phones would get it; the answer stays on the host's.
  void look(String why) {
    final json = jsonEncode(e.state.toJson(left: e.left(now)));
    if (json == wire) return;
    wire = json;
    log.add('$now $why -> ${_tell(e.state)}');
  }

  void say(String from, Map<String, dynamic> msg) {
    e.receive(from, msg, now);
    look('$from ${msg['type']}');
  }

  final names = ['Sara', '  two   words ', 'a\nb', '', 'averyveryverylongname', '\u202Eflip', 'لاعب', '1', 'Z'];
  final looks = ['🦅', '😎', 'ab', '🐪', '', '⭐', '👨‍👩‍👧', '🔥', '🎮'];
  final guests = [for (var i = 1; i < players; i++) 'p$i'];
  for (final (i, g) in guests.indexed) {
    say(g, {'type': 'join', 'name': names[i], 'emoji': looks[i]});
  }
  log.add('room ${e.state.players.map((p) => '${p.id}="${p.name}"${p.emoji}/${p.color}').join(' ')}');

  for (var game = 0; game < games; game++) {
    e.start(plan);
    look('start');
    var steps = 0;
    while (e.state.phase != RoomPhase.finished) {
      expect(steps++, lessThan(3000), reason: 'the game ends');
      now += 100 + choice.nextInt(1900);
      final s = e.state;
      // Everyone but the host may vanish, come back, or send what makes no sense.
      if (wild && choice.nextInt(12) == 0) {
        final who = guests[choice.nextInt(guests.length)];
        switch (choice.nextInt(5)) {
          case 0:
            say(who, {'type': 'leave'});
          case 1:
            say(who, {'type': 'join', 'name': 'Back', 'emoji': '🌙'});
          case 2:
            say(who, {'type': 'here'});
          case 3:
            say('stranger', {'type': 'answer', 'step': s.stepKey, 'value': 0});
          default:
            e.pause(now);
            look('pause');
            now += 4000;
            e.resume(now);
            look('resume');
        }
        continue;
      }
      switch (s.phase) {
        case RoomPhase.question:
          final silent = [
            for (final p in s.players)
              if (!s.answered.contains(p.id) && !s.away.contains(p.id)) p.id,
          ];
          if (silent.isEmpty || choice.nextInt(6) == 0) {
            now += 5000;
            e.tick(now);
            look('tick');
            break;
          }
          final who = silent[choice.nextInt(silent.length)];
          final p = s.prompt!;
          say(who, {
            'type': 'answer',
            'step': choice.nextInt(10) == 0 ? 'old' : s.stepKey,
            'value': switch (p.kind) {
              'choice' => choice.nextInt(3) == 0 ? p.answer : choice.nextInt(5),
              'vote' => s.players[choice.nextInt(s.players.length)].id,
              _ => 's${choice.nextInt(5)}',
            },
          });
        case RoomPhase.act:
          if (choice.nextInt(7) == 0) {
            now += 30000;
            e.tick(now);
            look('tick');
            break;
          }
          final p = s.prompt!;
          final got = choice.nextInt(3) == 0 ? null : s.players[choice.nextInt(s.players.length)].id;
          say(choice.nextInt(8) == 0 ? 'h' : p.actor!, {'type': 'act', 'step': s.stepKey, 'value': p.word, 'got': got});
        case RoomPhase.intro || RoomPhase.reveal || RoomPhase.scores:
          e.next(now);
          look('next');
        case RoomPhase.lobby || RoomPhase.finished:
          break;
      }
    }
    if (game + 1 < games) {
      e.again();
      look('again');
    }
  }
  log.add('end ${e.state.standings.map((p) => '${p.id}=${p.score}').join(' ')}');
  return log;
}

void main() {
  const all = OnlineRound.values;
  test('online games deal and score as they did', () {
    final r = Random(77);
    matchSaved(
      'rooms',
      [
        _play('two', players: 2, plan: all, luck: 1),
        _play('four-wild', players: 4, plan: all, luck: 2, wild: true),
        _play('ten', players: 10, plan: const [OnlineRound.act, OnlineRound.who], luck: 3),
        for (var i = 0; i < 90; i++)
          _play(
            'r${'$i'.padLeft(2, '0')}-${2 + i % 9}',
            players: 2 + i % 9,
            plan: i % 4 == 0 ? all : ([...all]..shuffle(r)).take(1 + r.nextInt(5)).toList(),
            luck: 100 + i,
            games: i % 5 == 0 ? 2 : 1,
            wild: i.isOdd,
          ),
      ],
      whole: {'two', 'four-wild'},
    );
  });
}
