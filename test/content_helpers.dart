import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:majlis/content/content_file.dart';
import 'package:majlis/content/packs.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/core/telemetry.dart';

const contentDir = 'assets/content';

/// The app's own content files, some of them changed. A change of null takes
/// the file away.
class Files extends CachingAssetBundle {
  Files([this.changed = const {}]);
  final Map<String, String?> changed;

  @override
  Future<ByteData> load(String key) async {
    final file = File(key);
    final text = changed.containsKey(key) ? changed[key] : (file.existsSync() ? file.readAsStringSync() : null);
    if (text == null) throw FlutterError('Unable to load asset: "$key".');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(text)));
  }
}

/// The same files, each a moment on its way. Knows how many were on their way at the same time.
class SlowFiles extends Files {
  int _now = 0, most = 0;

  @override
  Future<ByteData> load(String key) async {
    most = max(most, ++_now);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    _now--;
    return super.load(key);
  }
}

/// Keeps where every reported error was.
class Errors implements TelemetrySink {
  final where = <String?>[];

  @override
  void error(Object error, StackTrace? stack, {required bool fatal, String? where}) => this.where.add(where);

  @override
  void event(String name, Map<String, Object> params) {}
}

/// One of the app's own content files.
ContentFile contentFile(String name) => ContentFile(name, jsonDecode(File('$contentDir/$name').readAsStringSync()) as Map<String, dynamic>);

/// The names of the files the packs and the daily puzzle play from.
List<String> contentFiles() => [for (final f in Directory(contentDir).listSync().whereType<File>()) f.uri.pathSegments.last]..sort();

/// All of the app's own content files by their names, read afresh.
Map<String, Map<String, dynamic>> allContent() => {
  for (final f in Directory(contentDir).listSync(recursive: true).whereType<File>())
    if (f.path.replaceAll(r'\', '/').split('$contentDir/').last case final name) name: contentFile(name).json,
};

/// The cards of the packs.
final packCards = [for (final j in contentFile('packs.json').json.objects('items')) ContentPack.fromJson(j)];

/// The app's own items of a kind, from every pack that has it.
List<T> itemsOf<T extends ContentItem>(ContentKind<T> kind) => [
  for (final pack in packCards)
    if (pack.has.contains(kind.file)) ...kind.read(contentFile('${kind.file}_${pack.id}.json'), pack.id),
];
