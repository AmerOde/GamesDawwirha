import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/music.dart';
import 'package:majlis/core/sfx.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/widgets/music_spot.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fonts.dart';
import 'party_helpers.dart';

/// Writes down what a loudspeaker would do.
class _Speaker implements MusicPlayer {
  var volume = 1.0, playing = false, starts = 0;

  /// How often it began loud, not out of the silence.
  var bangs = 0;

  /// A browser says no.
  var refuses = false;

  /// As loud as it is heard.
  double get heard => playing ? volume : 0;

  @override
  Future<void> play() async {
    if (refuses) throw StateError('not allowed yet');
    if (volume > 0) bangs++;
    playing = true;
    starts++;
  }

  @override
  Future<void> pause() async => playing = false;

  @override
  Future<void> setVolume(double v) async => volume = v;
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Sfx.instance.mutedNotifier.value = false;
  });

  late _Speaker speaker;
  var opened = 0;

  Future<Music> music({Future<bool> Function()? othersPlay, bool needsTouch = false}) async {
    speaker = _Speaker();
    opened = 0;
    final m = Music(
      open: () async {
        opened++;
        return speaker;
      },
      othersPlay: othersPlay ?? () async => false,
      needsTouch: needsTouch,
    );
    addTearDown(m.dispose);
    addTearDown(() => expect(speaker.bangs, 0));
    await m.init();
    return m;
  }

  testWidgets('comes in softly once it may, and goes the same way', (tester) async {
    final m = await music();
    await wait(tester, 2);
    expect((speaker.playing, opened), (false, 0), reason: 'the entrance first, and nothing is loaded for it');

    m.begin();
    await tester.pump();
    final climb = <double>[];
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      climb.add(speaker.heard);
    }
    expect(climb.first, inInclusiveRange(.01, .2));
    expect(climb, [...climb]..sort());
    expect(climb.last, 1);

    m.want('a question', MusicLevel.none);
    await tester.pump(const Duration(milliseconds: 100));
    expect(speaker.heard, inInclusiveRange(.5, .95));
    await tester.pump(const Duration(milliseconds: 600));
    expect((speaker.playing, speaker.volume), (false, 0.0));

    m.leave('a question');
    await wait(tester, 1);
    expect((speaker.heard, speaker.starts, opened), (1, 2, 1));
  });

  testWidgets('back and forth in a hurry it ends where the last one wants it', (tester) async {
    final m = await music();
    m.begin();
    for (final level in [MusicLevel.none, MusicLevel.low, MusicLevel.none, MusicLevel.full, MusicLevel.none]) {
      m.want('a', level);
      await tester.pump(const Duration(milliseconds: 70));
    }
    await wait(tester, 1);
    expect(speaker.playing, isFalse);
    m.want('b', MusicLevel.low);
    await wait(tester, 1);
    expect(speaker.heard, MusicLevel.low.volume);
  });

  testWidgets('the mute button, its own switch, and whoever comes back to them', (tester) async {
    final m = await music();
    m.begin();
    await wait(tester, 1);
    Sfx.instance.mutedNotifier.value = true;
    await wait(tester, 1);
    expect(speaker.playing, isFalse);
    m.enabled.value = false;
    Sfx.instance.mutedNotifier.value = false;
    await wait(tester, 1);
    expect(speaker.playing, isFalse);
    await m.enable(true);
    await wait(tester, 1);
    expect(speaker.heard, 1);
  });

  testWidgets('switched off it stays off at the next start', (tester) async {
    SharedPreferences.setMockInitialValues({'music_v1': false});
    final m = await music();
    m.begin();
    await wait(tester, 1);
    expect((m.enabled.value, opened), (false, 0));
  });

  testWidgets('another app in front: silent at once, and back with the game', (tester) async {
    final m = await music();
    m.begin();
    await wait(tester, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(speaker.playing, isTrue, reason: 'only something over the game');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(speaker.playing, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    m.want('a poster', MusicLevel.low);
    await tester.binding.delayed(const Duration(seconds: 5));
    expect(speaker.playing, isFalse);
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await wait(tester, 1);
    expect(speaker.heard, MusicLevel.low.volume);
  });

  testWidgets('whoever has music on already keeps theirs', (tester) async {
    var theirs = true;
    final m = await music(othersPlay: () async => theirs);
    m.begin();
    await wait(tester, 2);
    expect((speaker.playing, opened), (false, 0));
    theirs = false;
    m.want('the next screen', MusicLevel.low);
    await wait(tester, 1);
    expect(speaker.heard, MusicLevel.low.volume);
  });

  testWidgets('a page in a browser waits for a touch, and tries again when it is refused', (tester) async {
    final m = await music(needsTouch: true);
    await tester.pumpWidget(const SizedBox.expand());
    m.begin();
    await wait(tester, 1);
    expect(opened, 0);
    speaker.refuses = true;
    await tester.tapAt(const Offset(50, 50));
    await wait(tester, 1);
    expect((speaker.playing, opened), (false, 1));
    speaker.refuses = false;
    await tester.tapAt(const Offset(50, 50));
    await wait(tester, 1);
    expect((speaker.heard, opened), (1, 1));
  });

  testWidgets('the screen that came last decides, and a show comes first', (tester) async {
    MusicLevel now() => Music.instance.level;
    Future<void> show(Widget child) => tester.pumpWidget(Directionality(textDirection: TextDirection.rtl, child: child));
    expect(now(), MusicLevel.full);
    await show(const MusicSpot(MusicLevel.low, child: SizedBox()));
    expect(now(), MusicLevel.low);
    await show(
      const MusicSpot(
        MusicLevel.low,
        child: MusicSpot(MusicLevel.full, after: Duration(seconds: 3), child: SizedBox()),
      ),
    );
    expect(now(), MusicLevel.none);
    await wait(tester, 2);
    expect(now(), MusicLevel.none);
    await wait(tester, 1);
    expect(now(), MusicLevel.full);
    await show(const MusicSpot(MusicLevel.none, child: SizedBox()));
    expect(now(), MusicLevel.none);
    await show(const SizedBox());
    expect(now(), MusicLevel.full);
  });

  testWidgets('in a night there is music while the phone goes round, and none to think, to vote or in a show', (tester) async {
    final party = Party(tester, RoundType.trivia);
    await party.begin();
    final heard = <GamePhase, Set<MusicLevel>>{};
    for (var steps = 0; !heard.containsKey(GamePhase.finished); steps++) {
      expect(steps, lessThan(60));
      await wait(tester, 1);
      heard.putIfAbsent(party.state!.phase, () => {}).add(Music.instance.level);
      switch (party.state!.phase) {
        case GamePhase.roundIntro:
          party.game.beginRound();
        case GamePhase.passPhone:
          party.game.beginTurn();
        case GamePhase.turn:
          party.game
            ..recordTrivia(correct: true, secondsLeft: 9, millis: 6000)
            ..endTurn();
        case GamePhase.roundScores:
          party.game.afterScores();
        default:
          if (party.state!.phase != GamePhase.finished) party.game.nextRound();
      }
    }
    expect(heard, {
      GamePhase.roundIntro: {MusicLevel.low},
      GamePhase.passPhone: {MusicLevel.low},
      GamePhase.turn: {MusicLevel.none},
      GamePhase.roundScores: {MusicLevel.low},
      GamePhase.wheel: {MusicLevel.none},
      GamePhase.duel: {MusicLevel.none},
      GamePhase.finished: {MusicLevel.none},
    });
    await wait(tester, 9);
    expect(Music.instance.level, MusicLevel.low, reason: 'the drum and the winner had the stage first');
    await party.close();
    expect(Music.instance.level, MusicLevel.full);
  });
}
