import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/features/settings/privacy_text.dart';

/// The policy is shown in the app and on the web page the store links to.
/// They must say the same thing.
void main() {
  final page = File('web/privacy.html').readAsStringSync();
  final arabic = page.substring(page.indexOf('<main>'), page.indexOf('<hr>'));

  /// What a reader sees: tags gone, one line per block.
  List<String> read(String html) => [
    for (final block in RegExp(r'<(h2|p|li)[^>]*>(.*?)</\1>', dotAll: true).allMatches(html))
      block.group(2)!.replaceAll(RegExp('<[^>]+>'), '').replaceAll(RegExp(r'\s+'), ' ').trim(),
  ];

  test('the web page says what the app says, word for word', () {
    expect(read(arabic).skip(1), [
      privacyIntro,
      for (final (title, lines) in privacySections) ...[title, for (final l in lines) l.startsWith('• ') ? l.substring(2) : l],
    ]);
    expect(arabic, contains('آخر تحديث: $privacyUpdated<'));
  });

  test('the English half has the same sections and lists', () {
    final english = page.substring(page.indexOf('<section lang="en">'));
    int count(String html, String tag) => '<$tag>'.allMatches(html).length;
    for (final tag in ['h2', 'li']) {
      expect(count(english, tag), count(arabic, tag), reason: tag);
    }
    expect(count(arabic, 'h2'), privacySections.length);
    expect(english, contains(contactEmail));
  });
}
