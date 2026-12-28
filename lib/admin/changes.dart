import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../content/check/rules.dart';
import '../content/packs.dart';
import '../daily/daily_puzzle.dart';
import 'content.dart';
import 'fields.dart';

/// Something that is not the same in two [Content]s: an item, a level, or what
/// a file says at its top (then the [id] is empty).
@immutable
class Change {
  const Change(this.id, this.before, this.after);
  final String id;

  /// Null when it is new.
  final Json? before;

  /// Null when it is gone.
  final Json? after;

  String get title => titleOf(after ?? before!);

  /// What was said in each field that changed, and what is said now.
  List<(String field, Object? before, Object? after)> get fields => [
    for (final key in {...?before?.keys, ...?after?.keys})
      if (!_same(before?[key], after?[key])) (key, before?[key], after?[key]),
  ];
}

/// All that changed in a file.
@immutable
class FileChanges {
  const FileChanges(this.file, this.changes, {this.moved = false});
  final String file;
  final List<Change> changes;

  /// What is in both is in another order.
  final bool moved;

  int get added => changes.where((c) => c.before == null).length;
  int get removed => changes.where((c) => c.after == null).length;
  int get changed => changes.length - added - removed;
}

bool _same(Object? a, Object? b) => identical(a, b) || jsonEncode(a) == jsonEncode(b);

/// What is different in the files of [after], file by file.
List<FileChanges> changesBetween(Content before, Content after) => [
  for (final file in {...before.files.keys, ...after.files.keys})
    if (!identical(before.files[file], after.files[file]))
      if (_compare(file, before.files[file], after.files[file]) case final changes? when changes.moved || changes.changes.isNotEmpty) changes,
];

FileChanges? _compare(String file, Json? before, Json? after) {
  final old = _byId(before), now = _byId(after);
  final changes = [
    for (final id in {...old.keys, ...now.keys})
      if (!_same(old[id], now[id])) Change(id, old[id], now[id]),
  ];
  final moved = !listEquals([...old.keys.where(now.containsKey)], [...now.keys.where(old.containsKey)]);
  return FileChanges(file, changes, moved: moved);
}

Map<String, Json> _byId(Json? file) => {
  if (file != null)
    for (final place in file.places)
      if (file.at(place) case final j) place == top ? '' : '${j['id']}': j,
};

/// What the game would play all the same, and the checker has nothing against,
/// but should be meant: people have [live] content now, and get [draft] next.
/// The last release that went out is [newest].
Iterable<String> cautions(Content live, Content draft, DateTime now, {int newest = 0}) sync* {
  if (newest > max(draft.number, live.number)) {
    yield '${numbered(newest)} نزل من قبل، ومسودتك مش مبنية عليه، فاللي فيه مش فيها. إذا بدك اياه: «ابدأ مسودة منه» بصفحة النشر';
  }
  if (draft.start != live.start) {
    yield draft.number == live.number
        ? 'محتوى التطبيق تغيّر من لما بلّشت هالمسودة. التغييرات تحت فيها كمان هالفرق، فاقراها كلها'
        : 'مسودتك مبنية على ${numbered(draft.number)}، والشغّال عند الناس ${numbered(live.number)}. التغييرات تحت فيها كمان الفرق بينهم، فاقراها كلها';
  }

  // Somewhere it is tomorrow already.
  final days = _idsIn(live, 'daily_base.json'), after = _idsIn(draft, 'daily_base.json');
  final until = dayNumber(now) + 1;
  for (var day = 0; day <= until && day < days.length; day++) {
    if (day < after.length && after[day] == days[day]) continue;
    yield 'لغز اليوم رقم ${day + 1} تغيّر أو تغيّر مكانه، ويومه إجا. الألغاز الجديدة بتنحطّ بآخر الملف بس';
    break;
  }
  if (after.length <= until + 14) yield 'ألغاز اليوم بتخلص بعد ${after.length - until} يوم، وبعدها بترجع من الأول';

  for (final MapEntry(key: file, value: before) in live.files.entries) {
    final names = {
      for (final place in draft.files[file]?.places ?? const <Place>[])
        if (place != top) draft.files[file]!.at(place)['id'],
    };
    for (final place in before.places) {
      final gone = before.at(place);
      if (place == top || names.contains(gone['id'])) continue;
      if (file == 'packs.json') yield 'باقة «${gone['name']}» انحذفت. اللي مختارينها بيرجعوا للأساسية. إذا بدك تخبّيها بس، خلي حالتها «مخفية»';
      if (file == 'cases_base.json') yield 'قضية «${gone['title']}» انحذفت، ونجومها بتروح من عند اللي حلّوها';
      if (place.level != null && place.item == null) yield '${nameOf(file)}: مرحلة «${gone['title']}» انحذفت، ونجومها بتروح من عند الناس';
    }
  }

  for (final MapEntry(key: file, value: json) in draft.files.entries) {
    final least = file.endsWith('_${ContentPack.baseId}.json') ? null : enoughOf[kindOf(file)];
    final count = json.places.length - 1;
    if (least != null && count < least) yield 'في $count بس بـ$file. الباقة بتصير حلوة من $least وفوق';
  }
}

/// What the content with this number is called.
String numbered(int number) => number == 0 ? 'المحتوى اللي جوّا التطبيق' : 'الإصدار $number';

List<Object?> _idsIn(Content content, String name) {
  final file = content.files[name] ?? const {};
  return [
    for (final place in file.places)
      if (place != top) file.at(place)['id'],
  ];
}
