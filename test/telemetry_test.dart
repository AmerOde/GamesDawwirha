import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/telemetry.dart';
import 'package:majlis/core/telemetry_firebase.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/online/room_session.dart';
import 'package:majlis/online/room_state.dart';
import 'package:majlis/solo/rival.dart';
import 'package:majlis/solo/solo_game.dart';

import 'online_helpers.dart';

class Sink implements TelemetrySink {
  final events = <(String, Map<String, Object>)>[];
  final errors = <(Object, bool, String?)>[];
  bool broken = false;

  Iterable<String> get names => events.map((e) => e.$1);
  Map<String, Object> last(String name) => events.lastWhere((e) => e.$1 == name).$2;

  @override
  void event(String name, Map<String, Object> params) => broken ? throw StateError('no network') : events.add((name, params));

  @override
  void error(Object error, StackTrace? stack, {required bool fatal, String? where}) =>
      broken ? throw StateError('no network') : errors.add((error, fatal, where));
}

void main() {
  late Sink sink;
  setUp(() => sink = Sink());
  tearDown(Telemetry.unplug);

  /// Names no question or setting has, to look for in what is sent.
  const people = ['زعبوطي', 'Zzyzx', 'كركوبة'];
  final roster = [for (final (i, n) in people.indexed) Player(id: i, name: n, emoji: '🦩', color: Colors.red)];

  /// Google's rules for names and values, and ours: nothing about who plays.
  void expectClean() {
    expect(sink.events, isNotEmpty);
    for (final (name, params) in sink.events) {
      for (final n in [name, ...params.keys]) {
        expect(n, matches(RegExp(r'^[a-z][a-z0-9_]{0,39}$')));
        expect(n, isNot(matches(RegExp('^(firebase|google|ga)_'))));
      }
      for (final v in FirebaseTelemetry.values(params)?.values ?? <Object>[]) {
        expect(v, anyOf(isA<num>(), isA<String>()));
        expect('$v'.length, lessThan(100));
        for (final secret in [...people, '🦩', '1234']) {
          expect('$v', isNot(contains(secret)), reason: name);
        }
      }
    }
  }

  test('a party is counted from start to end, without a word about who plays', () {
    Telemetry.plug(sink);
    fakeAsync((async) {
      final box = ProviderContainer();
      final c = box.read(gameProvider.notifier);
      c.start(
        roster: roster,
        settings: const GameSettings(length: GameLength.short, wheel: false, duels: false, bets: true),
        teams: const {},
        bank: bank,
      );
      while (box.read(gameProvider)!.phase != GamePhase.finished) {
        async.elapse(const Duration(minutes: 1));
        switch (box.read(gameProvider)!.phase) {
          case GamePhase.roundIntro:
            c.beginRound();
          case GamePhase.passPhone:
            c.beginTurn();
          case GamePhase.turn:
            c.endTurn();
          case GamePhase.playing:
            c.finishRound();
          case GamePhase.bet:
            c.placeBets({for (final p in roster) p.id: Bet(player: roster.first.id, amount: 100)});
          case GamePhase.betReveal:
            c.settleBets();
          default:
            c.afterScores();
        }
      }
      final rounds = box.read(gameProvider)!.roundCount;
      expect(sink.last('party_start'), {'players': 3, 'mode': 'solo', 'length': 'short', 'pack': 'base', 'rounds': rounds});
      expect(sink.events.where((e) => e.$1 == 'round_start').map((e) => e.$2['number']), [for (var i = 1; i <= rounds; i++) i]);
      expect(sink.last('party_finish'), {'players': 3, 'rounds': rounds, 'minutes': greaterThan(3)});
      c.quit();
      expect(sink.names, isNot(contains('party_quit')), reason: 'leaving after the end is no walk-out');
      box.dispose();
    });
    expectClean();
  });

  test('walking out says where', () {
    Telemetry.plug(sink);
    final box = ProviderContainer();
    addTearDown(box.dispose);
    final c = box.read(gameProvider.notifier)..start(roster: roster, settings: const GameSettings(), teams: const {}, bank: bank);
    c
      ..beginRound()
      ..quit();
    final s = sink.last('party_quit');
    expect(s['number'], 1);
    expect(RoundType.values.map((r) => r.name), contains(s['round']));
    expect(['passPhone', 'playing'], contains(s['at']));
    expectClean();
  });

  test('an evening against سلّوم is counted from start to end as well', () {
    Telemetry.plug(sink);
    fakeAsync((async) {
      final box = ProviderContainer(), c = box.read(soloProvider.notifier);
      void start() => c.start(me: roster.first, form: RivalForm.calm, length: SoloLength.short, bank: bank);
      start();
      final rounds = box.read(soloProvider)!.plan;
      while (box.read(soloProvider)!.phase != SoloPhase.finished) {
        async.elapse(const Duration(minutes: 1));
        switch (box.read(soloProvider)!.phase) {
          case SoloPhase.intro:
            c.beginRound();
          case SoloPhase.playing:
            c
              ..score(mine: 100)
              ..finishRound();
          case SoloPhase.board:
            c.afterBoard();
          case SoloPhase.luck:
            c
              ..settle(Luck.nothing)
              ..afterLuck();
          default:
            c.stake(100);
        }
      }
      expect(sink.last('solo_start'), {'form': 'calm', 'pack': 'base', 'rounds': rounds.length});
      expect(sink.events.where((e) => e.$1 == 'round_start').map((e) => (e.$2['round'], e.$2['number'])), [
        for (final (i, r) in rounds.indexed) ('solo_${r.name}', i + 1),
      ]);
      expect(sink.last('solo_finish'), {'form': 'calm', 'rounds': rounds.length, 'won': 1, 'minutes': greaterThan(3)});
      c.quit();
      expect(sink.names, isNot(contains('solo_quit')), reason: 'leaving after the end is no walk-out');
      start();
      c
        ..beginRound()
        ..quit();
      expect(sink.last('solo_quit'), {'round': isIn(SoloRound.values.map((r) => r.name)), 'number': 1, 'at': 'playing', 'minutes': 0});
      box.dispose();
    });
    expectClean();
  });

  test('a room is counted when it opens, starts and ends', () async {
    Telemetry.plug(sink);
    var now = 0;
    final rooms = TestRooms();
    final h = await RoomHost.open(
      rooms,
      RoomPlayer(id: 'h', name: people[0], emoji: '🦩'),
      content(),
      clock: () => now,
      tick: const Duration(hours: 1),
    );
    for (final (i, n) in people.skip(1).indexed) {
      await rooms.send(h.code, 'p$i', {'type': 'join', 'name': n, 'emoji': '🦩'});
    }
    await pumpEventQueue();
    expect(sink.names, ['room_open']);
    await h.start([OnlineRound.trivia]);
    for (var i = 0; i < 200 && h.engine.state.phase != RoomPhase.finished; i++) {
      now += 60000;
      await h.next();
    }
    expect(sink.names, ['room_open', 'room_start', 'room_finish']);
    expect(sink.last('room_finish'), {'players': 3, 'rounds': 1});
    expectClean();
    await h.close();
  });

  test('yes and no go as numbers', () {
    expect(FirebaseTelemetry.values({'won': true, 'late': false, 'clues': 3, 'pack': 'base'}), {'won': 1, 'late': 0, 'clues': 3, 'pack': 'base'});
    expect(FirebaseTelemetry.values({}), isNull);
  });

  test('errors from before the reports were ready are not lost', () {
    Telemetry.error(StateError('early'), null, where: 'start');
    Telemetry.event('too_early');
    Telemetry.plug(sink);
    final (e, fatal, where) = sink.errors.single;
    expect(e, isA<StateError>());
    expect((fatal, where), (false, 'start'));
    expect(sink.events, isEmpty);
  });

  test('a damaged save is reported without what was in it', () {
    Telemetry.plug(sink);
    try {
      int.parse(people.first);
    } catch (e, st) {
      Telemetry.error(e, st);
    }
    expect('${sink.errors.single.$1}', isNot(contains(people.first)));
  });

  test('when reporting breaks, the game goes on', () {
    Telemetry.plug(sink..broken = true);
    Telemetry.event('x');
    Telemetry.error(StateError('x'), null);
  });

  test('random parties always add up: every start ends in a finish or a walk-out', () {
    Telemetry.plug(sink);
    final rnd = Random(5);
    final box = ProviderContainer();
    addTearDown(box.dispose);
    final c = box.read(gameProvider.notifier);
    for (var n = 0; n < 30; n++) {
      c.start(
        roster: roster,
        settings: const GameSettings(length: GameLength.short, wheel: false, duels: false, bets: false),
        teams: const {},
        bank: bank,
      );
      final steps = rnd.nextInt(60);
      for (var i = 0; i < steps && box.read(gameProvider)!.phase != GamePhase.finished; i++) {
        switch (box.read(gameProvider)!.phase) {
          case GamePhase.roundIntro:
            c.beginRound();
          case GamePhase.passPhone:
            c.beginTurn();
          case GamePhase.turn:
            c.endTurn();
          case GamePhase.playing:
            c.finishRound();
          default:
            c.afterScores();
        }
      }
      c.quit();
    }
    int count(String e) => sink.names.where((n) => n == e).length;
    expect(count('party_start'), 30);
    expect(count('party_finish') + count('party_quit'), 30);
    expect(count('party_finish'), greaterThan(0));
    expect(count('party_quit'), greaterThan(0));
  });
}
