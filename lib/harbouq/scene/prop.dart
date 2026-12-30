import 'dart:ui';

import '../../content/content_file.dart';

/// Where a thing is at home in a scene.
enum Home { ground, sky }

/// The little things that stand around in عالم حربوق's scenes, each with a
/// picture of its own in assets/images/harbouq/eye/. Their names are what the
/// games ask for («وين كانت الدلّة؟»).
enum Prop {
  airplane('✈️', 'الطيارة', 'طيارة', she: true, size: .135, box: Rect.fromLTRB(.03, .21, .96, .79), home: Home.sky, flips: true),
  alarmClock('⏰', 'المنبّه', 'منبّه', size: .1, box: Rect.fromLTRB(.11, .04, .89, .96), tilts: true, tints: true),
  backpack('🎒', 'شنطة الظهر', 'شنطة ظهر', she: true, size: .115, box: Rect.fromLTRB(.05, .04, .95, .96), tints: true),
  balloon('🎈', 'البالونة', 'بالونة', she: true, size: .12, box: Rect.fromLTRB(.19, .04, .81, .97), home: Home.sky, tints: true),
  basket('🧺', 'السلّة', 'سلّة', she: true, size: .115, box: Rect.fromLTRB(.04, .04, .96, .96), tilts: true),
  basketball('🏀', 'كورة السلّة', 'كورة سلّة', she: true, size: .092, box: Rect.fromLTRB(.04, .04, .96, .96)),
  bicycle('🚲', 'الدرّاجة', 'درّاجة', she: true, size: .155, box: Rect.fromLTRB(.03, .14, .97, .86), flips: true, tints: true),
  books('📚', 'رصّة الكتب', 'رصّة كتب', she: true, size: .11, box: Rect.fromLTRB(.04, .06, .97, .94), flips: true),
  building('🏢', 'العمارة', 'عمارة', she: true, size: .19, box: Rect.fromLTRB(.04, .06, .96, .94)),
  bus('🚌', 'الباص', 'باص', size: .175, box: Rect.fromLTRB(.04, .14, .97, .86), flips: true),
  cactus('🌵', 'الصبّارة', 'صبّارة', she: true, size: .13, box: Rect.fromLTRB(.04, .03, .95, .96)),
  camel('🐪', 'الجمل', 'جمل', size: .175, box: Rect.fromLTRB(.03, .07, .97, .93), flips: true),
  camera('📷', 'الكاميرا', 'كاميرا', she: true, size: .1, box: Rect.fromLTRB(.04, .14, .97, .86), tilts: true),
  campfire('🔥', 'شبّة النار', 'شبّة نار', she: true, size: .13, box: Rect.fromLTRB(.06, .04, .94, .96)),
  candle('🕯️', 'الشمعة', 'شمعة', she: true, size: .1, box: Rect.fromLTRB(.14, .03, .86, .97)),
  car('🚗', 'السيارة', 'سيارة', she: true, size: .165, box: Rect.fromLTRB(.03, .2, .97, .8), flips: true),
  cart('🛒', 'عربة التسوّق', 'عربة تسوّق', she: true, size: .125, box: Rect.fromLTRB(.04, .1, .97, .9), flips: true),
  cat('🐱', 'القطة', 'قطة', she: true, size: .11, box: Rect.fromLTRB(.09, .04, .91, .96), flips: true),
  cherries('🍒', 'الكرز', 'حبّة كرز', size: .09, box: Rect.fromLTRB(.07, .04, .93, .96), flips: true),
  cloud('☁️', 'الغيمة', 'غيمة', she: true, size: .14, box: Rect.fromLTRB(.03, .19, .96, .81), home: Home.sky),
  cookie('🍪', 'البسكوتة', 'بسكوتة', she: true, size: .088, box: Rect.fromLTRB(.04, .07, .97, .93)),
  cow('🐄', 'البقرة', 'بقرة', she: true, size: .155, box: Rect.fromLTRB(.03, .06, .97, .94), flips: true),
  dallah('🫖', 'الدلّة', 'دلّة', she: true, size: .125, box: Rect.fromLTRB(.05, .03, .95, .97), flips: true),
  dog('🐕', 'الكلب', 'كلب', size: .115, box: Rect.fromLTRB(.05, .04, .95, .96), flips: true),
  drum('🥁', 'الطبل', 'طبل', size: .118, box: Rect.fromLTRB(.03, .09, .96, .91), tilts: true, tints: true),
  envelope('✉️', 'الظرف', 'ظرف', size: .1, box: Rect.fromLTRB(.04, .17, .96, .83), tilts: true),
  falcon('🦅', 'الصقر', 'صقر', size: .13, box: Rect.fromLTRB(.12, .03, .88, .97), flips: true),
  finjan('☕', 'الفنجان', 'فنجان', size: .09, box: Rect.fromLTRB(.04, .09, .96, .91), tilts: true),
  football('⚽', 'كورة القدم', 'كورة قدم', she: true, size: .09, box: Rect.fromLTRB(.04, .04, .96, .96)),
  gift('🎁', 'الهدية', 'هدية', she: true, size: .112, box: Rect.fromLTRB(.05, .04, .95, .96), tints: true),
  goat('🐐', 'الماعز', 'ماعز', size: .135, box: Rect.fromLTRB(.07, .03, .93, .97), flips: true),
  grapes('🍇', 'العنب', 'عنقود عنب', size: .1, box: Rect.fromLTRB(.09, .04, .91, .96), tints: true),
  guitar('🎸', 'القيتار', 'قيتار', size: .13, box: Rect.fromLTRB(.09, .03, .91, .97), flips: true),
  incense('🪔', 'المبخرة', 'مبخرة', she: true, size: .118, box: Rect.fromLTRB(.17, .04, .83, .97)),
  key('🔑', 'المفتاح', 'مفتاح', size: .092, box: Rect.fromLTRB(.11, .04, .89, .96), flips: true),
  lantern('🏮', 'الفانوس', 'فانوس', size: .13, box: Rect.fromLTRB(.25, .03, .75, .97), tilts: true),
  magnifier('🔍', 'العدسة', 'عدسة', she: true, size: .1, box: Rect.fromLTRB(.05, .04, .94, .96), flips: true),
  mall('🏬', 'المول', 'مول', size: .19, box: Rect.fromLTRB(.03, .11, .97, .88)),
  mantelClock('🕰️', 'الساعة', 'ساعة', she: true, size: .115, box: Rect.fromLTRB(.04, .06, .96, .94), tilts: true),
  moon('🌙', 'الهلال', 'هلال', size: .1, box: Rect.fromLTRB(.04, .04, .96, .96), home: Home.sky, flips: true),
  mosque('🕌', 'المسجد', 'مسجد', size: .2, box: Rect.fromLTRB(.05, .03, .95, .96), flips: true),
  oldKey('🗝️', 'المفتاح القديم', 'مفتاح قديم', size: .1, box: Rect.fromLTRB(.06, .04, .94, .96), flips: true),
  palm('🌴', 'النخلة', 'نخلة', she: true, size: .19, box: Rect.fromLTRB(.03, .06, .97, .94)),
  parrot('🦜', 'الببغاء', 'ببغاء', size: .118, box: Rect.fromLTRB(.1, .03, .89, .96), flips: true),
  pen('🖋️', 'القلم', 'قلم', size: .092, box: Rect.fromLTRB(.09, .04, .91, .96), flips: true),
  pot('🏺', 'الجرّة', 'جرّة', she: true, size: .122, box: Rect.fromLTRB(.06, .04, .94, .97), tilts: true),
  puppy('🐶', 'الجرو', 'جرو', size: .11, box: Rect.fromLTRB(.04, .03, .96, .97), flips: true),
  radio('📻', 'الراديو', 'راديو', size: .118, box: Rect.fromLTRB(.04, .05, .97, .95), flips: true),
  rooster('🐓', 'الديك', 'ديك', size: .12, box: Rect.fromLTRB(.05, .04, .95, .97), flips: true),
  scooter('🛵', 'السكوتر', 'سكوتر', size: .14, box: Rect.fromLTRB(.04, .04, .96, .96), flips: true, tints: true),
  sheep('🐑', 'الخروف', 'خروف', size: .135, box: Rect.fromLTRB(.03, .08, .97, .92), flips: true),
  sparkle('🌟', 'اللمعة', 'لمعة', she: true, size: .09, box: Rect.fromLTRB(.04, .05, .96, .95), home: Home.sky),
  star('⭐', 'النجمة', 'نجمة', she: true, size: .088, box: Rect.fromLTRB(.04, .07, .96, .93), home: Home.sky),
  suitcase('🧳', 'شنطة السفر', 'شنطة سفر', she: true, size: .125, box: Rect.fromLTRB(.17, .04, .83, .96), tilts: true, tints: true),
  sun('☀️', 'الشمس', 'شمس', she: true, size: .11, box: Rect.fromLTRB(.03, .03, .97, .96), home: Home.sky),
  taxi('🚕', 'التاكسي', 'تاكسي', size: .165, box: Rect.fromLTRB(.04, .16, .97, .84), flips: true, tints: true),
  teddy('🧸', 'الدبدوب', 'دبدوب', size: .115, box: Rect.fromLTRB(.07, .04, .92, .97), tilts: true),
  tent('⛺', 'الخيمة', 'خيمة', she: true, size: .22, box: Rect.fromLTRB(.03, .14, .97, .86)),
  topHat('🎩', 'القبّعة', 'قبّعة', she: true, size: .108, box: Rect.fromLTRB(.03, .13, .96, .87), tilts: true),
  trafficLight('🚦', 'إشارة المرور', 'إشارة مرور', she: true, size: .15, box: Rect.fromLTRB(.2, .04, .8, .96)),
  tram('🚎', 'الترام', 'ترام', size: .175, box: Rect.fromLTRB(.03, .1, .97, .89), flips: true),
  tree('🌳', 'الشجرة', 'شجرة', she: true, size: .18, box: Rect.fromLTRB(.04, .04, .95, .96)),
  tulip('🌷', 'الوردة', 'وردة', she: true, size: .105, box: Rect.fromLTRB(.16, .04, .84, .96), tints: true),
  watermelon('🍉', 'البطيخة', 'بطيخة', she: true, size: .105, box: Rect.fromLTRB(.03, .1, .97, .91), flips: true);

  const Prop(
    this.emoji,
    this.title,
    this.one, {
    this.she = false,
    required this.size,
    required this.box,
    this.home = Home.ground,
    this.flips = false,
    this.tilts = false,
    this.tints = false,
  });

  final String emoji;

  /// «الدلّة», and «دلّة» after a number or «كم».
  final String title, one;

  /// «كانت الدلّة», not «كان».
  final bool she;

  /// How wide its picture is halfway into a scene, as a share of the scene.
  final double size;

  /// The part of its picture there is something on, from 0 to 1.
  final Rect box;
  final Home home;

  /// It can be seen that it faces the other way, that it leans over, that it
  /// has another color.
  final bool flips, tilts, tints;

  /// What its picture and the content files call it.
  String get id => _ids[index];

  String get asset => 'assets/images/harbouq/eye/eye_$id.webp';

  /// «alarmClock» is written as «alarm_clock».
  static final _ids = [for (final p in values) p.name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}')];

  static final _byId = {for (final p in values) p.id: p, for (final p in values) p.emoji: p};

  static Prop of(String id) => _byId[id] ?? (throw FormatException('ما في غرض اسمه "$id"'));

  /// The thing that [emoji] shows, if there is one: its picture says more than
  /// the letter does.
  static Prop? seen(String emoji) => _byId[emoji] ?? _byId['$emoji\uFE0F'];

  /// The thing under [key] in an item of a content file.
  static Prop read(Map<String, dynamic> j, String key) => of(j.text(key));

  /// Those that can take its place and are not noticed at once.
  Set<Prop> get kin => {
    for (final group in _kin)
      if (group.contains(this)) ...group,
  }..remove(this);
}

const _kin = <Set<Prop>>[
  {Prop.finjan, Prop.incense, Prop.pot},
  {Prop.dallah, Prop.lantern, Prop.incense},
  {Prop.alarmClock, Prop.mantelClock, Prop.radio},
  {Prop.key, Prop.oldKey, Prop.pen},
  {Prop.dog, Prop.cat, Prop.teddy},
  {Prop.camel, Prop.cow},
  {Prop.sheep, Prop.goat},
  {Prop.falcon, Prop.parrot, Prop.rooster},
  {Prop.car, Prop.taxi},
  {Prop.bus, Prop.tram},
  {Prop.bicycle, Prop.scooter},
  {Prop.palm, Prop.tree},
  {Prop.cactus, Prop.tulip},
  {Prop.football, Prop.basketball},
  {Prop.watermelon, Prop.grapes, Prop.cherries, Prop.cookie},
  {Prop.backpack, Prop.suitcase},
  {Prop.star, Prop.sparkle, Prop.moon},
  {Prop.sun, Prop.moon},
  {Prop.cloud, Prop.balloon, Prop.airplane},
  {Prop.candle, Prop.lantern},
  {Prop.books, Prop.gift, Prop.envelope},
  {Prop.camera, Prop.radio},
  {Prop.guitar, Prop.drum},
  {Prop.topHat, Prop.basket},
  {Prop.building, Prop.mall},
  {Prop.trafficLight, Prop.lantern},
  {Prop.magnifier, Prop.camera},
  {Prop.cart, Prop.basket},
];
