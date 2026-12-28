/// Moments as the content and the console write them, and as the game says
/// them: Gulf month names, and Western digits like the rest of the app.
library;

import 'package:clock/clock.dart';

/// Whether it is [from] or later, and not [to] yet. Without one of them that
/// side is open.
bool isNowIn(DateTime? from, DateTime? to) {
  final now = clock.now();
  return (from == null || !now.isBefore(from)) && (to == null || now.isBefore(to));
}

final _moment = RegExp(r'^(\d{4}-\d\d-\d\dT\d\d:\d\d)(:\d\d(\.\d+)?)?(Z|[+-]\d\d:\d\d)$');

/// A moment written with its offset, «2027-02-08T00:00:00+03:00», so that it is
/// the same moment on every phone.
DateTime momentOf(Object? text) {
  final onTheClock = text is String ? _moment.firstMatch(text)?.group(1) : null;
  // Dart would take 30 February for 2 March, and 25:00 for the next day.
  if (onTheClock == null || !DateTime.parse('$onTheClock:00Z').toIso8601String().startsWith(onTheClock)) {
    throw FormatException('الوقت لازم يكون هيك: 2027-02-08T00:00:00+03:00', text);
  }
  return DateTime.parse(text! as String);
}

const _months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
const _days = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

/// "9 ديسمبر 2026"
String cardDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// When [at] is, said [now]: «الساعة 10:30 الصبح», «بكرة الساعة…», «يوم الخميس
/// الساعة…», and from a week on only «يوم 8 فبراير».
String whenIs(DateTime at, DateTime now) {
  // Twelve at night is still the evening before.
  final evening = at.subtract(const Duration(hours: 4));
  final ahead = _day(evening).difference(_day(now)).inDays;
  if (ahead > 6) return 'يوم ${at.day} ${_months[at.month - 1]}';
  final day = switch (ahead) {
    <= 0 => '',
    1 => 'بكرة ',
    _ => 'يوم ${_days[evening.weekday - 1]} ',
  };
  final hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
  final part = switch (at.hour) {
    < 4 => 'بالليل',
    < 12 => 'الصبح',
    < 15 => 'الظهر',
    < 18 => 'العصر',
    _ => 'بالليل',
  };
  return '$dayالساعة $hour:${'${at.minute}'.padLeft(2, '0')} $part';
}

DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
