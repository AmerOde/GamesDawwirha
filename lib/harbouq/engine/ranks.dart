import 'package:flutter/foundation.dart';

import '../../widgets/portrait_frame.dart';

/// What a rank makes easier, from then on. Never where two are compared: not
/// against a friend, and not in the challenge of the day.
enum Perk {
  time('نفَس أطول', '15 ثانية زيادة على كل لغز'),
  spare('غلطة على البيت', 'غلطة مسموحة زيادة بكل لغز'),
  heart('القلب الرابع', 'قلب رابع بتحدي الداهية وبساحة التدريب'),
  lens('العدسة الأولى ببلاش', 'أول عدسة بكل محطة ما تنقّص نقاطك');

  const Perk(this.title, this.says);
  final String title, says;
}

/// The present that comes with a rank: lenses, a frame for a portrait, or
/// something that makes it easier.
@immutable
class Gift {
  const Gift.lenses(this.level, this.lenses) : frame = null, perk = null;
  const Gift.frame(this.level, PortraitFrame this.frame) : lenses = 0, perk = null;
  const Gift.perk(this.level, Perk this.perk) : lenses = 0, frame = null;

  /// The level it comes with.
  final int level;
  final int lenses;
  final PortraitFrame? frame;
  final Perk? perk;

  String get title => frame?.title ?? perk?.title ?? '$lenses عدسات';

  /// What it is good for.
  String get says => perk?.says ?? (frame != null ? 'البسه على صورتك بأي سهرة على هالجوال' : 'كل عدسة تلميح لما تعلق');
}

/// One for every level; after the last of them it is lenses each time.
const _gifts = [
  Gift.lenses(2, 3),
  Gift.frame(3, PortraitFrame.copper),
  Gift.perk(4, Perk.time),
  Gift.lenses(5, 4),
  Gift.frame(6, PortraitFrame.sadu),
  Gift.perk(7, Perk.spare),
  Gift.lenses(8, 5),
  Gift.frame(9, PortraitFrame.turquoise),
  Gift.perk(10, Perk.heart),
  Gift.lenses(11, 6),
  Gift.frame(12, PortraitFrame.stars),
  Gift.perk(13, Perk.lens),
  Gift.lenses(14, 7),
  Gift.frame(15, PortraitFrame.crown),
  Gift.lenses(16, 8),
  Gift.lenses(17, 8),
  Gift.frame(18, PortraitFrame.masked),
];

/// The last level that has a present of its own.
final lastGift = _gifts.last.level;

/// What comes with [level]; null for the first, which everybody has.
Gift? giftOf(int level) => level < 2 ? null : (level > lastGift ? Gift.lenses(level, 5) : _gifts.firstWhere((g) => g.level == level));

/// Everything that came with the levels up to [level].
Iterable<Gift> giftsUpTo(int level) => [for (var n = 2; n <= level; n++) giftOf(n)!];

/// The level [frame] comes with.
int levelOf(PortraitFrame frame) => _gifts.firstWhere((g) => g.frame == frame).level;
