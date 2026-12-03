enum ReceiptFruitStatus {
  open,
  reimbursed;

  static ReceiptFruitStatus fromApi(String value) {
    return value == 'reimbursed'
        ? ReceiptFruitStatus.reimbursed
        : ReceiptFruitStatus.open;
  }

  String toApi() => name;
}

enum ReceiptSource {
  manual,
  ocr,
  ahApi;

  static ReceiptSource fromApi(String value) {
    return switch (value) {
      'ocr' => ReceiptSource.ocr,
      'ah_api' => ReceiptSource.ahApi,
      _ => ReceiptSource.manual,
    };
  }

  String toApi() {
    return switch (this) {
      ReceiptSource.manual => 'manual',
      ReceiptSource.ocr => 'ocr',
      ReceiptSource.ahApi => 'ah_api',
    };
  }
}

class ReceiptParticipant {
  const ReceiptParticipant({
    required this.id,
    required this.receiptId,
    required this.memberId,
    required this.personalExtraCents,
    required this.shareCents,
  });

  final String id;
  final String receiptId;
  final String memberId;
  final int personalExtraCents;
  final int shareCents;
}

class Receipt {
  const Receipt({
    required this.id,
    required this.date,
    required this.payerId,
    required this.lunchCents,
    required this.fruitCents,
    required this.fruitStatus,
    required this.note,
    required this.source,
    this.externalId = '',
    this.photoUrl,
    this.createdBy = '',
    this.updatedBy = '',
    this.participants = const [],
  });

  final String id;
  final DateTime date;
  final String payerId;
  final int lunchCents;
  final int fruitCents;
  final ReceiptFruitStatus fruitStatus;
  final String note;
  final ReceiptSource source;
  final String externalId;
  final String? photoUrl;
  final String createdBy;
  final String updatedBy;
  final List<ReceiptParticipant> participants;
}

class CreateReceiptInput {
  const CreateReceiptInput({
    required this.date,
    required this.payerId,
    required this.participantIds,
    required this.lunchCents,
    this.fruitCents = 0,
    this.note = '',
  });

  final DateTime date;
  final String payerId;
  final List<String> participantIds;
  final int lunchCents;
  final int fruitCents;
  final String note;
}

class UpdateReceiptInput {
  const UpdateReceiptInput({
    required this.date,
    required this.payerId,
    required this.participantIds,
    this.personalExtrasByMemberId = const {},
    required this.lunchCents,
    this.fruitCents = 0,
    this.fruitStatus,
    this.note = '',
  });

  final DateTime date;
  final String payerId;
  final List<String> participantIds;
  final Map<String, int> personalExtrasByMemberId;
  final int lunchCents;
  final int fruitCents;
  final ReceiptFruitStatus? fruitStatus;
  final String note;
}

/// Optional pre-fill values passed when opening `/bonnetje/nieuw`
/// (e.g. from the dashboard "Wie gaat er mee?" selector).
class ReceiptPrefill {
  const ReceiptPrefill({
    this.payerId,
    this.participantIds = const [],
  });

  final String? payerId;
  final List<String> participantIds;
}

class ReceiptException implements Exception {
  const ReceiptException(this.message);

  final String message;

  @override
  String toString() => 'ReceiptException: $message';
}
