import 'package:flutter/widgets.dart';

import '../content/items.dart';

/// The color and the picture that go with a kind of question, word or puzzle.
@immutable
class CategoryLook {
  const CategoryLook(this.color, this._picture);
  final Color color;
  final String _picture;

  String get art => 'assets/images/$_picture.webp';

  /// Every category of the content files, whatever game it belongs to.
  static const _looks = {
    'deen': CategoryLook(Color(0xFF1E8A63), 'harbouq/eye/eye_mosque'),
    'geo': CategoryLook(Color(0xFF2B78D6), 'harbouq/eye/eye_airplane'),
    'food': CategoryLook(Color(0xFFE2622B), 'harbouq/eye/eye_watermelon'),
    'football': CategoryLook(Color(0xFF2E9A44), 'harbouq/eye/eye_football'),
    'heritage': CategoryLook(Color(0xFFB2324C), 'harbouq/eye/eye_dallah'),
    'science': CategoryLook(Color(0xFF1590A8), 'harbouq/eye/eye_magnifier'),
    'animals': CategoryLook(Color(0xFFC07A1E), 'harbouq/eye/eye_camel'),
    'dialect': CategoryLook(Color(0xFF109C8C), 'objects/obj_chat'),
    'general': CategoryLook(Color(0xFF7342CE), 'objects/obj_brain'),
    // مثّلها
    'places': CategoryLook(Color(0xFF2B78D6), 'harbouq/eye/eye_building'),
    'activities': CategoryLook(Color(0xFF2E9A44), 'harbouq/eye/eye_tent'),
    'things': CategoryLook(Color(0xFF7342CE), 'harbouq/eye/eye_basket'),
    'jobs': CategoryLook(Color(0xFF1590A8), 'harbouq/eye/eye_suitcase'),
    'sports': CategoryLook(Color(0xFF2E9A44), 'harbouq/eye/eye_basketball'),
    'life': CategoryLook(Color(0xFFD24A7C), 'harbouq/eye/eye_sparkle'),
    // كمّل المثل, where it is from
    'gulf': CategoryLook(Color(0xFFC9591C), 'harbouq/eye/eye_dallah'),
    'levant': CategoryLook(Color(0xFF2E8B4A), 'harbouq/eye/eye_tree'),
    'common': CategoryLook(Color(0xFF7342CE), 'harbouq/eye/eye_books'),
    'mothers': CategoryLook(Color(0xFFD24A7C), 'harbouq/eye/eye_pot'),
    'phones': CategoryLook(Color(0xFF1590A8), 'harbouq/eye/eye_camera'),
    'pitch': CategoryLook(Color(0xFF2E9A44), 'harbouq/eye/eye_football'),
    'jordan': CategoryLook(Color(0xFFB2324C), 'harbouq/eye/eye_dallah'),
    // لغز اليوم, and رمضان also in كمّل المثل
    'place': CategoryLook(Color(0xFF2B78D6), 'harbouq/eye/eye_mall'),
    'thing': CategoryLook(Color(0xFF7342CE), 'harbouq/eye/eye_pot'),
    'animal': CategoryLook(Color(0xFFC07A1E), 'harbouq/eye/eye_camel'),
    'nature': CategoryLook(Color(0xFF2E9A44), 'harbouq/eye/eye_palm'),
    'ramadan': CategoryLook(Color(0xFF4C46C4), 'harbouq/eye/eye_lantern'),
    'sport': CategoryLook(Color(0xFF1E8A63), 'harbouq/eye/eye_football'),
    'modern': CategoryLook(Color(0xFFD24A7C), 'harbouq/eye/eye_camera'),
  };

  /// That of a category the game doesn't know is the one of general questions.
  static CategoryLook of(String category) => _looks[category] ?? _looks['general']!;

  /// The same, where only the label of the category is known.
  static CategoryLook byLabel(String label) =>
      of([TriviaItem.categories, ActWord.categories, ProverbItem.regions].expand((all) => all.entries).where((e) => e.value == label).firstOrNull?.key ?? '');

  /// A category's label is an emoji and its name: only the name.
  static String nameIn(String label) => label.substring(label.indexOf(' ') + 1);
}
