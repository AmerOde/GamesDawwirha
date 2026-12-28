import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/check/content_check.dart';
import '../content/check/laid_out.dart';
import 'changes.dart';
import 'content.dart';
import 'disk.dart';
import 'edit_tab.dart';
import 'fields.dart';
import 'look.dart';
import 'publish.dart';
import 'workbench.dart';

/// What the checker found, and what is going to be different for people.
class CheckTab extends ConsumerWidget {
  const CheckTab({super.key, required this.onOpen});

  /// Goes to a place in the files.
  final ValueChanged<Picked> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = ref.watch(draftProvider)!.content;
    final (mistakes, used) = ref.watch(checkProvider);
    final changes = ref.watch(changesProvider), looks = ref.watch(newLooksProvider), warnings = ref.watch(cautionsProvider);
    void open(String file, String? id) {
      final json = content.files[file];
      final place = json == null || id == null ? null : _find(json, id);
      onOpen((json == null ? 'packs.json' : file, place ?? top));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 60),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('الفحص', style: Look.title),
                const SizedBox(height: 8),
                if (mistakes.isEmpty)
                  const Note(
                    ['ما في ولا غلط. (إذا المعلومة نفسها صحيحة أو لأ، هاي عليك: افتح المصدر واقرأ.)'],
                    color: Look.good,
                    icon: Icons.check_circle_outline_rounded,
                  )
                else
                  _Mistakes(mistakes, onOpen: open),
                if (warnings.isNotEmpty) ...[const SizedBox(height: 12), Note(warnings, icon: Icons.warning_amber_rounded)],
                const SizedBox(height: 28),
                Text('التغييرات عن اللي عند الناس هلأ (${numbered(ref.watch(liveNumberProvider))})', style: Look.title),
                const SizedBox(height: 8),
                if (changes.isEmpty && looks.isEmpty) const Sheet(child: Text('ولا شي. مسودتك نفس اللي عندهم بالضبط.', style: Look.body)),
                for (final c in changes) _File(c, onOpen: (id) => open(c.file, id)),
                if (looks.isNotEmpty)
                  Sheet(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('صور وأصوات', style: Look.heading),
                        for (final path in looks)
                          Text(
                            '${path.split('/').last}${used.contains(path) ? '' : ' — ما في شي بيستعمله، فما رح ينزل'}',
                            style: used.contains(path) ? Look.body : Look.body.copyWith(color: Look.news),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 28),
                const Text('ملفات GitHub', style: Look.title),
                const SizedBox(height: 4),
                const Text('ملفات GitHub هي اللي بتنزل جوّا نسخة التطبيق الجاية. نزّل اللي تغيّر هون وحطّه مكان القديم.', style: Look.body),
                const SizedBox(height: 8),
                const _ForTheApp(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Where the checker means by [id]: an item's own, or its place in the file.
Place? _find(Json json, String id) {
  final places = json.places.where((p) => p != top).toList();
  return places.where((p) => json.at(p)['id'] == id).firstOrNull ?? places.elementAtOrNull((int.tryParse(id.replaceFirst('رقم ', '')) ?? 0) - 1);
}

class _Mistakes extends StatelessWidget {
  const _Mistakes(this.mistakes, {required this.onOpen});
  final List<Mistake> mistakes;
  final void Function(String file, String? id) onOpen;

  static const _most = 60;

  @override
  Widget build(BuildContext context) => Sheet(
    edge: Look.bad.withValues(alpha: .5),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${mistakes.length} لازم يتصلّحوا قبل النشر', style: Look.heading.copyWith(color: Look.bad)),
        const SizedBox(height: 6),
        for (final m in mistakes.take(_most))
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onOpen(m.file, m.item),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(inWords(m.what, file: m.file), style: Look.body),
                  ),
                  const SizedBox(width: 12),
                  Text([nameOf(m.file), ?m.item].join(' • '), style: Look.small),
                  const Icon(Icons.chevron_right_rounded, size: 18, color: Look.soft),
                ],
              ),
            ),
          ),
        if (mistakes.length > _most) Text('و${mistakes.length - _most} كمان', style: Look.small),
      ],
    ),
  );
}

/// What changed in a file, item by item.
class _File extends StatelessWidget {
  const _File(this.changes, {required this.onOpen});
  final FileChanges changes;
  final ValueChanged<String?> onOpen;

  @override
  Widget build(BuildContext context) {
    final FileChanges(:file, :added, :changed, :removed, :moved) = changes;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Sheet(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: changes.changes.length <= 12,
            title: Row(
              children: [
                Flexible(child: Text(nameOf(file), style: Look.heading)),
                const SizedBox(width: 8),
                Text(file, style: Look.small),
              ],
            ),
            subtitle: Text(
              [if (added > 0) 'جديد $added', if (changed > 0) 'تغيّر $changed', if (removed > 0) 'انحذف $removed', if (moved) 'تغيّر الترتيب'].join(' • '),
              style: Look.small,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [for (final c in changes.changes) _Item(c, file: file, onTap: c.after == null ? null : () => onOpen(c.id.isEmpty ? null : c.id))],
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item(this.change, {required this.file, this.onTap});
  final Change change;
  final String file;
  final VoidCallback? onTap;

  /// A field as the form calls it.
  String _labelOf(String field) {
    final item = change.after ?? change.before!;
    // A level is the only thing with these.
    final place = change.id.isEmpty ? top : (level: item.containsKey('seconds') ? 0 : null, item: item.containsKey('seconds') ? null : 0);
    return [
          for (final f in fieldsOf(kindOf(file, item), place: place))
            if (f.name == field) f.label,
        ].firstOrNull ??
        field;
  }

  static String _said(Object? value) => switch (value) {
    null => '—',
    final String text => text,
    final List<Object?> list when list.every((v) => v is String) => list.join('، '),
    true => 'نعم',
    false => 'لا',
    _ => jsonEncode(value),
  };

  @override
  Widget build(BuildContext context) {
    final (word, color) = switch (change) {
      Change(before: null) => ('جديد', Look.good),
      Change(after: null) => ('انحذف', Look.bad),
      _ => ('تغيّر', Look.news),
    };
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 64,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Tag(word, color: color),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(change.id.isEmpty ? 'عن الملف كله' : change.title, style: Look.body.copyWith(fontWeight: FontWeight.w700)),
                  if (change.before != null && change.after != null)
                    for (final (field, before, after) in change.fields)
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: '${_labelOf(field)}: '),
                            TextSpan(
                              text: _said(before),
                              style: const TextStyle(decoration: TextDecoration.lineThrough, color: Look.soft),
                            ),
                            const TextSpan(text: '  ←  '),
                            TextSpan(
                              text: _said(after),
                              style: const TextStyle(color: Look.ink, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        style: Look.small,
                      ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(change.id, style: Look.small),
          ],
        ),
      ),
    );
  }
}

/// The files to put on GitHub.
class _ForTheApp extends ConsumerWidget {
  const _ForTheApp();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Sheet(
    child: switch (ref.watch(newForAppProvider)) {
      AsyncValue(value: final paths?) when paths.isEmpty => const Text('كلها هناك.', style: Look.body),
      AsyncValue(value: final paths?) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final path in paths)
            Row(
              children: [
                Expanded(
                  child: Text(path, style: Look.body, textDirection: TextDirection.ltr, textAlign: TextAlign.end),
                ),
                const SizedBox(width: 12),
                TextButton.icon(onPressed: () => _save(ref, path), icon: const Icon(Icons.download_rounded, size: 18), label: const Text('نزّله')),
              ],
            ),
        ],
      ),
      AsyncError(:final error) => Text('$error', style: Look.body.copyWith(color: Look.bad)),
      _ => const LinearProgressIndicator(),
    },
  );

  Future<void> _save(WidgetRef ref, String path) async {
    final disk = ref.read(diskProvider), json = ref.read(draftProvider)!.content.files[path.replaceFirst(contentFolder, '')];
    final bytes = json == null ? await ref.read(lookProvider(path).future) : utf8.encode(laidOut(json));
    disk.save(path.split('/').last, Uint8List.fromList(bytes));
  }
}
