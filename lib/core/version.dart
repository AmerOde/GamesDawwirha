/// This version of the app, as pubspec.yaml has it (a test compares the two).
const appVersion = '1.0.0';

/// Whether this app is older than [version], as in «1.2» or «1.2.0». Throws
/// when that isn't a version.
bool olderThan(String version) => _compare(appVersion, version) < 0;

int _compare(String a, String b) {
  final x = _parts(a), y = _parts(b);
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i].compareTo(y[i]);
  }
  return 0;
}

List<int> _parts(String version) {
  if (!RegExp(r'^\d{1,4}(\.\d{1,4}){0,2}$').hasMatch(version)) throw FormatException('مش رقم إصدار: "$version"');
  final parts = version.split('.').map(int.parse).toList();
  return [...parts, 0, 0];
}
