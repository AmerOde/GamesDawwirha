import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../content/content_file.dart';
import '../core/numbers.dart';
import '../core/save_slot.dart';

/// 🕵️ قضايا سلّوم: something went missing at a gathering. Read the evidence
/// and what each suspect says; one of them contradicts the facts.
@immutable
class Evidence {
  const Evidence(this.emoji, this.text);
  final String emoji;
  final String text;
}

@immutable
class Suspect {
  const Suspect({required this.id, required this.name, required this.emoji, required this.role, required this.statement});

  factory Suspect.fromJson(Map<String, dynamic> j) =>
      Suspect(id: j.text('id'), name: j.text('name'), emoji: j.text('emoji'), role: j.text('role'), statement: j.text('statement'));

  final String id;
  final String name;
  final String emoji;
  final String role;
  final String statement;
}

@immutable
class CaseFile {
  const CaseFile({
    required this.id,
    required this.emoji,
    required this.title,
    required this.intro,
    required this.evidence,
    required this.suspects,
    required this.culprit,
    required this.hint,
    required this.solution,
  });

  factory CaseFile.fromJson(Map<String, dynamic> j) {
    final evidence = [for (final e in j.objects('evidence')) Evidence(e.text('emoji'), e.text('text'))];
    final suspects = [for (final s in j.objects('suspects')) Suspect.fromJson(s)];
    final culprit = j.text('culprit');
    must(evidence.isNotEmpty, 'no evidence');
    must(suspects.map((s) => s.id).toSet().length == suspects.length, 'a suspect twice');
    must(suspects.length > 1 && suspects.any((s) => s.id == culprit), 'the culprit is not a suspect');
    return CaseFile(
      id: j.text('id'),
      emoji: j.text('emoji'),
      title: j.text('title'),
      intro: j.text('intro'),
      evidence: evidence,
      suspects: suspects,
      culprit: culprit,
      hint: j.text('hint'),
      solution: j.text('solution'),
    );
  }

  final String id;
  final String emoji;
  final String title;
  final String intro;
  final List<Evidence> evidence;
  final List<Suspect> suspects;

  /// The id of the suspect who did it.
  final String culprit;
  final String hint;
  final String solution;

  Suspect get culpritSuspect => suspects.firstWhere((s) => s.id == culprit);

  /// The suspects in a fixed order per case, so the culprit is not always
  /// first in the JSON order on screen.
  List<Suspect> get lineup => [...suspects]..shuffle(Random(id.codeUnits.fold<int>(0, (a, c) => a * 31 + c) % 100000));
}

enum CaseOutcome { playing, solved, failed }

/// One go at a case, alone. Pure logic, so it is easy to test.
class CaseAttempt {
  CaseAttempt(this.file);
  final CaseFile file;

  bool hintUsed = false;

  /// Suspects accused wrongly so far.
  final Set<String> wrong = {};
  CaseOutcome outcome = CaseOutcome.playing;

  bool get done => outcome != CaseOutcome.playing;

  void hint() {
    if (!done) hintUsed = true;
  }

  /// Accuses [suspectId]: true when it is the culprit.
  bool accuse(String suspectId) {
    if (done || wrong.contains(suspectId)) return false;
    if (suspectId == file.culprit) {
      outcome = CaseOutcome.solved;
      return true;
    }
    wrong.add(suspectId);
    if (wrong.length >= CaseNumbers.maxWrong) outcome = CaseOutcome.failed;
    return false;
  }

  /// 3 stars for a clean solve; the hint and each wrong accusation cost one.
  /// A solved case always gets at least one star.
  int get stars => switch (outcome) {
    CaseOutcome.solved => max(1, CaseNumbers.stars - (hintUsed ? 1 : 0) - wrong.length),
    _ => 0,
  };
}

/// Who each detective accused in a group game, and who got it right.
List<int> rightDetectives(CaseFile file, List<String> picks) => [
  for (final (i, p) in picks.indexed)
    if (p == file.culprit) i,
];

/// Best stars per case; a case played but not solved is kept as 0.
@immutable
class CaseProgress {
  const CaseProgress([this.stars = const {}]);
  final Map<String, int> stars;

  bool isDone(String id) => stars.containsKey(id);
  int starsFor(String id) => stars[id] ?? 0;
  int get total => stars.values.fold(0, (a, b) => a + b);

  /// Two cases are open at the start; each case finished opens one more.
  bool isOpen(List<CaseFile> all, int index) => index < stars.length + CaseNumbers.openAtStart || isDone(all[index].id);

  CaseProgress record(String id, int s) => CaseProgress({...stars, id: max(s, stars[id] ?? 0)});
}

class CaseStore {
  CaseStore(SharedPreferences? prefs) : _slot = SaveSlot(prefs, 'cases_v1', parse: (j) => CaseProgress(Map<String, int>.from(j)), toJson: (p) => p.stars);

  /// For tests: nothing is written anywhere.
  CaseStore.memory() : this(null);

  static Future<CaseStore> load() async => CaseStore(await SharedPreferences.getInstance());

  final SaveSlot<CaseProgress> _slot;
  CaseProgress? _cache;

  CaseProgress get progress => _cache ??= _slot.read() ?? const CaseProgress();

  Future<void> record(String id, int stars) async {
    _cache = progress.record(id, stars);
    await _slot.write(_cache!);
  }
}

Future<List<CaseFile>> loadCases(AssetBundle bundle) async {
  final cases = (await ContentFile.read(bundle, 'cases_base.json')).list('items', CaseFile.fromJson);
  must(cases.isNotEmpty, 'no case can be played');
  return cases;
}

final casesProvider = FutureProvider<List<CaseFile>>((ref) => loadCases(rootBundle));
final caseStoreProvider = FutureProvider<CaseStore>((ref) => CaseStore.load());
