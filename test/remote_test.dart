import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/remote.dart';
import 'package:majlis/core/remote_control.dart';
import 'package:majlis/core/saves.dart';
import 'package:majlis/core/telemetry.dart';
import 'package:majlis/core/version.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/harbouq/harbouq_game.dart';
import 'package:majlis/solo/solo_game.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'content_helpers.dart';

/// Everything with a switch. A round of the evening against سلّوم that a سهرة
/// has too goes by that one's.
final switches = <Switchable>[
  ...Part.values,
  ...RoundType.values,
  ...HarbouqGame.values,
  ...SoloRound.values.where((s) => !RoundType.values.any((t) => t.switchName == s.switchName)),
];

/// The console as a test wants it: what it says, or the reason it can't.
class Console implements RemoteSource {
  Console([this.values = const {}]);
  Map<String, String> values;
  Object? trouble;
  int asked = 0;
  final _changes = StreamController<void>.broadcast();

  @override
  Future<Map<String, String>> fetch() async {
    asked++;
    if (trouble case final t?) throw t;
    return values;
  }

  void change(Map<String, String> now) {
    values = now;
    _changes.add(null);
  }

  @override
  Stream<void> get changes => _changes.stream;
}

void main() {
  late Errors errors;
  setUp(() => Telemetry.plug(errors = Errors()));
  tearDown(Telemetry.unplug);

  String event({String from = '2027-02-08T00:00:00+03:00', String to = '2027-03-10T00:00:00+03:00', Object? xp = 2}) =>
      jsonEncode({'title': 'رمضان مبارك', 'emoji': '🌙', 'line': 'باقة رمضان وخبرة مضاعفة', 'from': from, 'to': to, 'pack': 'ramadan', 'xp': xp});
  String closed(String from, String to) => jsonEncode({'line': 'نرتّب المجلس', 'from': from, 'to': to});

  /// At this moment.
  T at<T>(String time, T Function() look) => withClock(Clock.fixed(DateTime.parse(time)), look);

  group('the values', () {
    test('with nothing from afar the game is as it was built', () {
      for (final r in [const Remote(), Remote.read(const {})]) {
        expect({for (final d in Dial.values) d: r[d]}, {for (final d in Dial.values) d: d.usual});
        expect(switches.where((s) => !r.isOn(s)), isEmpty);
        expect((r.release, r.packsOff.length, r.featuredPack, r.country, r.updateLink), (0, 0, null, null, null));
        expect((r.tooOld, r.event, r.maintenance, r.xpTimes), (false, null, null, 1));
      }
      expect(errors.where, isEmpty);
    });

    test('a switch goes off with false, and with nothing else', () {
      final r = Remote.read({
        RoundType.fingers.switchName: 'false',
        Part.online.switchName: ' FALSE ',
        HarbouqGame.liar.switchName: 'true',
        Part.daily.switchName: 'off',
      });
      expect(switches.where((s) => !r.isOn(s)), [Part.online, RoundType.fingers]);
    });

    test('a number is taken in its range only, and one mistake is only that one', () {
      final r = Remote.read({'trivia_seconds': '20', 'rounds_long': '11', 'rounds_short': '4.5', 'xp_daily': 'كثير', 'content_release': '7', 'xp_duel': '-1'});
      expect((r[Dial.triviaSeconds], r.release), (20, 7));
      for (final d in [Dial.longRounds, Dial.shortRounds, Dial.xpDaily, Dial.xpDuel]) {
        expect(r[d], d.usual, reason: d.key);
      }
      expect(errors.where, unorderedEquals(['remote rounds_long', 'remote rounds_short', 'remote xp_daily', 'remote xp_duel']));
    });

    test('the texts', () {
      final r = Remote.read({'packs_off': 'ramadan، football,  jordan ', 'featured_pack': ' youth ', 'country': 'sa', 'update_link': 'https://example.com/x'});
      expect(r.packsOff, {'ramadan', 'football', 'jordan'});
      expect((r.featuredPack, r.country, '${r.updateLink}'), ('youth', 'SA', 'https://example.com/x'));
      expect(Remote.read({'update_link': 'javascript:alert(1)'}).updateLink, isNull);
      expect(Remote.read({'event': '{}', 'maintenance': '{}', 'packs_off': ''}).event, isNull);
      expect(errors.where, ['remote update_link']);
    });

    test('an event is on from its first moment to its last, the same everywhere', () {
      final r = Remote.read({'event': event()});
      expect(at('2027-02-07T20:59:59Z', () => r.event), isNull);
      expect(at('2027-02-07T21:00:00Z', () => (r.event!.title, r.event!.pack, r.xpTimes)), ('رمضان مبارك', 'ramadan', 2));
      expect(at('2027-03-09T20:59:59Z', () => r.xpTimes), 2);
      expect(at('2027-03-09T21:00:00Z', () => (r.event, r.xpTimes)), (null, 1));
    });

    test('an event that makes no sense is not there', () {
      for (final bad in [
        event(from: '2027-02-08T00:00:00'),
        event(to: '2027-02-01T00:00:00+03:00'),
        event(xp: 50),
        event(xp: '2'),
        '{"title":"رمضان"}',
        'رمضان',
        '[]',
      ]) {
        expect(at('2027-02-20T12:00:00Z', () => Remote.read({'event': bad}).event), isNull, reason: bad);
      }
      expect(errors.where, List.filled(7, 'remote event'));
    });

    test('the game closes and opens again by itself, and never for long', () {
      final r = Remote.read({'maintenance': closed('2027-01-05T08:00:00+03:00', '2027-01-05T10:00:00+03:00')});
      expect(at('2027-01-05T04:59:59Z', () => r.maintenance), isNull);
      expect(at('2027-01-05T05:00:00Z', () => r.maintenance!.line), 'نرتّب المجلس');
      expect(at('2027-01-05T06:59:59Z', () => r.maintenance!.line), 'نرتّب المجلس');
      expect(at('2027-01-05T07:00:00Z', () => r.maintenance), isNull);
      expect(errors.where, isEmpty);
      for (final bad in [
        closed('2027-01-05T08:00:00+03:00', '2028-01-05T10:00:00+03:00'),
        closed('2027-01-05T08:00:00+03:00', '2027-01-05T07:00:00+03:00'),
        '{"line":"نرجع","from":"2027-01-05T08:00:00+03:00"}',
      ]) {
        expect(at('2027-01-05T06:00:00Z', () => Remote.read({'maintenance': bad}).maintenance), isNull, reason: bad);
      }
      expect(errors.where, List.filled(3, 'remote maintenance'));
    });

    test('it knows when something is next going to begin or end', () {
      final r = Remote.read({'event': event(), 'maintenance': closed('2027-02-10T08:00:00+03:00', '2027-02-10T10:00:00+03:00')});
      for (final (now, next) in [
        ('2027-01-01T00:00:00Z', '2027-02-07T21:00:00Z'),
        ('2027-02-07T21:00:00Z', '2027-02-10T05:00:00Z'),
        ('2027-02-10T06:00:00Z', '2027-02-10T07:00:00Z'),
        ('2027-02-10T07:00:00Z', '2027-03-09T21:00:00Z'),
      ]) {
        expect(at(now, () => r.nextChange), DateTime.parse(next), reason: now);
      }
      expect(at('2027-03-09T21:00:00Z', () => r.nextChange), isNull);
      expect(const Remote().nextChange, isNull);
    });

    test('a version is too old below the least one', () {
      final parts = appVersion.split('.').map(int.parse).toList();
      final next = [parts[0], parts[1], parts[2] + 1].join('.');
      for (final (least, old) in [(appVersion, false), ('0.9', false), (next, true), ('${parts[0] + 1}', true), ('${parts[0]}.${parts[1] + 1}', true)]) {
        expect(Remote.read({'min_version': least}).tooOld, old, reason: least);
      }
      expect(Remote.read({'min_version': 'v2'}).tooOld, isFalse);
      expect(errors.where, ['remote min_version']);
    });
  });

  test('the app knows its own version', () {
    final version = RegExp(r'^version: (\S+)\+', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(appVersion, version, reason: 'lib/core/version.dart and pubspec.yaml change together');
  });

  group('tool/remote_config.json', () {
    final template = jsonDecode(File('tool/remote_config.json').readAsStringSync()) as Map<String, dynamic>;
    final all = {for (final g in (template['parameterGroups'] as Map).values) ...((g as Map)['parameters'] as Map).cast<String, Map<String, dynamic>>()};
    Object? usual(String key) => (all[key]!['defaultValue'] as Map)['value'];

    test('has everything the app asks for, and nothing else', () {
      expect(all.keys, unorderedEquals([for (final s in switches) s.switchName, for (final d in Dial.values) d.key, ...RemoteKeys.all]));
      expect({for (final s in switches) s.switchName}, hasLength(switches.length), reason: 'two things on one switch');
      expect(switches.whereType<SoloRound>(), [SoloRound.riddle, SoloRound.mind]);
    });

    test('starts out as the game was built', () {
      for (final s in switches) {
        expect((usual(s.switchName), all[s.switchName]!['valueType']), ('true', 'BOOLEAN'), reason: s.switchName);
      }
      for (final d in Dial.values) {
        expect((usual(d.key), all[d.key]!['valueType']), ('${d.usual}', 'NUMBER'), reason: d.key);
        expect(d.usual, inInclusiveRange(d.least, d.most), reason: d.key);
        expect(all[d.key]!['description'], contains('من ${d.least} لـ${d.most}؛'), reason: d.key);
      }
      final values = {
        for (final key in all.keys)
          if (usual(key) case final String v) key: v,
      };
      final r = Remote.read(values);
      expect((r.release, r.packsOff.length, r.tooOld, r.event, r.maintenance), (0, 0, false, null, null));
      expect(errors.where, isEmpty);
    });

    test('its examples work as they are', () {
      String example(String key) => RegExp(r'\{.*\}').firstMatch(all[key]!['description'] as String)!.group(0)!;
      expect(at('2027-02-20T12:00:00Z', () => Remote.read({'event': example('event')}).xpTimes), 2);
      expect(at('2027-01-05T06:00:00Z', () => Remote.read({'maintenance': example('maintenance')}).maintenance), isNotNull);
      expect(Remote.read({'packs_off': 'ramadan, football'}).packsOff, {'ramadan', 'football'});

      // Those in the guide too.
      final [event, maintenance] = [
        for (final m in RegExp('```json(.*?)```', dotAll: true).allMatches(File('docs/remote-guide.md').readAsStringSync())) m.group(1)!,
      ];
      expect(at('2027-02-20T12:00:00Z', () => Remote.read({'event': event}).event?.pack), 'ramadan');
      expect(at('2027-01-05T06:00:00Z', () => Remote.read({'maintenance': maintenance}).maintenance), isNotNull);
    });

    test('what it says fits the console, and every country has its condition', () {
      final groups = (template['parameterGroups'] as Map).values.cast<Map<String, dynamic>>();
      for (final text in [...groups.map((g) => g['description']), ...all.values.map((p) => p['description'])]) {
        expect((text as String).length, inInclusiveRange(1, 256), reason: text);
      }
      final conditions = {for (final c in (template['conditions'] as List).cast<Map<String, dynamic>>()) c['name'] as String: c['expression']};
      final countries = (all['country']!['conditionalValues'] as Map).cast<String, Map<String, dynamic>>();
      for (final MapEntry(key: name, :value) in countries.entries) {
        final code = value['value'] as String;
        expect(conditions[name], "device.country in ['${code.toLowerCase()}']", reason: name);
      }
      expect(conditions.keys.where((c) => c.startsWith('country_')), unorderedEquals(countries.keys));
    });
  });

  group('the phone', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    Future<ProviderContainer> launch(Map<String, Object> saved) async {
      SharedPreferences.setMockInitialValues(saved);
      final box = ProviderContainer(overrides: [remoteStoreProvider.overrideWithValue(await RemoteStore.load())]);
      addTearDown(box.dispose);
      return box;
    }

    Future<Map<String, Object>> kept() async {
      final phone = await SharedPreferences.getInstance();
      return {for (final k in phone.getKeys()) k: phone.get(k)!};
    }

    tearDown(() => SharedPreferences.setMockInitialValues({}));

    test('keeps the last values for when nobody answers', () async {
      final tonight = await launch({});
      expect(tonight.read(remoteProvider).isOn(RoundType.fingers), isTrue);
      await tonight.read(remoteProvider.notifier).follow(Console({'round_fingers': 'false', 'trivia_seconds': '20'}));
      expect(tonight.read(remoteProvider).isOn(RoundType.fingers), isFalse);

      final offline = await launch(await kept());
      Remote now() => offline.read(remoteProvider);
      expect((now().isOn(RoundType.fingers), now()[Dial.triviaSeconds]), (false, 20), reason: 'before anyone was asked');
      await offline.read(remoteProvider.notifier).follow(Console()..trouble = StateError('no net'));
      expect((now().isOn(RoundType.fingers), now()[Dial.triviaSeconds]), (false, 20));
    });

    test('forgets a value that was taken back', () async {
      final box = await launch({'remote_v1': '{"round_fingers":"false"}'});
      await box.read(remoteProvider.notifier).follow(Console());
      expect(box.read(remoteProvider).isOn(RoundType.fingers), isTrue);
      expect((await kept())[Save.remote.key], '{}');
    });

    test('hears of a change while the app is open, and asks again when it comes back', () async {
      final box = await launch({});
      final console = Console({'xp_daily': '40'});
      var changes = 0;
      box.listen(remoteProvider, (_, _) => changes++);
      await box.read(remoteProvider.notifier).follow(console);
      expect((box.read(remoteProvider)[Dial.xpDaily], changes, console.asked), (40, 1, 1));

      console.change({'xp_daily': '60'});
      await pumpEventQueue();
      expect((box.read(remoteProvider)[Dial.xpDaily], changes), (60, 2));

      for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        WidgetsBinding.instance.handleAppLifecycleStateChanged(state);
      }
      for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        WidgetsBinding.instance.handleAppLifecycleStateChanged(state);
      }
      await pumpEventQueue();
      expect(console.asked, 3);
      expect(changes, 2, reason: 'nothing new, nothing to rebuild');
    });

    testWidgets('says so when an event begins, and when it ends weeks later', (tester) async {
      String after(Duration d) => clock.now().add(d).toUtc().toIso8601String();
      final box = ProviderContainer(
        overrides: [
          remoteStoreProvider.overrideWithValue(
            RemoteStore.memory()..keep({'event': event(from: after(const Duration(hours: 1)), to: after(const Duration(days: 40)))}),
          ),
        ],
      );
      final heard = <String?>[];
      box.listen(remoteProvider, (_, r) => heard.add(r.event?.title), fireImmediately: true);
      await tester.pump(const Duration(minutes: 59));
      expect(heard, [null]);
      await tester.pump(const Duration(minutes: 2));
      expect(heard, [null, 'رمضان مبارك']);
      for (var day = 0; day < 39; day++) {
        await tester.pump(const Duration(days: 1));
      }
      expect(heard, hasLength(2));
      await tester.pump(const Duration(days: 1));
      expect(heard, [null, 'رمضان مبارك', null]);
      box.dispose();
    });

    test('starts as built when what it kept makes no sense', () async {
      final box = await launch({'remote_v1': '{"round_fingers":false}'});
      expect(box.read(remoteProvider).isOn(RoundType.fingers), isTrue);
      expect(errors.where, ['save remote_v1']);
    });
  });
}
