import 'package:intl/intl.dart';

final NumberFormat _nlAmountFormat = NumberFormat('#,##0.00', 'nl_NL');

/// Formats integer cents in Dutch euro format, e.g. `€ 0,00`, `€ 12,50`, `-€ 4,20`.
String formatEuro(int cents) {
  final isNegative = cents < 0;
  final absEuros = cents.abs() / 100.0;
  final formatted = _nlAmountFormat.format(absEuros);
  return '${isNegative ? '-' : ''}€ $formatted';
}

final RegExp _euroPattern = RegExp(r'^(\d+)(?:[.,](\d{1,2}))?$');

/// Parses a non-negative euro input string (supporting both `,` and `.` decimal
/// separators, optional leading `€`, and surrounding whitespace) into exact
/// integer cents without floating-point rounding drift.
///
/// Returns `null` if [input] is empty, negative, has more than 2 decimal
/// places, or is otherwise malformed.
int? parseEuroToCents(String input) {
  var cleaned = input.trim();
  if (cleaned.startsWith('€')) {
    cleaned = cleaned.substring(1).trim();
  }
  if (cleaned.isEmpty) {
    return null;
  }

  final match = _euroPattern.firstMatch(cleaned);
  if (match == null) {
    return null;
  }

  final whole = int.tryParse(match.group(1)!);
  if (whole == null) {
    return null;
  }

  final fracRaw = match.group(2);
  final cents = switch (fracRaw) {
    null => 0,
    final f when f.length == 1 => int.parse(f) * 10,
    final f => int.parse(f),
  };

  return whole * 100 + cents;
}

/// Formats integer cents with an explicit leading `+` for positive amounts,
/// e.g. `+€ 12,50`, `-€ 4,20`, `€ 0,00`.
String formatSignedEuro(int cents) {
  if (cents > 0) {
    return '+${formatEuro(cents)}';
  }
  return formatEuro(cents);
}

/// Parses a signed euro input string (supporting optional leading `+`/`-`,
/// optional `€` before or after the sign, and `,` or `.` decimal separators)
/// into exact signed integer cents.
///
/// Returns `null` if [input] is empty or malformed.
int? parseSignedEuroToCents(String input) {
  var cleaned = input.trim();
  if (cleaned.isEmpty) {
    return null;
  }

  var sign = 1;
  if (cleaned.startsWith('€')) {
    cleaned = cleaned.substring(1).trim();
  }
  if (cleaned.startsWith('-')) {
    sign = -1;
    cleaned = cleaned.substring(1).trim();
  } else if (cleaned.startsWith('+')) {
    cleaned = cleaned.substring(1).trim();
  }
  if (cleaned.startsWith('€')) {
    cleaned = cleaned.substring(1).trim();
  }

  final absCents = parseEuroToCents(cleaned);
  if (absCents == null) {
    return null;
  }
  return absCents == 0 ? 0 : sign * absCents;
}
