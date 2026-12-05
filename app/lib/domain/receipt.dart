import 'dart:typed_data';

import 'member.dart';

const String receiptLockedMessage =
    'Dit bonnetje is vergrendeld omdat de fruitvergoeding al is vergoed. '
    'Alleen een beheerder kan dit bonnetje wijzigen.';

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

enum ReceiptItemCategory {
  lunch,
  fruit,
  other;

  static ReceiptItemCategory fromApi(String value) {
    return switch (value) {
      'fruit' => ReceiptItemCategory.fruit,
      'other' => ReceiptItemCategory.other,
      _ => ReceiptItemCategory.lunch,
    };
  }

  String toApi() => name;

  String get dutchLabel {
    return switch (this) {
      ReceiptItemCategory.lunch => 'Lunch',
      ReceiptItemCategory.fruit => 'Fruit',
      ReceiptItemCategory.other => 'Overig',
    };
  }
}

class ReceiptItem {
  const ReceiptItem({
    required this.id,
    required this.receiptId,
    required this.name,
    required this.amountCents,
    required this.quantity,
    required this.category,
    this.assignedToId,
  });

  final String id;
  final String receiptId;
  final String name;
  final int amountCents;
  final int quantity;
  final ReceiptItemCategory category;
  final String? assignedToId;
}

class CreateReceiptItemInput {
  const CreateReceiptItemInput({
    required this.name,
    required this.amountCents,
    this.quantity = 1,
    this.category = ReceiptItemCategory.lunch,
    this.assignedToId,
  });

  final String name;
  final int amountCents;
  final int quantity;
  final ReceiptItemCategory category;
  final String? assignedToId;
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
    required this.totalCents,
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
    this.items = const [],
  });

  final String id;
  final DateTime date;
  final String payerId;
  final int totalCents;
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
  final List<ReceiptItem> items;

  /// Derived Lunch Total (`Receipt Total − Fruit Total`).
  int get lunchCents => totalCents - fruitCents;

  bool get hasPhoto => photo.isNotEmpty || photoUrl.isNotEmpty;

  bool get isReimbursed => fruitStatus == ReceiptFruitStatus.reimbursed;

  /// Whether this receipt is locked for [member] due to reimbursement.
  ///
  /// Reimbursed receipts can only be modified or deleted by an Admin.
  bool isLockedFor(Member? member) => isReimbursed && !(member?.isAdmin ?? false);

  /// Whether [member] is allowed to edit, delete, or change photos on this receipt.
  bool canModify(Member? member) => !isLockedFor(member);

  Receipt copyWith({
    String? id,
    DateTime? date,
    String? payerId,
    int? totalCents,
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
    List<ReceiptItem>? items,
  }) {
    return Receipt(
      id: id ?? this.id,
      date: date ?? this.date,
      payerId: payerId ?? this.payerId,
      totalCents: totalCents ?? this.totalCents,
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
      items: items ?? this.items,
    );
  }
}

class CreateReceiptInput {
  const CreateReceiptInput({
    required this.date,
    required this.payerId,
    required this.participantIds,
    required this.totalCents,
    this.fruitCents = 0,
    this.note = '',
    this.personalExtrasByMemberId = const {},
    this.items = const [],
    this.source = ReceiptSource.manual,
    this.externalId = '',
    this.photo,
  });

  final DateTime date;
  final String payerId;
  final List<String> participantIds;
  final int totalCents;
  final int fruitCents;
  final String note;
  final Map<String, int> personalExtrasByMemberId;
  final List<CreateReceiptItemInput> items;
  final ReceiptSource source;
  final String externalId;
  final ReceiptPhoto? photo;
}

class LunchSplitShare {
  const LunchSplitShare({
    required this.memberId,
    required this.sharedPoolShareCents,
    required this.personalExtraCents,
    required this.totalShareCents,
  });

  final String memberId;
  final int sharedPoolShareCents;
  final int personalExtraCents;
  final int totalShareCents;
}

class LunchSplitPreview {
  const LunchSplitPreview({
    required this.lunchCents,
    required this.totalPersonalExtrasCents,
    required this.sharedPoolCents,
    required this.shares,
  });

  final int lunchCents;
  final int totalPersonalExtrasCents;
  final int sharedPoolCents;
  final List<LunchSplitShare> shares;

  LunchSplitShare? shareFor(String memberId) {
    for (final share in shares) {
      if (share.memberId == memberId) return share;
    }
    return null;
  }
}

/// Computes the deterministic zero-sum lunch split matching backend
/// `receipt_split.js` (Shared Pool divided equally across Participants ordered
/// ascending by member ID, distributing remainder cents 1 cent at a time).
///
/// Throws [ReceiptException] if any invariant is violated.
LunchSplitPreview calculateLunchSplit({
  required int lunchCents,
  required Iterable<String> participantIds,
  Map<String, int> personalExtrasByMemberId = const {},
}) {
  if (lunchCents < 0) {
    throw const ReceiptException('Lunchbedrag mag niet negatief zijn.');
  }

  final uniqueIds = <String>{};
  for (final id in participantIds) {
    if (!uniqueIds.add(id)) {
      throw const ReceiptException(
        'Dezelfde deelnemer mag niet dubbel worden opgegeven.',
      );
    }
  }

  for (final entry in personalExtrasByMemberId.entries) {
    if (entry.value < 0) {
      throw const ReceiptException('Persoonlijke extra mag niet negatief zijn.');
    }
    if (!uniqueIds.contains(entry.key)) {
      throw const ReceiptException(
        'Een persoonlijke extra kan alleen worden toegewezen aan een deelnemer.',
      );
    }
  }

  if (lunchCents > 0 && uniqueIds.isEmpty) {
    throw const ReceiptException(
      'Selecteer minimaal één deelnemer bij een lunchbedrag groter dan € 0,00.',
    );
  }

  if (uniqueIds.isEmpty) {
    return LunchSplitPreview(
      lunchCents: lunchCents,
      totalPersonalExtrasCents: 0,
      sharedPoolCents: lunchCents,
      shares: const [],
    );
  }

  final sortedIds = uniqueIds.toList()..sort();
  var totalExtras = 0;
  for (final id in sortedIds) {
    totalExtras += personalExtrasByMemberId[id] ?? 0;
  }

  if (totalExtras > lunchCents) {
    throw const ReceiptException(
      "Persoonlijke extra's mogen samen niet hoger zijn dan het lunchbedrag.",
    );
  }

  final sharedPool = lunchCents - totalExtras;
  final baseShare = sharedPool ~/ sortedIds.length;
  final remainder = sharedPool % sortedIds.length;

  final shares = <LunchSplitShare>[];
  for (var i = 0; i < sortedIds.length; i++) {
    final id = sortedIds[i];
    final sharedShare = baseShare + (i < remainder ? 1 : 0);
    final extra = personalExtrasByMemberId[id] ?? 0;
    shares.add(
      LunchSplitShare(
        memberId: id,
        sharedPoolShareCents: sharedShare,
        personalExtraCents: extra,
        totalShareCents: sharedShare + extra,
      ),
    );
  }

  return LunchSplitPreview(
    lunchCents: lunchCents,
    totalPersonalExtrasCents: totalExtras,
    sharedPoolCents: sharedPool,
    shares: shares,
  );
}

class UpdateReceiptInput {
  const UpdateReceiptInput({
    required this.date,
    required this.payerId,
    required this.participantIds,
    this.personalExtrasByMemberId = const {},
    this.items,
    required this.totalCents,
    this.fruitCents = 0,
    this.fruitStatus,
    this.note = '',
  });

  final DateTime date;
  final String payerId;
  final List<String> participantIds;
  final Map<String, int> personalExtrasByMemberId;
  final List<CreateReceiptItemInput>? items;
  final int totalCents;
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
