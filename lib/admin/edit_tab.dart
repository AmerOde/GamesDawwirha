import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/check/content_check.dart';
import '../content/content_file.dart';
import '../content/question_bank.dart';
import '../harbouq/engine/content.dart';
import '../harbouq/harbouq_game.dart';
import '../harbouq/make/mixer.dart';
import 'content.dart';
import 'disk.dart';
import 'fields.dart';
import 'form.dart';
import 'look.dart';
import 'workbench.dart';

/// What is open: a place in a file.
typedef Picked = (String file, Place place);

/// The files, what is in the one that is picked, and the item that is picked
/// there with its boxes to write in.
class EditTab extends ConsumerWidget {
  const EditTab({super.key, required this.picked});
  final ValueNotifier<Picked> picked;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ValueListenableBuilder(
    valueListenable: picked,
    builder: (context, at, _) {
      final (file, place) = at;
      final draft = ref.watch(draftProvider)!;
      final json = draft.content.files[file];
      // It may be gone: a step back, or another file under this name.
      final there = json != null && json.places.contains(place);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 250,
            child: _Files(file: file, onPick: (file) => picked.value = (file, top)),
          ),
          const VerticalDivider(width: 1),
          SizedBox(
            width: 400,
            child: json == null ? _NoFile(file) : _Items(file: file, json: json, place: there ? place : top, onPick: (place) => picked.value = (file, place)),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: json == null
                ? const SizedBox()
                : _Editor(
                    // Another item, or a step back, fills the boxes again.
                    key: ValueKey((file, place, draft.turn)),
                    file: file,
                    json: json,
                    place: there ? place : top,
                    onPick: (place) => picked.value = (file, place),
                  ),
          ),
        ],
      );
    },
  );
}

/// The files under the packs and the games they belong to.
List<(String title, List<String> files)> groupsOf(Map<String, Json> files) {
  final cards = [...?(files['packs.json']?['items'] as List?)?.whereType<Json>()];
  final groups = [
    ('الباقات', ['packs.json']),
    for (final card in cards)
      if (card['has'] case final List<Object?> has)
        (
          '${card['emoji']} ${card['name']}',
          [
            for (final kind in ContentKind.values)
              if (has.contains(kind.file)) '${kind.file}_${card['id']}.json',
          ],
        ),
    ('ألعاب لحالها', ['cases_base.json', 'daily_base.json']),
    ('عالم حربوق', _harbouqFiles),
  ];
  final known = {for (final (_, files) in groups) ...files};
  final others = [
    for (final file in files.keys)
      if (!known.contains(file)) file,
  ];
  return [...groups, if (others.isNotEmpty) ('ملفات مش لحدا', others)];
}

final _harbouqFiles = [
  'harbouq/chapters.json',
  for (final game in [HarbouqGame.road, ...Pools.games]) 'harbouq/${game.id}.json',
];

class _Files extends ConsumerWidget {
  const _Files({required this.file, required this.onPick});
  final String file;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final files = ref.watch(draftProvider)!.content.files;
    final (mistakes, _) = ref.watch(checkProvider);
    final changed = {for (final c in ref.watch(changesProvider)) c.file};
    return ListView(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 24),
      children: [
        FilledButton.tonalIcon(
          onPressed: () => bringFiles(context, ref, onPick),
          icon: const Icon(Icons.upload_file_rounded, size: 19),
          label: const Text('استورد ملفات'),
        ),
        for (final (title, names) in groupsOf(files)) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 4),
            child: Text(title, style: Look.heading.copyWith(fontSize: 14, color: Look.soft)),
          ),
          for (final name in names)
            _Row(
              picked: name == file,
              onTap: () => onPick(name),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title == 'ملفات مش لحدا' ? name : nameOf(name),
                      style: Look.body.copyWith(color: files.containsKey(name) ? null : Look.bad),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (changed.contains(name)) const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: _Dot(Look.news, 'فيه تغيير')),
                  switch (mistakes.where((m) => m.file == name).length) {
                    0 => Text('${files[name]?.places.where((p) => p.item != null).length ?? 'ناقص'}', style: Look.small),
                    final n => Tag('$n ⚠', color: Look.bad),
                  },
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color, this.what);
  final Color color;
  final String what;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: what,
    child: Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.picked, required this.onTap, required this.child, this.inset = 0});
  final bool picked;
  final VoidCallback onTap;
  final Widget child;
  final double inset;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.only(start: inset, bottom: 2),
    child: Material(
      color: picked ? Look.picked : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), child: child),
      ),
    ),
  );
}

/// The card says that there is such a file, and there isn't.
class _NoFile extends ConsumerWidget {
  const _NoFile(this.file);
  final String file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = RegExp(r'^([a-z]+)_(.+)\.json$').firstMatch(file);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(nameOf(file), style: Look.title),
          const SizedBox(height: 8),
          Text('ملف $file مش موجود لسا. استورده، أو ابدأ واحد جديد.', style: Look.body),
          const SizedBox(height: 14),
          if (m != null)
            FilledButton(
              onPressed: () => ref.read(draftProvider.notifier).setFile(file, {
                'pack': m[2],
                'version': 1,
                'items': [
                  {...blankOf(fieldsOf(m[1]!, place: (level: null, item: 0))), 'id': '${m[2]}_${m[1]}_01'},
                ],
              }),
              child: const Text('ابدأ ملف جديد'),
            ),
        ],
      ),
    );
  }
}

class _Items extends ConsumerStatefulWidget {
  const _Items({required this.file, required this.json, required this.place, required this.onPick});
  final String file;
  final Json json;
  final Place place;
  final ValueChanged<Place> onPick;

  @override
  ConsumerState<_Items> createState() => _ItemsState();
}

class _ItemsState extends ConsumerState<_Items> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(_Items old) {
    super.didUpdateWidget(old);
    if (old.file != widget.file) {
      _search.clear();
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool get _hasLevels => widget.json['levels'] is List;

  /// Something new after the last one of its list, with the next id.
  void _add({bool level = false}) {
    final json = widget.json, places = json.places.toList();
    final l = widget.place.level ?? places.last.level;
    // The top when there is none yet.
    final last = places.lastWhere((p) => level ? p.level != null && p.item == null : p.item != null && p.level == l, orElse: () => top);
    final Place first = level ? (level: 0, item: null) : (level: l, item: 0);
    final like = last == top ? const <String, dynamic>{} : json.at(last);
    // The first puzzle of a stop is a safe, called after the stop.
    final kind = last == top && l != null ? HarbouqGame.safe.id : kindOf(widget.file, like);
    final id = like['id'] is String
        ? nextId(like['id'] as String, ref.read(draftProvider)!.content.ids)
        : (level ? 'lv1' : (l == null ? '${widget.file.replaceFirst('.json', '')}_01' : '${json.at((level: l, item: null))['id']}_1'));
    // Some puzzles only the app can make.
    Json made(String id, String kind) =>
        canMake(kind) ? makeOne(kind, id: id, grade: 3) : {'type': kind, ...blankOf(fieldsOf(kind, place: (level: 0, item: 0))), 'id': id};
    final Json fresh = !level && l != null ? made(id, kind) : {...blankOf(fieldsOf(kind, place: first)), 'id': id};
    final Place place = last == top ? first : (level: level ? last.level! + 1 : l, item: level ? null : last.item! + 1);
    final full = level
        ? {
            ...fresh,
            'items': [made('${id}_1', HarbouqGame.safe.id)],
          }
        : fresh;
    ref.read(draftProvider.notifier).setFile(widget.file, json.insert(place, full));
    widget.onPick(place);
  }

  @override
  Widget build(BuildContext context) {
    final (mistakes, _) = ref.watch(checkProvider);
    final wrong = {
      for (final m in mistakes)
        if (m.file == widget.file) ?m.item,
    };
    final changes = {
      for (final c in ref.watch(changesProvider))
        if (c.file == widget.file)
          for (final change in c.changes) change.id: change,
    };
    final all = widget.json.places.toList(), looked = plain(_search.text);
    final shown = [
      for (final place in all)
        if (looked.isEmpty || plain(jsonEncode(widget.json.at(place))).contains(looked)) place,
    ];
    final selected = widget.place;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(nameOf(widget.file), style: Look.title)),
                  if (_hasLevels) TextButton(onPressed: () => _add(level: true), child: const Text('+ محطة')),
                  FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add_rounded, size: 19), label: const Text('جديد')),
                ],
              ),
              Text(widget.file, style: Look.small, textDirection: TextDirection.ltr, textAlign: TextAlign.end),
              const SizedBox(height: 8),
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                style: Look.body,
                decoration: InputDecoration(hintText: 'دوّر بـ${all.where((p) => p.item != null).length}…', prefixIcon: const Icon(Icons.search_rounded)),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
            itemCount: shown.length,
            itemBuilder: (context, i) {
              final place = shown[i], item = widget.json.at(place);
              final id = place == top ? '' : '${item['id']}';
              final isLevel = place.level != null && place.item == null;
              final change = changes[id];
              return _Row(
                picked: place == selected,
                inset: place.level != null && place.item != null ? 14 : 0,
                onTap: () => widget.onPick(place),
                child: Row(
                  children: [
                    Expanded(
                      child: place == top
                          ? const Text('عن الملف كله', style: Look.small)
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isLevel ? 'محطة: ${titleOf(item)}' : titleOf(item).ifEmpty('(فاضي)'),
                                  style: isLevel ? Look.heading : Look.body,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(id, style: Look.small.copyWith(fontSize: 12)),
                              ],
                            ),
                    ),
                    if (change != null) Tag(change.before == null ? 'جديد' : 'تغيّر', color: Look.news),
                    if (wrong.contains(id))
                      const Padding(
                        padding: EdgeInsetsDirectional.only(start: 6),
                        child: Tag('⚠', color: Look.bad),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// What is said at a place, box by box, and what can be done with it.
class _Editor extends ConsumerWidget {
  const _Editor({super.key, required this.file, required this.json, required this.place, required this.onPick});
  final String file;
  final Json json;
  final Place place;
  final ValueChanged<Place> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = json.at(place), kind = kindOf(file, item), id = '${item['id']}';
    final (all, _) = ref.watch(checkProvider);
    final mistakes = [
      for (final Mistake m in all)
        if (m.file == file && (place == top ? m.item == null : m.item == id || m.item == 'رقم ${(place.item ?? 0) + 1}')) inWords(m.what, file: file),
    ];
    final change = ref.watch(changesProvider).where((c) => c.file == file).expand((c) => c.changes).where((c) => c.id == (place == top ? '' : id)).firstOrNull;
    final draft = ref.read(draftProvider.notifier);
    void write(Json next, {Place? then}) {
      draft.setFile(file, next);
      if (then != null) onPick(then);
    }

    final at = place.item ?? place.level ?? 0, count = place == top ? 0 : json.among(place);
    Place beside(int by) => place.item == null ? (level: at + by, item: null) : (level: place.level, item: at + by);
    void copy() {
      final ids = ref.read(draftProvider)!.content.ids;
      final next = {...item, 'id': nextId(id, ids)};
      // A level comes with its items, and they need ids of their own.
      if (place.item == null) {
        next['items'] = [
          for (final p in json.places)
            if (p.level == place.level && p.item != null)
              if (json.at(p) case final part)
                {
                  ...part,
                  'id': () {
                    final fresh = nextId('${part['id']}', ids);
                    ids.add(fresh);
                    return fresh;
                  }(),
                },
        ];
      }
      write(json.insert(beside(1), next), then: beside(1));
    }

    return ListView(
      // Stays where it was scrolled to when the boxes are filled again.
      key: PageStorageKey((file, place)),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (place != top)
                  Wrap(
                    spacing: 4,
                    alignment: WrapAlignment.end,
                    children: [
                      TextButton.icon(onPressed: copy, icon: const Icon(Icons.copy_rounded, size: 17), label: const Text('نسخة منه')),
                      if (canMake(kind) && place.level != null && item['id'] is String)
                        PopupMenuButton<int>(
                          tooltip: 'لغز جديد مكان هاد، من نفس اللعبة',
                          onSelected: (grade) => write(json.put(place, {...makeOne(kind, id: id, grade: grade), 'intro': ?item['intro']})),
                          itemBuilder: (_) => [
                            for (var grade = 1; grade <= Mixer.top; grade++)
                              PopupMenuItem(value: grade, child: Text('صعوبة $grade${grade == 1 ? ' (أسهل شي)' : (grade == Mixer.top ? ' (أصعب شي)' : '')}')),
                          ],
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [Icon(Icons.casino_rounded, size: 18), Text('اعمل غيره')]),
                          ),
                        ),
                      IconButton(
                        tooltip: 'لفوق',
                        icon: const Icon(Icons.arrow_upward_rounded, size: 19),
                        onPressed: at == 0 ? null : () => write(json.moved(place, -1), then: beside(-1)),
                      ),
                      IconButton(
                        tooltip: 'لتحت',
                        icon: const Icon(Icons.arrow_downward_rounded, size: 19),
                        onPressed: at >= count - 1 ? null : () => write(json.moved(place, 1), then: beside(1)),
                      ),
                      if (change?.before case final before?)
                        TextButton.icon(
                          onPressed: () => write(json.put(place, before)),
                          icon: const Icon(Icons.history_rounded, size: 17),
                          label: const Text('رجّعه متل اللي عند الناس'),
                        ),
                      TextButton.icon(
                        onPressed: () => write(
                          json.without(place),
                          then: count > 1 ? beside(min(at, count - 2) - at) : (place.item == null ? top : (level: place.level, item: null)),
                        ),
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text('احذفه'),
                        style: TextButton.styleFrom(foregroundColor: Look.bad),
                      ),
                    ],
                  ),
                if (mistakes.isNotEmpty) ...[const SizedBox(height: 6), Note(mistakes, color: Look.bad, icon: Icons.error_outline_rounded)],
                const SizedBox(height: 14),
                ItemForm(
                  item: item,
                  fields: [
                    for (final f in fieldsOf(kind, place: place))
                      // At the top there is only what the file has.
                      if (place != top || item.containsKey(f.name)) f,
                  ],
                  top: json.at(top),
                  whole: item,
                  limitOf: (field) => limitOf(kind, place, field),
                  onChanged: (next, typing) => draft.setFile(file, json.put(place, next), typing: typing == null ? null : '$file $place $typing'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Where a picture or a sound can go.
const _homes = {'assets/images/rounds/': '🎁 صورة لباقة', 'assets/audio/dialects/': '🗣️ مقطع لهجة'};

/// Brings in files from the computer: content files by their names, and
/// pictures and sounds to where their owner says.
Future<void> bringFiles(BuildContext context, WidgetRef ref, ValueChanged<String> onPick) async {
  final files = await ref.read(diskProvider).pick();
  final draft = ref.read(draftProvider.notifier), own = await ref.read(ownPathsProvider.future);
  final done = <String>[], wrong = <String>[];
  for (final (name, bytes) in files) {
    try {
      if (name.endsWith('.json')) {
        final file = _harbouqFiles.contains('harbouq/$name') ? 'harbouq/$name' : name;
        draft.setFile(file, openFile(utf8.decode(bytes)));
        onPick(file);
      } else {
        must(RegExp(r'^[\w.-]+$').hasMatch(name), 'الاسم لازم يكون إنجليزي وبدون مسافات');
        must(bytes.length <= 1000000, 'كبير: ${bytes.length ~/ 1000}KB، والحد 1000KB');
        // Something with this name has a place already.
        final known = {
          ...ref.read(draftProvider)!.content.assets.keys,
          ...own,
        }.where((path) => path.endsWith('/$name') && _homes.keys.any((h) => path == '$h$name'));
        final home = known.isEmpty ? (context.mounted ? await _askHome(context, name) : null) : known.first.substring(0, known.first.length - name.length);
        if (home == null) continue;
        await draft.bring('$home$name', bytes);
      }
      done.add(name);
    } on FormatException catch (e) {
      wrong.add('$name: ${e.message}');
    }
  }
  if (!context.mounted) return;
  if (wrong.isNotEmpty) {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('في ملفات ما زبطت', style: Look.title),
        content: SizedBox(width: 460, child: Text(wrong.join('\n'), style: Look.body)),
        actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('تمام'))],
      ),
    );
  } else if (done.isNotEmpty) {
    say(context, 'دخل ${done.join('، ')}');
  }
}

Future<String?> _askHome(BuildContext context, String name) => showDialog<String>(
  context: context,
  builder: (context) => SimpleDialog(
    title: Text('شو هاد؟  $name', style: Look.title),
    children: [
      for (final MapEntry(key: home, value: what) in _homes.entries)
        if (home.contains('audio') == name.endsWith('.mp3'))
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, home),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(what, style: Look.body),
            ),
          ),
    ],
  ),
);
