import 'package:intl/intl.dart';

final NumberFormat _nlAmountFormat = NumberFormat('#,##0.00', 'nl_NL');

/// Formats integer cents in Dutch euro format, e.g. `€ 0,00`, `€ 12,50`, `-€ 4,20`.
String formatEuro(int cents) {
  final isNegative = cents < 0;
  final absEuros = cents.abs() / 100.0;
  final formatted = _nlAmountFormat.format(absEuros);
  return '${isNegative ? '-' : ''}€ $formatted';
}
