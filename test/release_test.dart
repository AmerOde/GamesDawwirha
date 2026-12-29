import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/content_file.dart';
import 'package:majlis/content/packs.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/content/release/content_bundle.dart';
import 'package:majlis/content/release/content_control.dart';
import 'package:majlis/content/release/rehearse.dart';
import 'package:majlis/content/release/release.dart';
import 'package:majlis/content/release/release_store.dart';
import 'package:majlis/content/release/shelf.dart';
import 'package:majlis/content/release/shelf_files.dart';
import 'package:majlis/core/nav.dart';
import 'package:majlis/core/remote_control.dart';
import 'package:majlis/core/telemetry.dart';
import 'package:majlis/core/version.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'content_helpers.dart';

/// Releases that went out, and what a phone asked for.
class Releases implements ReleaseSource {
  final _all = <int, (Release, Map<String, String>)>{};
  final files = <String, Uint8List>{};
  final asked = <String>[];

  /// Nobody answers while this is set.
  Exception? trouble;

  /// The app's own content with [changed] in it goes out as [number]. Without
  /// [along] the changed texts are not in the release itself.
  Release publish(int number, {Map<String, Object> changed = const {}, bool along = false, String app = '0', int format = contentFormat}) {
    final all = {
      for (final MapEntry(key: name, :value) in allContent().entries) '$contentDir/$name': utf8.encode(jsonEncode(value)),
      for (final MapEntry(key: path, :value) in changed.entries) path: value is Uint8List ? value : utf8.encode(jsonEncode(value)),
    };
    for (final bytes in all.values) {
      files[shaOf(bytes)] = bytes;
    }
    final release = Release(number: number, app: app, format: format, files: {for (final MapEntry(key: path, :value) in all.entries) path: shaOf(value)});
    _all[number] = (
      release,
      {
        if (along)
          for (final path in changed.keys) release.files[path]!: utf8.decode(all[path]!),
      },
    );
    return release;
  }

  @override
  Future<(Release, Map<String, String>)?> release(int number) async {
    asked.add('release $number');
    if (trouble case final e?) throw e;
    return _all[number];
  }

  @override
  Future<Uint8List?> file(String sha) async {
    asked.add('file');
    if (trouble case final e?) throw e;
    return files[sha];
  }
}

/// The console, with nothing in it but the number of a release.
class Console implements RemoteSource {
  Console(int release) : _values = {'content_release': '$release'};
  Map<String, String> _values;
  final _changes = StreamController<void>.broadcast();

  void ask(int release) {
    _values = {'content_release': '$release'};
    _changes.add(null);
  }

  @override
  Future<Map<String, String>> fetch() async => _values;
  @override
  Stream<void> get changes => _changes.stream;
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Errors errors;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Telemetry.plug(errors = Errors());
  });
  tearDown(Telemetry.unplug);

  const packs = '$contentDir/packs.json', trivia = '$contentDir/trivia_youth.json';

  /// The cards, with another name for the base one.
  Map<String, dynamic> cardsNamed(String name) {
    final j = contentFile('packs.json').json;
    j.objects('items').firstWhere((c) => c['id'] == 'base')['name'] = name;
    return j;
  }

  test('the files are known by what is in them, however they are laid out', () {
    const loose = '{\n  "a": "b  \\" c : {",\r\n\t"n": [1, 2.50, true]\n}\n', tight = '{"a":"b  \\" c : {","n":[1,2.50,true]}';
    expect(minified(loose), tight);
    expect(minified(tight), tight);
    expect(utf8.decode(packed('x.json', utf8.encode(loose))), tight);
    expect(packed('x.webp', utf8.encode(loose)), utf8.encode(loose));
    for (final name in allContent().keys) {
      expect(jsonDecode(minified(File('$contentDir/$name').readAsStringSync())), contentFile(name).json, reason: name);
    }
    expect(shaOf(utf8.encode('abc')), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
  });

  test('a release brings content and nothing else', () {
    final sha = shaOf(const [1]);
    Release read(Map<String, Object?> change) => Release.fromJson({
      'number': 3,
      'format': 1,
      'app': '1.0',
      'files': {packs: sha},
      ...change,
    });
    expect((read({}).number, read({}).playsHere), (3, true));
    expect(read({'app': '99'}).playsHere, isFalse);
    expect(read({'format': 2}).playsHere, isFalse);
    for (final wrong in <Map<String, Object?>>[
      {'files': <String, String>{}},
      {
        'files': {'assets/fonts/Tajawal-Bold.ttf': sha},
      },
      {
        'files': {'AssetManifest.bin': sha},
      },
      {
        'files': {packs: 'abc'},
      },
      {'app': 'new'},
      {'app': null},
    ]) {
      expect(() => read(wrong), throwsFormatException, reason: '$wrong');
    }
  });

  group('the shelf', () {
    late Directory folder;
    setUp(() => folder = Directory.systemTemp.createTempSync('shelf'));
    tearDown(() => folder.deleteSync(recursive: true));

    for (final (name, open) in [('in memory', MemoryShelf.new), ('on the disk', () => FileShelf(() async => Directory('${folder.path}/content')))]) {
      test('$name keeps files by their names, and lets go of the rest', () async {
        final shelf = open();
        final (a, b) = (Uint8List.fromList([1, 2]), Uint8List.fromList([3]));
        expect(await shelf.read('a'), isNull);
        await shelf.write('a', a);
        await shelf.write('b', b);
        await shelf.write('b', a);
        expect([await shelf.read('a'), await shelf.read('b')], [a, a]);
        await shelf.keepOnly({'b', 'c'});
        expect([await shelf.read('a'), await shelf.read('b')], [null, a]);
      });
    }

    test('half a file is no file', () async {
      final shelf = FileShelf(() async => folder);
      File('${folder.path}/a.part').writeAsBytesSync([1]);
      expect(await shelf.read('a'), isNull);
      await shelf.keepOnly({});
      expect(folder.listSync(), isEmpty);
    });
  });

  group('the phone', () {
    late Releases releases;
    late MemoryShelf shelf;
    setUp(() {
      releases = Releases();
      shelf = MemoryShelf();
    });

    /// Starts the app on a phone that has what earlier launches left. Without
    /// a [console] nobody can be asked.
    Future<ProviderContainer> launch([Console? console, int? tried]) async {
      final box = ProviderContainer(
        overrides: [
          remoteStoreProvider.overrideWithValue(await RemoteStore.load()),
          releaseStoreProvider.overrideWithValue(await ReleaseStore.load()),
          shelfProvider.overrideWithValue(shelf),
          if (tried != null) triedReleaseProvider.overrideWithValue(tried),
        ],
      );
      addTearDown(box.dispose);
      box.listen(contentProvider, (_, _) {});
      if (console != null) {
        await box.read(remoteProvider.notifier).follow(console);
        await box.read(contentProvider.notifier).follow(releases, rehearse: rehearse);
      }
      return box;
    }

    int number(ProviderContainer box) => box.read(contentProvider).number;
    Future<String> baseName(ProviderContainer box) async => (await box.read(packsProvider.future)).firstWhere((p) => p.id == 'base').name;

    test('plays the app’s own content until the console names a release', () async {
      releases.publish(1, changed: {packs: cardsNamed('جديدة')});
      final console = Console(0);
      final box = await launch(console);
      expect([number(box), await baseName(box), releases.asked], [0, 'الأساسية', <String>[]]);

      console.ask(1);
      await pumpEventQueue(times: 2000);
      expect((number(box), await baseName(box)), (1, 'جديدة'));
      expect(releases.asked, ['release 1', 'file'], reason: 'only the file that is not in the app');
      expect(errors.where, isEmpty);
    });

    test('what comes along in the release is not asked for again', () async {
      releases.publish(1, along: true, changed: {packs: cardsNamed('جديدة'), trivia: contentFile('trivia_jordan.json').json..remove('pack')});
      final box = await launch(Console(1));
      expect(
        [number(box), releases.asked],
        [
          1,
          ['release 1'],
        ],
      );
    });

    test('has it at the next launch, without asking and without a signal', () async {
      releases.publish(4, changed: {packs: cardsNamed('جديدة')});
      await launch(Console(4));
      releases.asked.clear();
      final offline = await launch();
      expect((number(offline), await baseName(offline)), (4, 'جديدة'));
      final online = await launch(Console(4));
      expect([number(online), releases.asked], [4, <String>[]]);
    });

    test('goes back at once, to the one before or to the app’s own', () async {
      releases
        ..publish(1, changed: {packs: cardsNamed('أولى')})
        ..publish(2, changed: {packs: cardsNamed('ثانية')});
      final console = Console(1);
      final box = await launch(console);
      console.ask(2);
      await pumpEventQueue(times: 2000);
      expect(await baseName(box), 'ثانية');
      releases
        ..asked.clear()
        ..trouble = Exception('no signal');
      console.ask(1);
      await pumpEventQueue(times: 2000);
      expect((number(box), await baseName(box)), (1, 'أولى'));
      console.ask(0);
      await pumpEventQueue(times: 2000);
      expect((number(box), await baseName(box)), (0, 'الأساسية'));
      expect(releases.asked, isEmpty);
    });

    test('keeps two releases, not all there ever were', () async {
      final console = Console(1);
      for (var n = 1; n <= 4; n++) {
        releases.publish(n, changed: {packs: cardsNamed('رقم $n')});
      }
      final box = await launch(console);
      for (var n = 2; n <= 4; n++) {
        console.ask(n);
        await pumpEventQueue(times: 2000);
      }
      expect(number(box), 4);
      expect(shelf.files.length, allContent().length + 1, reason: 'the two differ in one file');
    });

    test('nothing changes under those who are playing', () async {
      releases.publish(1, changed: {packs: cardsNamed('جديدة')});
      final console = Console(0);
      final box = await launch(console);
      final home = box.read(homeWatchProvider).atHome;
      home.value = false;
      console.ask(1);
      await pumpEventQueue(times: 2000);
      expect((number(box), releases.asked.first), (0, 'release 1'), reason: 'here, but not yet played');
      home.value = true;
      expect(number(box), 1);
      expect(await baseName(box), 'جديدة');

      // Taken back before its turn came: it never does.
      home.value = false;
      console.ask(0);
      await pumpEventQueue(times: 2000);
      console.ask(1);
      await pumpEventQueue(times: 2000);
      home.value = true;
      expect(number(box), 1);
    });

    for (final (what, spoil) in <(String, void Function(Releases))>[
      ('was never there', (_) {}),
      ('has a file that is missing', (r) => r.files.remove(r.publish(2, changed: {packs: cardsNamed('x')}).files[packs])),
      ('has a file that is something else', (r) => r.files[r.publish(2, changed: {packs: cardsNamed('x')}).files[packs]!] = utf8.encode('{"items":[]}')),
      (
        'is not a game',
        (r) => r.publish(
          2,
          changed: {
            packs: {'items': <Object>[]},
          },
        ),
      ),
      ('has no puzzles', (r) => r.publish(2, changed: {'$contentDir/daily_base.json': <String, Object>{}})),
    ]) {
      test('a release that $what is passed over, and we hear of it', () async {
        releases.publish(1, changed: {packs: cardsNamed('أولى')});
        spoil(releases);
        final console = Console(1);
        final box = await launch(console);
        console.ask(2);
        await pumpEventQueue(times: 2000);
        expect((number(box), await baseName(box)), (1, 'أولى'));
        expect(errors.where.last, 'release 2');
        expect(box.read(contentProvider.notifier).refused, isTrue);

        final before = releases.asked.length;
        binding
          ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
          ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await pumpEventQueue(times: 200);
        expect(releases.asked, hasLength(before), reason: 'it is not asked for over and over');
        console.ask(1);
        await pumpEventQueue(times: 200);
        expect((number(box), box.read(contentProvider.notifier).refused), (1, false));
      });
    }

    test('a release for another version of the app is passed over quietly', () async {
      releases
        ..publish(2, app: '99', changed: {packs: cardsNamed('x')})
        ..publish(3, format: contentFormat + 1, changed: {packs: cardsNamed('x')});
      for (final n in [2, 3]) {
        final box = await launch(Console(n));
        expect(
          [number(box), errors.where, releases.asked],
          [
            0,
            <String>[],
            ['release $n'],
          ],
        );
        releases.asked.clear();
      }
    });

    testWidgets('without a signal it goes on with what it has, and asks again later and later', (tester) async {
      releases
        ..publish(1, along: true, changed: {packs: cardsNamed('جديدة')})
        ..trouble = Exception('no signal');
      final console = Console(1);
      final box = (await tester.runAsync(() async {
        final box = await launch();
        await box.read(remoteProvider.notifier).follow(console);
        return box;
      }))!;
      // Followed in here, so that the waits are on the clock that is turned below.
      unawaited(box.read(contentProvider.notifier).follow(releases, rehearse: rehearse));
      Future<int> askedAfter(int minutes) async {
        final before = releases.asked.length;
        await tester.pump(Duration(minutes: minutes));
        return releases.asked.length - before;
      }

      await tester.pump();
      expect(
        [number(box), releases.asked, errors.where],
        [
          0,
          ['release 1'],
          <String>[],
        ],
      );
      expect(
        [
          for (final minutes in [1, 1, 1, 4, 8, 16, 32, 60, 60]) await askedAfter(minutes),
        ],
        [1, 0, 1, 1, 1, 1, 1, 1, 1],
      );

      releases.trouble = null;
      await tester.pump(const Duration(hours: 1));
      // What is left to do reads the app's own files, in real time.
      for (var i = 0; i < 200 && number(box) == 0; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump();
      }
      expect((number(box), errors.where.isEmpty), (1, true));
      box.dispose();
    });

    test('a file that got lost on the phone brings the app’s own content back, whole, and then the release', () async {
      final release = releases.publish(3, changed: {packs: cardsNamed('جديدة'), trivia: contentFile('trivia_jordan.json').json..remove('pack')});
      await launch(Console(3));
      for (final spoil in <void Function()>[
        () => shelf.files.remove(release.files[trivia]),
        () => shelf.files[release.files[trivia]!] = Uint8List.fromList([1, 2, 3]),
      ]) {
        spoil();
        releases.asked.clear();
        final offline = await launch();
        expect(await baseName(offline), 'الأساسية', reason: 'never half of one and half of the other');
        expect(number(offline), 0);
        expect(errors.where.last, 'release 3 on the phone');
        final online = await launch(Console(3));
        expect(
          [number(online), await baseName(online), releases.asked],
          [
            3,
            'جديدة',
            ['file'],
          ],
        );
      }
    });

    test('a new version of the app tries again what the old one had tried', () async {
      final release = releases.publish(3, changed: {packs: cardsNamed('جديدة')});
      await launch(Console(3));
      final phone = await SharedPreferences.getInstance();
      final note = jsonDecode(phone.getString('content_v1')!) as Map<String, dynamic>;
      expect((note['inUse'], ((note['releases'] as List).single as Map)['by']), (3, appVersion));
      ((note['releases'] as List).single as Map)['by'] = '0.9';
      await phone.setString('content_v1', jsonEncode(note));
      releases.asked.clear();
      expect(number(await launch()), 0);
      expect([number(await launch(Console(3))), releases.asked], [3, <String>[]], reason: 'all of it is here');
      expect(release.files, hasLength(allContent().length));
    });

    test('a release that is tried out is played whatever the console says, and leaves nothing behind', () async {
      releases.publish(7, changed: {packs: cardsNamed('تجربة')});
      final box = ProviderContainer(overrides: [triedReleaseProvider.overrideWithValue(7)]);
      addTearDown(box.dispose);
      await box.read(remoteProvider.notifier).follow(Console(2));
      await box.read(contentProvider.notifier).follow(releases, rehearse: rehearse);
      expect((number(box), await baseName(box)), (7, 'تجربة'));
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    });

    test('a new pack comes with its questions and its pictures', () async {
      final art = Uint8List.fromList([1, 2, 3]);
      final cards = contentFile('packs.json').json;
      (cards['items'] as List).add({
        'id': 'eid',
        'name': 'العيد',
        'emoji': '🎊',
        'art': 'assets/images/packs/eid.webp',
        'state': 'on',
        'has': ['who'],
        'line': 'كل عام وأنتم بخير',
      });
      releases.publish(
        1,
        changed: {
          packs: cards,
          '$contentDir/who_eid.json': {
            'items': [
              {'id': 'ew01', 'text': 'مين أكثر واحد يجمع عيديات؟', 'family': true},
            ],
          },
          'assets/images/packs/eid.webp': art,
        },
      );
      final box = await launch(Console(1));
      final eid = (await box.read(packsProvider.future)).firstWhere((p) => p.id == 'eid');
      expect((eid.on, eid.art), (true, 'assets/images/packs/eid.webp'));
      final bank = await box.read(questionBankProvider.future);
      expect(bank.of(ContentKind.who).where((q) => q.pack == 'eid').single.text, 'مين أكثر واحد يجمع عيديات؟');
      final ContentBundle files = box.read(contentProvider);
      expect((files.has(eid.art!), files.has('assets/images/rounds/round_trivia.webp')), (true, false));
      expect(Uint8List.sublistView(await files.load(eid.art!)), art);
      expect((await files.load('assets/images/rounds/round_trivia.webp')).lengthInBytes, File('assets/images/rounds/round_trivia.webp').lengthSync());
    });
  });

  testWidgets('home is the first screen, a moment after the last one closed', (tester) async {
    final watch = HomeWatch();
    late BuildContext first;
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [watch],
        home: Builder(builder: (context) => Text('${first = context}')),
      ),
    );
    expect(watch.atHome.value, isTrue);
    unawaited(pushScreen(first, const SizedBox()));
    expect(watch.atHome.value, isFalse);
    await tester.pump(const Duration(seconds: 1));
    Navigator.of(first).pop();
    expect(watch.atHome.value, isFalse, reason: 'the other one is still on its way out');
    await tester.pump(const Duration(milliseconds: 500));
    unawaited(pushScreen(first, const SizedBox()));
    await tester.pump(const Duration(seconds: 2));
    expect(watch.atHome.value, isFalse);
    Navigator.of(first).popUntil((r) => r.isFirst);
    await tester.pump(const Duration(seconds: 1));
    expect(watch.atHome.value, isTrue);
    await tester.pumpWidget(const SizedBox());
    watch.dispose();
  });
}
