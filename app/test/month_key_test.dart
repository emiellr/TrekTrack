import 'package:flutter_test/flutter_test.dart';
import 'package:trektrack/domain/month_key.dart';

void main() {
  group('MonthKey', () {
    test('constructs valid months and formats canonical YYYY-MM', () {
      expect(MonthKey(2026, 1).toString(), '2026-01');
      expect(MonthKey(2026, 12).toString(), '2026-12');
      expect(MonthKey(42, 5).toString(), '0042-05');
    });

    test('rejects out-of-range year or month', () {
      expect(() => MonthKey(-1, 1), throwsArgumentError);
      expect(() => MonthKey(10000, 1), throwsArgumentError);
      expect(() => MonthKey(2026, 0), throwsArgumentError);
      expect(() => MonthKey(2026, 13), throwsArgumentError);
    });

    test('fromDate extracts year and month', () {
      final key = MonthKey.fromDate(DateTime(2026, 11, 29, 23, 59));
      expect(key, MonthKey(2026, 11));
      expect(key.toString(), '2026-11');
    });

    test('tryParse and parse accept canonical strings and reject invalid ones', () {
      expect(MonthKey.tryParse('2026-03'), MonthKey(2026, 3));
      expect(MonthKey.tryParse(' 2026-12 '), MonthKey(2026, 12));
      expect(MonthKey.parse('2026-01'), MonthKey(2026, 1));

      expect(MonthKey.tryParse(null), isNull);
      expect(MonthKey.tryParse(''), isNull);
      expect(MonthKey.tryParse('2026-00'), isNull);
      expect(MonthKey.tryParse('2026-13'), isNull);
      expect(MonthKey.tryParse('2026-3'), isNull);
      expect(MonthKey.tryParse('26-03'), isNull);
      expect(MonthKey.tryParse('2026-03-01'), isNull);
      expect(() => MonthKey.parse('invalid'), throwsFormatException);
    });

    test('computes firstDay and nextMonthFirstDay across year boundaries', () {
      final nov = MonthKey(2026, 11);
      expect(nov.firstDay, DateTime(2026, 11, 1));
      expect(nov.nextMonthFirstDay, DateTime(2026, 12, 1));

      final dec = MonthKey(2026, 12);
      expect(dec.firstDay, DateTime(2026, 12, 1));
      expect(dec.nextMonthFirstDay, DateTime(2027, 1, 1));
    });

    test('shifts months across year boundaries', () {
      expect(MonthKey(2026, 1).shift(-1), MonthKey(2025, 12));
      expect(MonthKey(2026, 12).shift(1), MonthKey(2027, 1));
      expect(MonthKey(2026, 3).shift(-14), MonthKey(2025, 1));
    });

    test('formats Dutch display names', () {
      expect(MonthKey(2026, 1).dutchName, 'januari 2026');
      expect(MonthKey(2026, 5).dutchName, 'mei 2026');
      expect(MonthKey(2026, 12).dutchName, 'december 2026');
    });

    test('supports value equality, hashCode, and chronological ordering', () {
      final a = MonthKey(2026, 11);
      final b = MonthKey.parse('2026-11');
      final c = MonthKey(2026, 12);
      final d = MonthKey(2027, 1);

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.compareTo(b), 0);
      expect(a.compareTo(c), lessThan(0));
      expect(d.compareTo(c), greaterThan(0));
    });
  });
}
