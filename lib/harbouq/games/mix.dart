import 'package:flutter/widgets.dart';

import '../../content/content_file.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import 'cipher.dart';
import 'eagle_eye.dart';
import 'liar.dart';
import 'safe.dart';
import 'threads.dart';
import 'witness.dart';

/// The games that run on the shared engine. The case files (HarbouqGame.mystery)
/// have screens of their own, so they are not listed here; the road and تحدي
/// الداهية are made of all of these.
const Map<HarbouqGame, GameSpec> gameSpecs = {
  HarbouqGame.eagleEye: EagleEyeSpec(),
  HarbouqGame.witness: WitnessSpec(),
  HarbouqGame.liar: LiarSpec(),
  HarbouqGame.safe: SafeSpec(),
  HarbouqGame.cipher: CipherSpec(),
  HarbouqGame.threads: ThreadsSpec(),
};

/// A challenge, with the game that draws it, the time there is for it, and what
/// it has to do with the case.
class MixItem extends HarbouqChallenge {
  MixItem(this.from, this.inner, {this.seconds = 0, this.intro});

  /// Reads one by the `type` that is written on it.
  factory MixItem.fromJson(Map<String, dynamic> j) {
    final game = HarbouqGame.byId(j['type'] as String? ?? ''), spec = gameSpecs[game];
    if (spec == null) throw FormatException('ما في لعبة اسمها "${j['type']}"');
    return MixItem(spec, spec.parse(j), seconds: j['seconds'] as int? ?? secondsFor[game]!, intro: j.containsKey('intro') ? j.text('intro') : null);
  }

  final GameSpec from;
  final HarbouqChallenge inner;

  /// 0 when there is no clock.
  final int seconds;

  /// What حربوق says when it begins; one of his usual lines when it is null.
  final String? intro;

  HarbouqGame get game => from.game;

  @override
  String get id => inner.id;
  @override
  String get explanation => inner.explanation;
  @override
  List<String> get hints => inner.hints;
  @override
  bool get hard => inner.hard;

  @override
  Map<String, dynamic> toJson() => {...inner.toJson(), 'intro': ?intro, if (seconds != secondsFor[game]) 'seconds': seconds};

  Widget build(BuildContext context, ChallengeHandle handle) => from.build(context, inner, handle);
}

/// The time for one challenge of a game, unless it says something else.
const secondsFor = {
  HarbouqGame.eagleEye: 75,
  HarbouqGame.witness: 80,
  HarbouqGame.liar: 90,
  HarbouqGame.safe: 180,
  HarbouqGame.cipher: 180,
  HarbouqGame.threads: 300,
};
