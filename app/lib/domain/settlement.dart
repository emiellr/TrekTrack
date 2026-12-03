class Settlement {
  const Settlement({
    required this.id,
    required this.memberId,
    required this.amountCents,
    required this.date,
    required this.note,
    this.createdBy = '',
    this.created,
  });

  final String id;
  final String memberId;
  final int amountCents;
  final DateTime date;
  final String note;
  final String createdBy;
  final DateTime? created;
}

class CreateSettlementInput {
  const CreateSettlementInput({
    required this.memberId,
    required this.amountCents,
    required this.date,
    this.note = '',
  });

  final String memberId;
  final int amountCents;
  final DateTime date;
  final String note;
}

class SettlementException implements Exception {
  const SettlementException(this.message);

  final String message;

  @override
  String toString() => 'SettlementException: $message';
}
