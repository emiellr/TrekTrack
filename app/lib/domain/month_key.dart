const List<String> _dutchMonthNames = [
  'januari',
  'februari',
  'maart',
  'april',
  'mei',
  'juni',
  'juli',
  'augustus',
  'september',
  'oktober',
  'november',
  'december',
];

/// A calendar month in the canonical `YYYY-MM` form.
///
/// Use this instead of passing month keys around as raw strings so parsing,
/// validation, shifting, and display formatting stay consistent.
class MonthKey implements Comparable<MonthKey> {
  const MonthKey._(this.year, this.month);

  factory MonthKey(int year, int month) {
    if (year < 0 || year > 9999) {
      throw ArgumentError.value(
        year,
        'year',
        'Moet tussen 0000 en 9999 liggen.',
      );
    }
    if (month < 1 || month > 12) {
      throw ArgumentError.value(
        month,
        'month',
        'Moet tussen 1 en 12 liggen.',
      );
    }
    return MonthKey._(year, month);
  }

  factory MonthKey.fromDate(DateTime date) {
    return MonthKey._(date.year, date.month);
  }

  static final RegExp _pattern = RegExp(r'^(\d{4})-(0[1-9]|1[0-2])$');

  /// Parses a canonical `YYYY-MM` string, returning `null` when invalid.
  static MonthKey? tryParse(String? value) {
    if (value == null) return null;
    final match = _pattern.firstMatch(value.trim());
    if (match == null) return null;
    return MonthKey._(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
    );
  }

  /// Parses a canonical `YYYY-MM` string.
  ///
  /// Throws a [FormatException] when [value] is not a valid month key.
  static MonthKey parse(String value) {
    final parsed = tryParse(value);
    if (parsed == null) {
      throw FormatException(
        'Ongeldige maand "$value"; verwacht JJJJ-MM.',
        value,
      );
    }
    return parsed;
  }

  final int year;
  final int month;

  /// The first day of this month at midnight.
  DateTime get firstDay => DateTime(year, month);

  /// The first day of the next month at midnight, the exclusive upper bound.
  DateTime get nextMonthFirstDay => DateTime(year, month + 1);

  /// Returns the month [deltaMonths] away from this one.
  MonthKey shift(int deltaMonths) {
    final shifted = DateTime(year, month + deltaMonths);
    return MonthKey._(shifted.year, shifted.month);
  }

  /// Dutch display name, e.g. `december 2026`.
  String get dutchName => '${_dutchMonthNames[month - 1]} $year';

  @override
  String toString() {
    return '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';
  }

  @override
  int compareTo(MonthKey other) {
    final yearCmp = year.compareTo(other.year);
    return yearCmp != 0 ? yearCmp : month.compareTo(other.month);
  }

  @override
  bool operator ==(Object other) {
    return other is MonthKey && other.year == year && other.month == month;
  }

  @override
  int get hashCode => Object.hash(year, month);
}
