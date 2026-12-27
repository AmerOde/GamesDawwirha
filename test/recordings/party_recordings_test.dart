import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/content/seen_store.dart';
import 'package:majlis/core/telemetry.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/game/titles.dart';

import 'frozen_bank.dart';
import 'recording.dart';

/// Whole parties on one phone, from one player to ten, dealt with the same luck
/// and played by the same script as when they were saved.

/// What the game counts, written down with the rest.
class _Events implements TelemetrySink {
  _Events(this.to);
  final Recording to;

  @override
  void error(Object error, StackTrace? stack, {required bool fatal, String? where}) => to.add('ERROR $error at $where');

  @override
  void event(String name, Map<String, Object> params) => to.add('event $name ${params.entries.map((e) => '${e.key}=${e.value}').join(' ')}');
}

/// One group of friends: how they play, and what happens to them.
class _Group {
  _Group(
    this.name, {
    required this.players,
    this.settings = const GameSettings(),
    required this.luck,
    QuestionBank? bank,
    this.seen,
    this.lopsided = false,
    this.quitsAfter,
  }) : bank = bank ?? _usual;

  final String name;
  final int players;
  final GameSettings settings;

  /// The seed of the game's own luck; the group's choices have another.
  final int luck;
  final QuestionBank bank;
  final SeenStore? seen;

  /// Teams of very different sizes, as when people move themselves over.
  final bool lopsided;

  /// Leaves in the middle, after so many steps.
  final int? quitsAfter;

  late final roster = [for (var i = 0; i < players; i++) Player(id: i + 1, name: 'P${i + 1}', emoji: playerEmojis[i], color: playerColors[i])];

  Map<int, Team> get teams =>
      lopsided ? {for (final p in roster) p.id: p.id == 2 ? Team.tea : Team.coffee} : GameController.splitTeams(roster, Random(luck + 7));

  Recording play() {
    final log = Recording(name);
    Telemetry.plug(_Events(log));
    final box = ProviderContainer(overrides: [gameProvider.overrideWith(() => GameController(random: Random(luck)))]);
    final game = box.read(gameProvider.notifier);
    final choice = Random(luck * 31 + 5);
    GameState state() => box.read(gameProvider)!;

    game.start(roster: roster, settings: settings, teams: teams, bank: bank, seen: seen);
    final fit = state().settings;
    log
      ..add('plays ${fit.rounds.map((r) => r.name).join(' ')} | ${fit.mode.name} wheel=${fit.wheel} duels=${fit.duels} bets=${fit.bets}')
      ..add('plan ${state().plan.map((r) => r.name).join(' ')}');
    if (state().isTeams) log.add('teams ${state().teams.entries.map((e) => '${e.key}:${e.value.name}').join(' ')}');

    String scores() => state().roster.map((p) => '${p.id}:${state().scoreOf(p)}').join(' ');
    Player someone() => roster[choice.nextInt(roster.length)];
    Player? maybe() => choice.nextInt(4) == 0 ? null : someone();

    var steps = 0;
    while (state().phase != GamePhase.finished) {
      if (steps++ == quitsAfter) {
        game.quit();
        log.add('left');
        break;
      }
      final s = state();
      switch (s.phase) {
        case GamePhase.roundIntro:
          log.add('round ${s.roundIndex + 1}/${s.roundCount} ${s.round.name} x${s.multiplier} order ${s.turnOrder.map((p) => p.id).join(' ')}');
          game.beginRound();
        case GamePhase.passPhone:
          game.beginTurn();
        case GamePhase.turn:
          final who = s.currentPlayer.id;
          if (s.round.name == 'actIt') {
            // A word is up when the turn starts, and another after each guess or skip.
            final words = [game.drawWord().id];
            final guessed = choice.nextInt(5), skipped = choice.nextInt(3);
            for (var i = 0; i < guessed + skipped; i++) {
              words.add(game.drawWord().id);
            }
            final points = game.recordAct(guessed);
            log.add('turn $who acts ${words.join(' ')} twist=${s.twist?.name} guessed=$guessed +$points | ${scores()}');
          } else {
            final q = s.trivia!;
            final right = choice.nextInt(5) < 3;
            final left = !right && choice.nextBool() ? null : choice.nextInt(16);
            final points = game.recordTrivia(correct: right, secondsLeft: left, millis: 15000 - (left ?? 0) * 1000 - choice.nextInt(900));
            log.add('turn $who gets ${q.id} level=${q.level}${s.golden ? ' golden' : ''} right=$right left=$left +$points | ${scores()}');
          }
          game.endTurn();
        case GamePhase.playing:
          switch (s.round.name) {
            case 'whoAmongUs':
              for (final q in game.drawWho()) {
                final votes = {for (final p in s.turnOrder) p.id: (roster.where((x) => x != p).toList()..shuffle(choice)).first.id};
                final r = game.recordWho(votes);
                log.add('asks ${q.id} votes $votes chosen=${r.chosen} with=${r.majorityVoters} | ${scores()}');
              }
            case 'proverb':
              for (final p in game.drawProverbs()) {
                final winner = maybe();
                final points = game.recordProverb(winner);
                log.add('says ${p.id} winner=${winner?.id} +$points | ${scores()}');
              }
            case 'fingers':
              for (final f in game.drawFingerGames()) {
                final winner = maybe();
                final points = game.recordFinger(f, winner);
                log.add('fingers ${f.name} winner=${winner?.id} +$points | ${scores()}');
              }
            default:
              fail('a round the script does not know: ${s.round.name}');
          }
          game.finishRound();
        case GamePhase.roundScores:
          log.add('scores ${s.standings.map((x) => '${x.label}=${x.score}').join(' ')}');
          game.afterScores();
        case GamePhase.wheel:
          final dares = game.drawDares(8);
          final skipped = choice.nextBool();
          game.recordDare(s.wheelPlayer!, skipped: skipped);
          log.add('wheel ${s.wheelPlayer!.id} ${dares.map((d) => d.id).join(' ')} skipped=$skipped | ${scores()}');
          game.nextRound();
        case GamePhase.duel:
          final (a, b) = s.duel!;
          final winner = switch (choice.nextInt(5)) {
            0 => null,
            1 || 2 => a,
            _ => b,
          };
          game.recordDuel(winner);
          log.add('duel ${a.id} v ${b.id} over ${s.trivia!.id} winner=${winner?.id} | ${scores()}');
          game.nextRound();
        case GamePhase.bet:
          final bets = <int, Bet>{};
          for (final p in s.roster) {
            final amounts = GameController.betChoices(s.scoreOf(p));
            final free = s.scoreOf(p) <= 0;
            final pick = s.isTeams ? null : someone().id;
            final team = s.isTeams ? Team.values[choice.nextInt(2)] : null;
            bets[p.id] = Bet(amount: free ? amounts.single : amounts[choice.nextInt(amounts.length)], player: pick, team: team, free: free);
          }
          log.add('bets ${bets.entries.map((e) => '${e.key}:${e.value.amount}${e.value.free ? 'f' : ''}>${e.value.team?.name ?? e.value.player}').join(' ')}');
          game.placeBets(bets);
        case GamePhase.betReveal:
          final w = GameController.lastRoundWinners(s);
          log.add('won by ${w.players} ${w.teams.map((t) => t.name)} pays ${GameController.betOutcome(s)}');
          game.settleBets();
        case GamePhase.finished:
          break;
      }
      expect(steps, lessThan(2000), reason: 'the party ends');
    }
    if (box.read(gameProvider) != null) {
      final s = state();
      for (final p in s.roster) {
        final t = s.stats[p.id]!;
        log.add(
          'P${p.id} answered=${t.answered} correct=${t.correct} ms=${t.answerMillis} votes=${t.votesReceived} with=${t.majorityVotes} words=${t.wordsGuessed} '
          'proverbs=${t.proverbsWon} dares=${t.daresDone}/${t.daresSkipped} fingers=${t.fingersWon} duels=${t.duelsWon} bets=${t.betsWon}',
        );
      }
      log
        ..add('titles ${awardTitles(s).map((t) => '${t.name}:${t.player.id} (${t.reason})').join(', ')}')
        ..add('end ${s.standings.map((x) => '${x.label}=${x.score}').join(' ')}');
    }
    Telemetry.unplug();
    box.dispose();
    return log;
  }
}

final _usual = frozenBank();
final _small = frozenBank(small: true);

const _all = GameSettings.allRounds;

/// The groups kept in full.
List<_Group> _known() => [
  _Group('alone', players: 1, settings: const GameSettings(length: GameLength.long), luck: 1),
  _Group('two', players: 2, settings: GameSettings(pack: packOf('youth')), luck: 2),
  _Group(
    'three',
    players: 3,
    settings: GameSettings(pack: packOf('ramadan'), length: GameLength.long),
    luck: 3,
    seen: SeenStore.memory(),
  ),
  _Group(
    'teams',
    players: 5,
    settings: GameSettings(mode: GameMode.teams, pack: packOf('jordan'), length: GameLength.long),
    luck: 4,
  ),
  _Group('crowd', players: 10, settings: GameSettings(pack: packOf('family')), luck: 5),
  _Group(
    'plain',
    players: 4,
    settings: GameSettings(pack: packOf('football'), length: GameLength.short, wheel: false, duels: false, bets: false),
    luck: 6,
  ),
  _Group(
    'runs-out',
    players: 4,
    settings: const GameSettings(length: GameLength.long),
    luck: 7,
    bank: _small,
    seen: SeenStore.memory(),
  ),
];

/// Many more, so that every way to set up a party comes by.
List<_Group> _many() {
  final r = Random(2026);
  T one<T>(List<T> of) => of[r.nextInt(of.length)];
  final empty = frozenBank(without: {'dialects', 'proverbs'});
  final triviaOnly = frozenBank(without: {'who', 'act', 'proverbs', 'dares', 'dialects'});
  return [
    for (var i = 0; i < 260; i++)
      () {
        final players = 1 + i % 10;
        final pack = packs[i % packs.length];
        final rounds = i % 3 == 0
            ? _all
            : {
                for (final t in _all)
                  if (r.nextInt(5) < 2) t,
              };
        final bank = i % 13 == 12 ? empty : (i % 29 == 28 ? triviaOnly : (i % 7 == 6 ? _small : _usual));
        final ids = [for (final q in bank.trivia) q.id, for (final q in bank.who) q.id, for (final q in bank.words) q.id, for (final q in bank.dares) q.id];
        final settings = GameSettings(
          mode: one(GameMode.values),
          length: one(GameLength.values),
          pack: packOf(pack),
          rounds: rounds.isEmpty ? {one(_all.toList())} : rounds,
          wheel: r.nextInt(5) > 0,
          duels: r.nextInt(5) > 0,
          bets: r.nextInt(5) > 0,
        );
        return _Group(
          'p${'$i'.padLeft(3, '0')}-$players-${settings.mode.name}-${settings.length.name}-$pack',
          players: players,
          settings: settings,
          luck: 100 + i,
          bank: bank,
          seen: switch (i % 4) {
            0 => SeenStore.memory([
              for (final id in ids)
                if (r.nextInt(3) == 0) id,
            ]),
            1 => null,
            2 => SeenStore.memory([
              for (final id in ids)
                if (r.nextInt(12) > 0) id,
            ]),
            _ => SeenStore.memory(),
          },
          lopsided: i % 9 == 8,
          quitsAfter: i % 17 == 16 ? 9 : null,
        );
      }(),
  ];
}

/// The same friends, five nights in a row: what they have played comes last.
List<_Group> _nights() => [
  for (final (name, bank, players, pack) in [('usual', _usual, 4, 'ramadan'), ('small', _small, 3, 'youth'), ('alone', _usual, 1, 'base')])
    ...() {
      final seen = SeenStore.memory();
      return [
        for (var night = 1; night <= 5; night++)
          _Group(
            'nights-$name-$night',
            players: players,
            settings: GameSettings(pack: packOf(pack), length: GameLength.long),
            luck: 500 + night,
            bank: bank,
            seen: seen,
          ),
      ];
    }(),
];

void main() {
  test('parties deal and score as they did', () {
    final known = _known();
    matchSaved(
      'parties',
      [for (final g in known) g.play(), for (final g in _many()) g.play(), for (final g in _nights()) g.play()],
      whole: {for (final g in known) g.name},
    );
  });

  test('parties in family mode deal and score as they did', () {
    matchSaved('family', [
      for (var i = 0; i < 24; i++)
        _Group(
          'f${'$i'.padLeft(2, '0')}',
          players: 1 + i % 10,
          settings: GameSettings(
            pack: packOf(packs[i % packs.length]),
            familyMode: true,
            length: GameLength.values[i % 3],
            mode: i.isEven ? GameMode.solo : GameMode.teams,
          ),
          luck: 900 + i,
          seen: i % 3 == 0 ? SeenStore.memory() : null,
        ).play(),
    ]);
  });
}
