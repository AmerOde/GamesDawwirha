import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔍 لغز اليوم: one puzzle a day, the same for everyone. سلّوم gives up to
/// five clues, hardest first; the answer is spelled from letter tiles.
@immutable
class DailyPuzzle {
  const DailyPuzzle({required this.id, required this.category, required this.answer, required this.clues, required this.fact});

  factory DailyPuzzle.fromJson(Map<String, dynamic> j) => DailyPuzzle(
    id: j['id'] as String,
    category: j['category'] as String,
    answer: j['answer'] as String,
    clues: (j['clues'] as List).cast<String>(),
    fact: j['fact'] as String? ?? '',
  );

  final String id;
  final String category;
  final String answer;
  final List<String> clues;
  final String fact;

  /// The answer's letters in order, without spaces.
  List<String> get letters => answer.replaceAll(' ', '').split('');

  /// Word lengths, to draw a gap between the words of a two-word answer.
  List<int> get words => answer.split(' ').map((w) => w.length).toList();

  String get categoryLabel => switch (category) {
    'food' => '🍲 أكلة',
    'place' => '📍 مكان',
    'thing' => '🏺 شي',
    'animal' => '🐪 حيوان',
    'nature' => '🌴 من الطبيعة',
    'heritage' => '🎉 من تراثنا',
    'ramadan' => '🌙 رمضان',
    'sport' => '⚽ رياضة',
    'modern' => '📱 من حياتنا',
    _ => '❓ لغز',
  };
}

/// Puzzle numbers count from this date: it is puzzle #1.
final dailyEpoch = DateTime.utc(2026, 12, 1);

/// Days since [dailyEpoch] for the phone's local date, so the puzzle turns
/// over at local midnight.
int dayNumber(DateTime now) => DateTime.utc(now.year, now.month, now.day).difference(dailyEpoch).inDays;

/// Every day gets a puzzle. The order is shuffled once with a fixed seed, so
/// neighbouring days rarely share a category, and it is the same everywhere.
DailyPuzzle puzzleForDay(List<DailyPuzzle> all, int day) {
  final order = List.generate(all.length, (i) => i)..shuffle(Random(2027));
  return all[order[day % all.length]];
}

/// Common Arabic letters used as decoys among the answer's tiles.
const _decoys = 'ابتثجحخدذرزسشصضطظعغفقكلمنهوي';

/// The answer's letters mixed with decoys: [count] tiles in all, the same
/// for a given day so everyone gets the same board.
List<String> tilesFor(DailyPuzzle p, int day, {int? count}) {
  // A stable seed: String.hashCode may differ between platforms.
  final rnd = Random(day * 7919 + p.id.codeUnits.fold(0, (a, c) => a * 31 + c) % 100000);
  final letters = p.letters;
  final n = count ?? max(12, letters.length + 4);
  final tiles = [...letters];
  while (tiles.length < n) {
    tiles.add(_decoys[rnd.nextInt(_decoys.length)]);
  }
  return tiles..shuffle(rnd);
}

enum DailyOutcome { playing, won, lost }

/// One player's attempt at a puzzle. Pure logic, so it is easy to test.
class DailyAttempt {
  DailyAttempt(this.puzzle, {this.revealed = 1, this.wrong = 0, this.outcome = DailyOutcome.playing});

  final DailyPuzzle puzzle;

  /// Clues shown so far (1–5).
  int revealed;

  /// Wrong guesses so far.
  int wrong;
  DailyOutcome outcome;

  static const maxClues = 5;

  bool get done => outcome != DailyOutcome.playing;
  bool get canHint => !done && revealed < maxClues;

  /// Checks a full guess. A wrong one shows the next clue; a wrong one on
  /// the last clue loses.
  bool guess(List<String> letters) {
    if (done) return false;
    if (listEquals(letters, puzzle.letters)) {
      outcome = DailyOutcome.won;
      return true;
    }
    wrong++;
    if (revealed == maxClues) {
      outcome = DailyOutcome.lost;
    } else {
      revealed++;
    }
    return false;
  }

  /// Asks سلّوم for the next clue.
  void hint() {
    if (canHint) revealed++;
  }

  /// One square per clue: the clue it was solved on is green, the ones
  /// before it red, the rest empty. A loss is all red.
  String get squares => [
    for (var i = 1; i <= maxClues; i++)
      if (outcome == DailyOutcome.lost || i < revealed) '🟥' else if (i == revealed && outcome == DailyOutcome.won) '🟩' else '⬜',
  ].join();
}

/// Results across days: streaks and how many clues each win took.
@immutable
class DailyStats {
  const DailyStats({
    this.played = 0,
    this.won = 0,
    this.streak = 0,
    this.best = 0,
    this.lastWonDay = -10,
    this.dist = const [0, 0, 0, 0, 0],
    this.day = -1,
    this.revealed = 1,
    this.wrong = 0,
    this.outcome = DailyOutcome.playing,
  });

  factory DailyStats.fromJson(Map<String, dynamic> j) => DailyStats(
    played: j['played'] as int? ?? 0,
    won: j['won'] as int? ?? 0,
    streak: j['streak'] as int? ?? 0,
    best: j['best'] as int? ?? 0,
    lastWonDay: j['lastWonDay'] as int? ?? -10,
    dist: (j['dist'] as List?)?.cast<int>() ?? const [0, 0, 0, 0, 0],
    day: j['day'] as int? ?? -1,
    revealed: j['revealed'] as int? ?? 1,
    wrong: j['wrong'] as int? ?? 0,
    outcome: DailyOutcome.values[j['outcome'] as int? ?? 0],
  );

  final int played;
  final int won;

  /// Days won in a row, and the longest run.
  final int streak;
  final int best;
  final int lastWonDay;

  /// Wins on clue 1, 2, … 5.
  final List<int> dist;

  /// The last day touched, and how far that attempt got, so closing the app
  /// mid-puzzle never resets it.
  final int day;
  final int revealed;
  final int wrong;
  final DailyOutcome outcome;

  Map<String, dynamic> toJson() => {
    'played': played,
    'won': won,
    'streak': streak,
    'best': best,
    'lastWonDay': lastWonDay,
    'dist': dist,
    'day': day,
    'revealed': revealed,
    'wrong': wrong,
    'outcome': outcome.index,
  };

  /// The streak as it stands on [today]: broken if yesterday was missed.
  int streakOn(int today) => lastWonDay >= today - 1 ? streak : 0;

  /// Restores today's attempt, or starts a fresh one.
  DailyAttempt attemptFor(DailyPuzzle p, int today) =>
      day == today ? DailyAttempt(p, revealed: revealed, wrong: wrong, outcome: outcome) : DailyAttempt(p);

  /// Saves progress on [today]; counts the result once the attempt is over.
  DailyStats record(DailyAttempt a, int today) {
    final finishing = a.done && !(day == today && outcome != DailyOutcome.playing);
    if (!finishing) {
      return _copy(day: today, revealed: a.revealed, wrong: a.wrong, outcome: a.outcome);
    }
    final win = a.outcome == DailyOutcome.won;
    final s = win ? (lastWonDay == today - 1 ? streak + 1 : 1) : 0;
    return DailyStats(
      played: played + 1,
      won: won + (win ? 1 : 0),
      streak: s,
      best: max(best, s),
      lastWonDay: win ? today : lastWonDay,
      dist: [for (var i = 0; i < 5; i++) dist[i] + (win && a.revealed == i + 1 ? 1 : 0)],
      day: today,
      revealed: a.revealed,
      wrong: a.wrong,
      outcome: a.outcome,
    );
  }

  DailyStats _copy({int? day, int? revealed, int? wrong, DailyOutcome? outcome}) => DailyStats(
    played: played,
    won: won,
    streak: streak,
    best: best,
    lastWonDay: lastWonDay,
    dist: dist,
    day: day ?? this.day,
    revealed: revealed ?? this.revealed,
    wrong: wrong ?? this.wrong,
    outcome: outcome ?? this.outcome,
  );
}

/// Keeps [DailyStats] on the phone.
class DailyStore {
  DailyStore(this._prefs);
  final SharedPreferences? _prefs;
  static const _key = 'daily_v1';

  static Future<DailyStore> load() async => DailyStore(await SharedPreferences.getInstance());

  /// For tests: nothing is written anywhere.
  DailyStore.memory() : _prefs = null;

  DailyStats? _cache;

  DailyStats get stats {
    if (_cache != null) return _cache!;
    final raw = _prefs?.getString(_key);
    return _cache = raw == null ? const DailyStats() : DailyStats.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> save(DailyStats s) async {
    _cache = s;
    await _prefs?.setString(_key, jsonEncode(s.toJson()));
  }
}

/// The text shared after playing: no spoilers, just the squares.
String shareText(DailyAttempt a, int day, int streak) {
  final head = a.outcome == DailyOutcome.won
      ? '🔍 لغز اليوم #${day + 1}: حلّيته من التلميح ${a.revealed}'
      : '🔍 لغز اليوم #${day + 1}: غلبني 😅';
  return [head, a.squares, if (streak > 1) '🔥 $streak أيام ورا بعض', 'دوّرها 🎉'].join('\n');
}

Future<List<DailyPuzzle>> loadDailyPuzzles(AssetBundle bundle) async {
  final raw = jsonDecode(await bundle.loadString('assets/content/daily_base.json')) as Map<String, dynamic>;
  return [for (final j in (raw['items'] as List).cast<Map<String, dynamic>>()) DailyPuzzle.fromJson(j)];
}

final dailyPuzzlesProvider = FutureProvider<List<DailyPuzzle>>((ref) => loadDailyPuzzles(rootBundle));
final dailyStoreProvider = FutureProvider<DailyStore>((ref) => DailyStore.load());
