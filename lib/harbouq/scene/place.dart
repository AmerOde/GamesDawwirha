import 'package:flutter/painting.dart';

import 'prop.dart';

/// A line on the ground of a place that things can stand on: [y] is how far
/// down it is, and they stand from [from] to [to] of the width.
typedef Line = ({double y, double from, double to});

/// Where a scene plays: a part of one of the painted backgrounds, with the
/// lines on its ground that things can stand on.
enum ScenePlace {
  majlis(
    'bg_eye_majlis',
    'المجلس',
    Alignment(0, .1),
    [(y: .57, from: .2, to: .8), (y: .77, from: .1, to: .9), (y: .96, from: .08, to: .92)],
    [
      Prop.dallah, Prop.finjan, Prop.incense, Prop.lantern, Prop.candle, Prop.books, Prop.radio, Prop.mantelClock, Prop.alarmClock, Prop.gift, //
      Prop.teddy, Prop.cat, Prop.football, Prop.drum, Prop.basket, Prop.watermelon, Prop.grapes, Prop.cherries, Prop.camera, Prop.envelope, //
      Prop.oldKey, Prop.topHat, Prop.magnifier, Prop.backpack, Prop.suitcase, Prop.pot, Prop.falcon, Prop.parrot, Prop.guitar, Prop.tulip,
    ],
  ),
  camp(
    'bg_eye_camp',
    'المخيّم',
    Alignment.center,
    [(y: .57, from: .47, to: .78), (y: .77, from: .09, to: .92), (y: .96, from: .22, to: .82)],
    [
      Prop.camel, Prop.sheep, Prop.goat, Prop.cactus, Prop.palm, Prop.falcon, Prop.dallah, Prop.finjan, Prop.basket, Prop.pot, Prop.drum, Prop.lantern, //
      Prop.car, Prop.backpack, Prop.suitcase, Prop.football, Prop.guitar, Prop.rooster, Prop.watermelon, Prop.camera, Prop.dog, Prop.radio, Prop.incense,
    ],
    sky: Rect.fromLTRB(.42, .07, .95, .22),
  ),
  fire(
    'bg_camp',
    'جلسة البر',
    Alignment(0, .1),
    [(y: .46, from: .36, to: .72), (y: .7, from: .22, to: .82), (y: .94, from: .09, to: .78)],
    [
      Prop.camel, Prop.sheep, Prop.goat, Prop.cactus, Prop.falcon, Prop.finjan, Prop.basket, Prop.pot, Prop.drum, Prop.backpack, Prop.suitcase, //
      Prop.football, Prop.guitar, Prop.rooster, Prop.watermelon, Prop.camera, Prop.dog, Prop.radio, Prop.incense, Prop.magnifier, Prop.oldKey, Prop.bicycle,
    ],
  ),
  courtyard(
    'bg_courtyard',
    'حوش البيت',
    Alignment(0, -.05),
    [(y: .57, from: .3, to: .72), (y: .76, from: .2, to: .88), (y: .95, from: .2, to: .9)],
    [
      Prop.bicycle, Prop.scooter, Prop.rooster, Prop.cat, Prop.football, Prop.basketball, Prop.basket, Prop.pot, Prop.tulip, Prop.radio, Prop.oldKey, //
      Prop.lantern, Prop.drum, Prop.watermelon, Prop.parrot, Prop.suitcase, Prop.backpack, Prop.teddy, Prop.gift, Prop.camera, Prop.books, //
      Prop.mantelClock, Prop.dallah, Prop.goat, Prop.cactus, Prop.envelope, Prop.guitar, Prop.candle,
    ],
  ),
  city(
    'bg_city',
    'الكورنيش',
    Alignment(0, .38),
    [(y: .66, from: .34, to: .88), (y: .81, from: .22, to: .86), (y: .96, from: .2, to: .92)],
    [
      Prop.bicycle, Prop.scooter, Prop.cart, Prop.dog, Prop.cat, Prop.football, Prop.basketball, Prop.suitcase, Prop.backpack, Prop.camera, Prop.gift, //
      Prop.guitar, Prop.trafficLight, Prop.radio, Prop.topHat, Prop.teddy, Prop.watermelon, Prop.books, Prop.alarmClock, Prop.basket, Prop.tulip, //
      Prop.parrot, Prop.magnifier, Prop.envelope, Prop.drum,
    ],
  ),
  room(
    'bg_majlis',
    'الديوانية',
    Alignment(0, .35),
    [(y: .42, from: .22, to: .8), (y: .67, from: .1, to: .86), (y: .93, from: .27, to: .8)],
    [
      Prop.finjan, Prop.incense, Prop.lantern, Prop.candle, Prop.books, Prop.radio, Prop.mantelClock, Prop.alarmClock, Prop.gift, Prop.teddy, Prop.cat, //
      Prop.football, Prop.drum, Prop.basket, Prop.watermelon, Prop.grapes, Prop.cookie, Prop.camera, Prop.envelope, Prop.oldKey, Prop.key, Prop.topHat, //
      Prop.magnifier, Prop.backpack, Prop.suitcase, Prop.pot, Prop.falcon, Prop.guitar, Prop.tulip, Prop.pen,
    ],
  ),
  stage(
    'bg_stage',
    'مسرح سلّوم',
    Alignment.bottomCenter,
    [(y: .47, from: .24, to: .76), (y: .565, from: .17, to: .83), (y: .95, from: .1, to: .9)],
    [
      Prop.dallah, Prop.oldKey, Prop.falcon, Prop.mantelClock, Prop.radio, Prop.lantern, Prop.incense, Prop.gift, Prop.topHat, Prop.drum, Prop.guitar, //
      Prop.camera, Prop.suitcase, Prop.books, Prop.alarmClock, Prop.teddy, Prop.envelope, Prop.magnifier, Prop.pot, Prop.parrot, Prop.candle,
    ],
  );

  const ScenePlace(this.file, this.title, this.part, this.lines, this.things, {this.sky});

  /// A picture in assets/images/backgrounds/.
  final String file;
  final String title;

  /// Which part of it is seen.
  final Alignment part;

  /// From the back to the front.
  final List<Line> lines;

  /// What may lie around there.
  final List<Prop> things;

  /// Where something may hang in the air.
  final Rect? sky;

  /// Width / height of what is seen.
  static const aspect = 1.6;

  String get asset => 'assets/images/backgrounds/$file.webp';

  /// How big something looks whose feet are at [y], next to one halfway in:
  /// what is further away is smaller.
  double nearness(double y) {
    final back = lines.first.y, front = lines.last.y;
    return .82 + .33 * ((y - back) / (front - back)).clamp(0, 1);
  }

  static ScenePlace of(String id) => values.asNameMap()[id] ?? (throw FormatException('ما في مكان اسمه "$id"'));
}
