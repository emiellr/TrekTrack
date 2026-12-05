import 'currency.dart';
import 'member.dart';
import 'receipt.dart';

class ReceiptItemRawInput {
  const ReceiptItemRawInput({
    required this.name,
    required this.amount,
    required this.quantity,
    required this.category,
    this.assignedToId,
  });

  final String name;
  final String amount;
  final String quantity;
  final ReceiptItemCategory category;
  final String? assignedToId;
}

class ValidatedReceiptForm {
  const ValidatedReceiptForm({
    required this.payerId,
    required this.lunchCents,
    required this.fruitCents,
    required this.participantIds,
    required this.personalExtras,
    required this.items,
    required this.note,
  });

  final String payerId;
  final int lunchCents;
  final int fruitCents;
  final List<String> participantIds;
  final Map<String, int> personalExtras;
  final List<CreateReceiptItemInput> items;
  final String note;
}

({Map<String, int>? extras, String? error}) parsePersonalExtrasInputs({
  required Iterable<String> participantIds,
  required String Function(String memberId) rawValueFor,
}) {
  final extras = <String, int>{};
  for (final memberId in participantIds) {
    final raw = rawValueFor(memberId).trim();
    if (raw.isEmpty) {
      continue;
    }
    final cents = parseEuroToCents(raw);
    if (cents == null) {
      return (
        extras: null,
        error:
            'Vul een geldige niet-negatieve persoonlijke extra in (bijv. 2,50).',
      );
    }
    if (cents > 0) {
      extras[memberId] = cents;
    }
  }
  return (extras: extras, error: null);
}

({LunchSplitPreview? preview, String? warning}) computeReceiptSplitPreview({
  required String lunchRaw,
  required Set<String> participantIds,
  required String Function(String memberId) rawExtraFor,
}) {
  final trimmedLunch = lunchRaw.trim();
  final lunchCents = trimmedLunch.isEmpty ? 0 : parseEuroToCents(trimmedLunch);
  final parsedExtras = parsePersonalExtrasInputs(
    participantIds: participantIds,
    rawValueFor: rawExtraFor,
  );

  if (lunchCents == null) {
    return (
      preview: null,
      warning: 'Vul een geldig lunchbedrag in voor de verdeling.',
    );
  }
  if (parsedExtras.error != null) {
    return (preview: null, warning: parsedExtras.error);
  }

  final extras = parsedExtras.extras ?? const <String, int>{};
  final totalExtras = extras.values.fold<int>(0, (sum, v) => sum + v);
  if (totalExtras > lunchCents) {
    return (
      preview: null,
      warning:
          "Persoonlijke extra's (${formatEuro(totalExtras)}) zijn hoger dan het lunchbedrag (${formatEuro(lunchCents)}).",
    );
  }

  return (
    preview: calculateLunchSplit(
      lunchCents: lunchCents,
      participantIds: participantIds,
      personalExtrasByMemberId: extras,
    ),
    warning: null,
  );
}

({ValidatedReceiptForm? value, String? error}) validateReceiptForm({
  required String? payerId,
  required List<Member> selectableMembers,
  required String lunchRaw,
  required String fruitRaw,
  required Set<String> selectedParticipantIds,
  required String Function(String memberId) rawExtraFor,
  required List<ReceiptItemRawInput> itemInputs,
  required String noteRaw,
}) {
  if (payerId == null || !selectableMembers.any((m) => m.id == payerId)) {
    return (value: null, error: 'Kies een betaler.');
  }

  final trimmedLunch = lunchRaw.trim();
  final trimmedFruit = fruitRaw.trim();

  final lunchCents = trimmedLunch.isEmpty ? 0 : parseEuroToCents(trimmedLunch);
  if (lunchCents == null) {
    return (
      value: null,
      error: 'Vul een geldig niet-negatief lunchbedrag in (bijv. 12,50).',
    );
  }

  final fruitCents = trimmedFruit.isEmpty ? 0 : parseEuroToCents(trimmedFruit);
  if (fruitCents == null) {
    return (
      value: null,
      error: 'Vul een geldig niet-negatief fruitbedrag in (bijv. 4,50).',
    );
  }

  if (lunchCents == 0 && fruitCents == 0) {
    return (
      value: null,
      error: 'Vul een lunchbedrag of fruitbedrag groter dan € 0,00 in.',
    );
  }

  if (lunchCents > 0 && selectedParticipantIds.isEmpty) {
    return (
      value: null,
      error: 'Selecteer minimaal één deelnemer voor het lunchbedrag.',
    );
  }

  final parsedExtras = parsePersonalExtrasInputs(
    participantIds: selectedParticipantIds,
    rawValueFor: rawExtraFor,
  );
  if (parsedExtras.error != null) {
    return (value: null, error: parsedExtras.error);
  }
  final personalExtras = parsedExtras.extras ?? const <String, int>{};
  final totalExtras = personalExtras.values.fold<int>(0, (sum, v) => sum + v);
  if (totalExtras > lunchCents) {
    return (
      value: null,
      error:
          "Persoonlijke extra's mogen samen niet hoger zijn dan het lunchbedrag.",
    );
  }

  final parsedItems = <CreateReceiptItemInput>[];
  for (var i = 0; i < itemInputs.length; i++) {
    final item = itemInputs[i];
    final name = item.name.trim();
    if (name.isEmpty) {
      return (
        value: null,
        error: 'Vul een productnaam in voor artikel ${i + 1}.',
      );
    }
    final amountCents = parseEuroToCents(item.amount.trim());
    if (amountCents == null) {
      return (
        value: null,
        error: 'Vul een geldig niet-negatief bedrag in voor artikel ${i + 1}.',
      );
    }
    final qtyRaw = item.quantity.trim();
    final quantity = qtyRaw.isEmpty ? 1 : int.tryParse(qtyRaw);
    if (quantity == null || quantity < 1) {
      return (
        value: null,
        error: 'Vul een geldig aantal (minimaal 1) in voor artikel ${i + 1}.',
      );
    }
    parsedItems.add(
      CreateReceiptItemInput(
        name: name,
        amountCents: amountCents,
        quantity: quantity,
        category: item.category,
        assignedToId: item.assignedToId,
      ),
    );
  }

  return (
    value: ValidatedReceiptForm(
      payerId: payerId,
      lunchCents: lunchCents,
      fruitCents: fruitCents,
      participantIds:
          lunchCents > 0 ? selectedParticipantIds.toList() : const [],
      personalExtras: personalExtras,
      items: parsedItems,
      note: noteRaw.trim(),
    ),
    error: null,
  );
}
