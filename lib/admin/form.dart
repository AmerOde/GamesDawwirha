import 'package:audioplayers/audioplayers.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/times.dart';
import 'content.dart';
import 'fields.dart';
import 'look.dart';
import 'workbench.dart';

/// An item with a box to write in for each of its [fields].
class ItemForm extends StatelessWidget {
  const ItemForm({
    super.key,
    required this.item,
    required this.fields,
    required this.top,
    required this.whole,
    required this.limitOf,
    required this.onChanged,
    this.path = '',
    this.name = '',
  });

  final Json item;
  final List<Field> fields;

  /// What its file says above the items.
  final Json top;

  /// The item this one is a part of, or itself.
  final Json whole;

  /// The most letters in a field, by its name («suspects.says»).
  final int? Function(String name) limitOf;

  /// Hears of every change. When it is typed, [typing] tells in which box.
  final void Function(Json item, String? typing) onChanged;

  /// Where this part is in the item: «suspects.2.» with its place in the list,
  /// and «suspects.» by its [name].
  final String path;
  final String name;

  /// With [value] in [f]. A field that wasn't there comes where [fields] have it.
  void _set(Field f, Object? value, {String? typing}) {
    final nothing = value == null || value == '' || value == false || value is List && value.isEmpty;
    final Json next;
    if (nothing && f.optional) {
      next = {...item}..remove(f.name);
    } else if (item.containsKey(f.name)) {
      next = {...item, f.name: value ?? f.blank};
    } else {
      final before = fields.takeWhile((g) => g != f).map((g) => g.name).where(item.containsKey).lastOrNull;
      next = {
        if (before == null) f.name: value ?? f.blank,
        for (final MapEntry(:key, value: kept) in item.entries) ...{key: kept, if (key == before) f.name: value ?? f.blank},
      };
    }
    onChanged(next, typing);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [for (final f in fields) Padding(padding: const EdgeInsets.only(bottom: 14), child: _box(context, f))],
  );

  Widget _box(BuildContext context, Field f) {
    final value = item[f.name], place = '$path${f.name}';
    final choices = f.choicesIn?.call(whole, top) ?? f.choices;
    if (choices != null && f.takes != Takes.texts) {
      return _Choice(f, value: value, choices: choices, onChanged: (v) => _set(f, v));
    }
    Widget text(Object? value, String place, void Function(String text) set, {String? label, String? hint, Widget? end}) => _TextBox(
      key: ValueKey(place),
      value: '${value ?? ''}',
      label: label,
      hint: hint,
      latin: f.latin || f.takes == Takes.number,
      most: limitOf('$name${f.name}'),
      end: end,
      onChanged: set,
    );
    switch (f.takes) {
      case Takes.text:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            text(
              value,
              place,
              (t) => _set(f, t, typing: place),
              label: f.label,
              hint: f.hint,
            ),
            if (f.shows?.pathOf('${value ?? ''}') case final look?) _Look(look, isSound: f.shows == Shows.sound),
          ],
        );
      case Takes.number:
        return text(
          value,
          place,
          (t) => _set(f, numberIn(t), typing: place),
          label: f.label,
          hint: f.hint,
        );
      case Takes.yesNo:
        return SwitchListTile(
          title: Text(f.label, style: Look.body),
          value: value == true,
          contentPadding: const EdgeInsetsDirectional.only(start: 4),
          dense: true,
          onChanged: (on) => _set(f, on),
        );
      case Takes.moment:
        return _Moment(f, value: value as String?, onChanged: (v) => _set(f, v));
      case Takes.texts:
        final list = [...?value as List<Object?>?];
        if (choices != null) {
          return _Group(
            f.label,
            hint: f.hint,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final MapEntry(key: choice, value: said) in {
                  ...choices,
                  for (final other in list.whereType<Object>()) other: choices[other] ?? '$other',
                }.entries)
                  FilterChip(
                    label: Text(said),
                    selected: list.contains(choice),
                    onSelected: (on) => _set(f, [
                      // In the order they are offered.
                      for (final c in {...choices.keys, ...list})
                        if (c == choice ? on : list.contains(c)) c,
                    ]),
                  ),
              ],
            ),
          );
        }
        return _Group(
          f.label,
          hint: f.hint,
          onAdd: () => _set(f, [...list, '']),
          child: Column(
            children: [
              for (final (i, one) in list.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: text(one, '$place.$i', (t) => _set(f, [...list]..[i] = t, typing: '$place.$i'), end: _remove(() => _set(f, [...list]..removeAt(i)))),
                ),
            ],
          ),
        );
      case Takes.pairs:
        final list = [for (final pair in value as List? ?? const []) List<Object?>.of(pair as List)];
        return _Group(
          f.label,
          hint: f.hint,
          onAdd: () => _set(f, [
            ...list,
            ['', ''],
          ]),
          child: Column(
            children: [
              for (final (i, pair) in list.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      for (final (k, one) in pair.indexed) ...[
                        Expanded(child: text(one, '$place.$i.$k', (t) => _set(f, [...list]..[i] = ([...pair]..[k] = t), typing: '$place.$i.$k'))),
                        if (k == 0)
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: Text('↔', style: Look.body),
                          ),
                      ],
                      _remove(() => _set(f, [...list]..removeAt(i))),
                    ],
                  ),
                ),
            ],
          ),
        );
      case Takes.parts:
        final list = [...?(value as List?)?.cast<Json>()];
        return _Group(
          f.label,
          hint: f.hint,
          onAdd: () => _set(f, [...list, blankOf(f.parts)]),
          child: Column(
            children: [
              for (final (i, part) in list.indexed)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 0),
                  decoration: BoxDecoration(color: Look.paper, borderRadius: BorderRadius.circular(10)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.only(top: 8, end: 10),
                        child: Text('${i + 1}', style: Look.heading.copyWith(color: Look.soft)),
                      ),
                      Expanded(
                        child: ItemForm(
                          item: part,
                          fields: f.parts,
                          top: top,
                          whole: whole,
                          limitOf: limitOf,
                          path: '$place.$i.',
                          name: '$name${f.name}.',
                          onChanged: (next, typing) => _set(f, [...list]..[i] = next, typing: typing),
                        ),
                      ),
                      _remove(() => _set(f, [...list]..removeAt(i))),
                    ],
                  ),
                ),
            ],
          ),
        );
    }
  }

  static Widget _remove(VoidCallback onPressed) =>
      IconButton(icon: const Icon(Icons.close_rounded, size: 18), color: Look.soft, tooltip: 'شيله', onPressed: onPressed);
}

/// Several boxes under one name.
class _Group extends StatelessWidget {
  const _Group(this.label, {required this.child, this.hint, this.onAdd});
  final String label;
  final String? hint;
  final Widget child;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Text(label, style: Look.heading.copyWith(fontSize: 14)),
          if (hint case final hint?) ...[const SizedBox(width: 8), Expanded(child: Text(hint, style: Look.small))] else const Spacer(),
          if (onAdd case final add?) TextButton.icon(onPressed: add, icon: const Icon(Icons.add_rounded, size: 18), label: const Text('زيد')),
        ],
      ),
      const SizedBox(height: 6),
      child,
    ],
  );
}

/// A box to write in. It keeps what is typed as it is typed: only another item,
/// or going a step back, fills it again (then its form has another key).
class _TextBox extends StatelessWidget {
  const _TextBox({super.key, required this.value, required this.onChanged, this.label, this.hint, this.latin = false, this.most, this.end});
  final String value;
  final ValueChanged<String> onChanged;
  final String? label;
  final String? hint;
  final bool latin;
  final int? most;
  final Widget? end;

  /// Most of what is written there is written from the left.
  bool get _isLatin => RegExp('[A-Za-z]').allMatches(value).length > RegExp('[\u0600-\u06FF]').allMatches(value).length;

  @override
  Widget build(BuildContext context) {
    final most = this.most, tooLong = most != null && value.length > most;
    return TextFormField(
      initialValue: value,
      onChanged: onChanged,
      minLines: 1,
      maxLines: 8,
      // One line, however long.
      inputFormatters: [FilteringTextInputFormatter.singleLineFormatter],
      textDirection: latin || _isLatin ? TextDirection.ltr : null,
      style: Look.body,
      decoration: InputDecoration(
        labelText: label,
        helperText: hint,
        helperMaxLines: 2,
        counterText: most == null ? null : '${value.length} من $most',
        counterStyle: tooLong ? Look.small.copyWith(color: Look.bad, fontWeight: FontWeight.w800) : null,
        suffixIcon: end,
      ),
    );
  }
}

/// The number that is written, in any digits.
num? numberIn(String text) {
  final latin = String.fromCharCodes([
    for (final c in text.trim().runes)
      switch (c) {
        >= 0x660 && <= 0x669 => c - 0x660 + 0x30,
        0x66B => 0x2E,
        _ => c,
      },
  ]);
  return int.tryParse(latin) ?? double.tryParse(latin);
}

class _Choice extends StatelessWidget {
  const _Choice(this.field, {required this.value, required this.choices, required this.onChanged});
  final Field field;
  final Object? value;
  final Map<Object, String> choices;
  final ValueChanged<Object?> onChanged;

  @override
  Widget build(BuildContext context) {
    final known = value != null && choices.containsKey(value);
    return InputDecorator(
      decoration: InputDecoration(labelText: field.label, helperText: field.hint, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<Object>(
          value: known ? value : null,
          isExpanded: true,
          style: Look.body,
          // What it is now, though it can't be that.
          hint: Text(
            value == null || value == '' ? 'اختار…' : '$value ؟',
            style: Look.body.copyWith(color: value == null || value == '' ? Look.soft : Look.bad),
          ),
          items: [
            if (field.optional && known)
              DropdownMenuItem(
                value: _nothing,
                child: Text('بدون', style: Look.body.copyWith(color: Look.soft)),
              ),
            for (final MapEntry(key: choice, value: said) in choices.entries)
              DropdownMenuItem(
                value: choice,
                child: Text(said, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => onChanged(v == _nothing ? null : v),
        ),
      ),
    );
  }

  static const _nothing = Object();
}

/// A day and an hour, by the clock of this computer.
class _Moment extends StatelessWidget {
  const _Moment(this.field, {required this.value, required this.onChanged});
  final Field field;
  final String? value;
  final ValueChanged<String?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final now = _read() ?? clock.now();
    final day = await showDatePicker(context: context, initialDate: now, firstDate: DateTime(2026), lastDate: DateTime(2100));
    if (day == null || !context.mounted) return;
    final hour = await showTimePicker(context: context, initialTime: _read() == null ? const TimeOfDay(hour: 0, minute: 0) : TimeOfDay.fromDateTime(now));
    if (hour != null) onChanged(momentText(DateTime(day.year, day.month, day.day, hour.hour, hour.minute)));
  }

  DateTime? _read() {
    try {
      return value == null ? null : momentOf(value).toLocal();
    } on FormatException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final at = _read();
    return InputDecorator(
      decoration: InputDecoration(labelText: field.label, helperText: field.hint, contentPadding: const EdgeInsetsDirectional.only(start: 12)),
      child: Row(
        children: [
          Expanded(
            child: Text(
              value == null ? '—' : (at == null ? '$value ؟' : '${cardDate(at)}، الساعة ${momentText(at).substring(11, 16)}'),
              style: Look.body.copyWith(color: value != null && at == null ? Look.bad : null),
            ),
          ),
          TextButton(onPressed: () => _pick(context), child: Text(value == null ? 'حدّد' : 'غيّر')),
          if (value != null) IconButton(icon: const Icon(Icons.close_rounded, size: 18), tooltip: 'شيله', onPressed: () => onChanged(null)),
        ],
      ),
    );
  }
}

/// [at] as the files have it, with how far this computer is from Greenwich.
String momentText(DateTime at) {
  String two(int n) => '$n'.padLeft(2, '0');
  final off = at.timeZoneOffset, minutes = off.inMinutes.abs();
  return '${at.year}-${two(at.month)}-${two(at.day)}T${two(at.hour)}:${two(at.minute)}:00${off.isNegative ? '-' : '+'}${two(minutes ~/ 60)}:${two(minutes % 60)}';
}

/// The picture or the sound that a field names.
class _Look extends ConsumerWidget {
  const _Look(this.path, {required this.isSound});
  final String path;
  final bool isSound;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Padding(
      padding: const EdgeInsets.only(top: 6),
      child: switch (ref.watch(lookProvider(path))) {
        AsyncData(value: final bytes) =>
          isSound ? _Listen(bytes) : Image.memory(bytes, height: 72, errorBuilder: (_, _, _) => const Text('مش صورة', style: Look.small)),
        AsyncError() => Text('ما في ملف هون: $path', style: Look.small.copyWith(color: Look.bad)),
        _ => const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
      },
    ),
  );
}

class _Listen extends StatefulWidget {
  const _Listen(this.bytes);
  final Uint8List bytes;

  @override
  State<_Listen> createState() => _ListenState();
}

class _ListenState extends State<_Listen> {
  AudioPlayer? _player;

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    icon: const Icon(Icons.play_arrow_rounded),
    label: const Text('اسمعه'),
    onPressed: () => (_player ??= AudioPlayer()).play(BytesSource(widget.bytes, mimeType: 'audio/mpeg')),
  );
}
