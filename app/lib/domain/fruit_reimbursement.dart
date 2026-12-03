import 'member.dart';
import 'receipt.dart';

class MonthlyFruitSummary {
  const MonthlyFruitSummary({
    required this.id,
    required this.month,
    required this.memberId,
    required this.memberName,
    required this.memberEmail,
    required this.memberArchived,
    required this.openCents,
    required this.reimbursedCents,
    required this.totalCents,
    required this.openCount,
    required this.reimbursedCount,
    required this.receiptCount,
  });

  final String id;
  final String month;
  final String memberId;
  final String memberName;
  final String memberEmail;
  final bool memberArchived;
  final int openCents;
  final int reimbursedCents;
  final int totalCents;
  final int openCount;
  final int reimbursedCount;
  final int receiptCount;
}

class MarkFruitReimbursementsResult {
  const MarkFruitReimbursementsResult({
    required this.status,
    required this.updatedCount,
    required this.updatedIds,
  });

  final ReceiptFruitStatus status;
  final int updatedCount;
  final List<String> updatedIds;
}

class FruitReimbursementException implements Exception {
  const FruitReimbursementException(this.message);

  final String message;

  @override
  String toString() => 'FruitReimbursementException: $message';
}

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

String monthKeyFromDate(DateTime date) {
  return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}';
}

String shiftMonthKey(String monthKey, int deltaMonths) {
  final parts = monthKey.split('-');
  if (parts.length != 2) return monthKey;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  if (year == null || month == null || month < 1 || month > 12) {
    return monthKey;
  }
  final totalMonths = year * 12 + (month - 1) + deltaMonths;
  final nextYear = totalMonths ~/ 12;
  final nextMonth = (totalMonths % 12) + 1;
  return '${nextYear.toString().padLeft(4, '0')}-${nextMonth.toString().padLeft(2, '0')}';
}

String formatDutchMonthName(String monthKey) {
  final parts = monthKey.split('-');
  if (parts.length != 2) return monthKey;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  if (year == null || month == null || month < 1 || month > 12) {
    return monthKey;
  }
  return '${_dutchMonthNames[month - 1]} $year';
}

String fruitReimbursementsCsvFilename(String month) {
  final sanitized = month.replaceAll(RegExp(r'[^0-9A-Za-z_-]'), '');
  return 'trektrack-fruit-$sanitized.csv';
}

String _escapeCsvField(String value) {
  final needsQuotes = value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r');
  if (!needsQuotes) return value;
  final escaped = value.replaceAll('"', '""');
  return '"$escaped"';
}

String _formatIsoDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String _formatDecimalEuros(int cents) {
  final isNegative = cents < 0;
  final absCents = cents.abs();
  final whole = absCents ~/ 100;
  final frac = (absCents % 100).toString().padLeft(2, '0');
  return '${isNegative ? '-' : ''}$whole.$frac';
}

/// Builds an RFC-4180 compliant accounting CSV for a month's Fruit Reimbursements.
///
/// Only receipts with `fruitCents > 0` are included, sorted deterministically
/// by Member name ascending, date ascending, and receipt ID ascending.
String buildFruitReimbursementsCsv({
  required String month,
  required Iterable<Receipt> receipts,
  required Map<String, Member> membersById,
  Map<String, MonthlyFruitSummary> summariesByMemberId = const {},
}) {
  final fruitReceipts = receipts.where((r) => r.fruitCents > 0).toList();

  String memberNameFor(String memberId) {
    final member = membersById[memberId];
    if (member != null && member.name.isNotEmpty) return member.name;
    final summary = summariesByMemberId[memberId];
    if (summary != null && summary.memberName.isNotEmpty) {
      return summary.memberName;
    }
    return 'Onbekend';
  }

  String memberEmailFor(String memberId) {
    final member = membersById[memberId];
    if (member != null && member.email.isNotEmpty) return member.email;
    final summary = summariesByMemberId[memberId];
    if (summary != null && summary.memberEmail.isNotEmpty) {
      return summary.memberEmail;
    }
    return '';
  }

  fruitReceipts.sort((a, b) {
    final nameA = memberNameFor(a.payerId).toLowerCase();
    final nameB = memberNameFor(b.payerId).toLowerCase();
    final nameCmp = nameA.compareTo(nameB);
    if (nameCmp != 0) return nameCmp;

    final dateA = DateTime(a.date.year, a.date.month, a.date.day);
    final dateB = DateTime(b.date.year, b.date.month, b.date.day);
    final dateCmp = dateA.compareTo(dateB);
    if (dateCmp != 0) return dateCmp;

    return a.id.compareTo(b.id);
  });

  final buffer = StringBuffer();
  buffer.write(
    'Maand,Lid,E-mail,Datum,Fruitbedrag,Status,Referentie,Notitie\r\n',
  );

  for (final receipt in fruitReceipts) {
    final statusLabel = receipt.fruitStatus == ReceiptFruitStatus.reimbursed
        ? 'Uitbetaald'
        : 'Open';
    final row = [
      month,
      memberNameFor(receipt.payerId),
      memberEmailFor(receipt.payerId),
      _formatIsoDate(receipt.date),
      _formatDecimalEuros(receipt.fruitCents),
      statusLabel,
      receipt.id,
      receipt.note,
    ].map(_escapeCsvField).join(',');
    buffer.write('$row\r\n');
  }

  return buffer.toString();
}
