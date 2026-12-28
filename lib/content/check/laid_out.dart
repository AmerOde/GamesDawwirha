import 'dart:convert';

/// The most letters a line of a content file has, where it can be broken.
const _width = 160;

/// The text of a content file: a list or an object is on one line when it fits
/// there, and otherwise each of its parts is on a line of its own.
///
/// All the files under assets/content/ are laid out this way (a test checks),
/// and so is what the content page writes. So a file that was changed there
/// differs from the one on GitHub by what was changed and nothing else.
String laidOut(Map<String, dynamic> file) => '${_text(file, '', 0)}\n';

/// [json] at the end of a line that has [used] letters already, in a file that
/// is [indent]ed this far.
String _text(Object? json, String indent, int used) {
  final (open, close, parts) = switch (json) {
    final Map<String, dynamic> map => ('{', '}', [for (final MapEntry(:key, :value) in map.entries) ('${jsonEncode(key)}: ', value)]),
    final List<dynamic> list => ('[', ']', [for (final value in list) ('', value)]),
    _ => (jsonEncode(json), '', const <(String, Object?)>[]),
  };
  final line = '$open${[for (final (name, value) in parts) '$name${_text(value, '', -1 << 30)}'].join(', ')}$close';
  // One more for the comma after it.
  if (parts.isEmpty || used + line.length < _width) return line;
  final inner = '$indent  ';
  return '$open\n${[for (final (name, value) in parts) '$inner$name${_text(value, inner, inner.length + name.length)}'].join(',\n')}\n$indent$close';
}
