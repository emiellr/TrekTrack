import 'dart:typed_data';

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

class ReceiptPhoto {
  const ReceiptPhoto({
    required this.filename,
    required this.bytes,
    required this.mimeType,
  });

  final String filename;
  final Uint8List bytes;
  final String mimeType;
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
    this.photo = '',
    this.photoUrl = '',
    this.externalId = '',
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
  final String photo;
  final String photoUrl;
  final String note;
  final ReceiptSource source;
  final String externalId;
  final String createdBy;
  final String updatedBy;
  final List<ReceiptParticipant> participants;

  bool get hasPhoto => photo.isNotEmpty;

  Receipt copyWith({
    String? id,
    DateTime? date,
    String? payerId,
    int? lunchCents,
    int? fruitCents,
    ReceiptFruitStatus? fruitStatus,
    String? photo,
    String? photoUrl,
    String? note,
    ReceiptSource? source,
    String? externalId,
    String? createdBy,
    String? updatedBy,
    List<ReceiptParticipant>? participants,
  }) {
    return Receipt(
      id: id ?? this.id,
      date: date ?? this.date,
      payerId: payerId ?? this.payerId,
      lunchCents: lunchCents ?? this.lunchCents,
      fruitCents: fruitCents ?? this.fruitCents,
      fruitStatus: fruitStatus ?? this.fruitStatus,
      photo: photo ?? this.photo,
      photoUrl: photoUrl ?? this.photoUrl,
      note: note ?? this.note,
      source: source ?? this.source,
      externalId: externalId ?? this.externalId,
      createdBy: createdBy ?? this.createdBy,
      updatedBy: updatedBy ?? this.updatedBy,
      participants: participants ?? this.participants,
    );
  }
}

class CreateReceiptInput {
  const CreateReceiptInput({
    required this.date,
    required this.payerId,
    required this.participantIds,
    required this.lunchCents,
    this.fruitCents = 0,
    this.note = '',
    this.photo,
  });

  final DateTime date;
  final String payerId;
  final List<String> participantIds;
  final int lunchCents;
  final int fruitCents;
  final String note;
  final ReceiptPhoto? photo;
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
