import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/times.dart';

void main() {
  test('a moment is the same one everywhere', () {
    for (final text in ['2027-02-08T00:00:00+03:00', '2027-02-07T21:00:00Z', '2027-02-08T01:00+04:00', '2027-02-07T21:00:00.000Z']) {
      expect(momentOf(text), DateTime.utc(2027, 2, 7, 21), reason: text);
    }
  });

  test('one that is not on the calendar, or says no offset, is a mistake', () {
    for (final text in [
      '2027-02-08T00:00:00',
      '2027-02-08',
      '2027-02-30T00:00:00+03:00',
      '2027-13-01T00:00:00+03:00',
      '2027-02-08T24:00:00+03:00',
      '2027-02-08 00:00:00+03:00',
      '8/2/2027',
      '',
      20270208,
      null,
    ]) {
      expect(() => momentOf(text), throwsFormatException, reason: '$text');
    }
  });

  test('now is in a time from its first moment to just before its last', () {
    final from = DateTime.utc(2027, 2), to = DateTime.utc(2027, 3);
    bool at(DateTime now, DateTime? from, DateTime? to) => withClock(Clock.fixed(now), () => isNowIn(from, to));
    const tick = Duration(milliseconds: 1);
    expect(
      [
        for (final now in [from.subtract(tick), from, to.subtract(tick), to]) at(now, from, to),
      ],
      [false, true, true, false],
    );
    expect((at(from.subtract(tick), null, to), at(to, from, null), at(to, null, null)), (true, true, true));
  });

  test('when something is, in words', () {
    final now = DateTime(2027, 1, 5, 9, 30); // a Tuesday
    for (final (at, words) in [
      (DateTime(2027, 1, 5, 10), 'الساعة 10:00 الصبح'),
      (DateTime(2027, 1, 5, 12, 5), 'الساعة 12:05 الظهر'),
      (DateTime(2027, 1, 5, 16, 45), 'الساعة 4:45 العصر'),
      // The night of the same day, as anyone would say it.
      (DateTime(2027, 1, 6), 'الساعة 12:00 بالليل'),
      (DateTime(2027, 1, 6, 1, 15), 'الساعة 1:15 بالليل'),
      (DateTime(2027, 1, 6, 8), 'بكرة الساعة 8:00 الصبح'),
      (DateTime(2027, 1, 7), 'بكرة الساعة 12:00 بالليل'),
      (DateTime(2027, 1, 7, 21), 'يوم الخميس الساعة 9:00 بالليل'),
      (DateTime(2027, 1, 12), 'يوم الاثنين الساعة 12:00 بالليل'),
      (DateTime(2027, 1, 12, 12), 'يوم 12 يناير'),
      (DateTime(2027, 2, 8), 'يوم 8 فبراير'),
    ]) {
      expect(whenIs(at, now), words);
    }
    expect(whenIs(DateTime(2027, 1, 5, 3), DateTime(2027, 1, 5, 1)), 'الساعة 3:00 بالليل');
  });
}
