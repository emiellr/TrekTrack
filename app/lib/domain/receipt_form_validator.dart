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

class ResolvedReceiptAmounts {
  const ResolvedReceiptAmounts({
    required this.totalCents,
    required this.fruitCents,
    required this.totalIsExplicit,
  });

  final int totalCents;
  final int fruitCents;
  final bool totalIsExplicit;

  int get lunchCents => totalCents - fruitCents;

  bool get isFruitOnly => lunchCents == 0 && fruitCents > 0;
}

/// Parses and resolves the form's `Totaalbedrag` and `Fruitbedrag (optioneel)`
/// inputs using a single canonical set of rules shared by live display, split
/// preview, and form submission:
/// - Blank `Totaalbedrag` + positive `Fruitbedrag` normalizes to fruit-only
///   (`totalCents = fruitCents`, `lunchCents = 0`).
/// - Explicit `Totaalbedrag` (including `0,00`) with `Fruitbedrag > Totaalbedrag`
///   is rejected.
({ResolvedReceiptAmounts? amounts, String? error}) resolveReceiptAmounts({
  required String totalRaw,
  required String fruitRaw,
}) {
  final trimmedTotal = totalRaw.trim();
  final trimmedFruit = fruitRaw.trim();

  int? parsedTotal;
  if (trimmedTotal.isNotEmpty) {
    parsedTotal = parseEuroToCents(trimmedTotal);
    if (parsedTotal == null) {
      return (
        amounts: null,
        error: 'Vul een geldig niet-negatief totaalbedrag in (bijv. 12,50).',
      );
    }
  }

  final fruitCents = trimmedFruit.isEmpty ? 0 : parseEuroToCents(trimmedFruit);
  if (fruitCents == null) {
    return (
      amounts: null,
      error: 'Vul een geldig niet-negatief fruitbedrag in (bijv. 4,50).',
    );
  }

  if (parsedTotal == null) {
    // Blank Totaalbedrag: normalize positive Fruitbedrag to fruit-only total.
    return (
      amounts: ResolvedReceiptAmounts(
        totalCents: fruitCents,
        fruitCents: fruitCents,
        totalIsExplicit: false,
      ),
      error: null,
    );
  }

  if (fruitCents > parsedTotal) {
    return (
      amounts: null,
      error:
          'Het fruitbedrag (${formatEuro(fruitCents)}) mag niet hoger zijn dan het totaalbedrag (${formatEuro(parsedTotal)}).',
    );
  }

  return (
    amounts: ResolvedReceiptAmounts(
      totalCents: parsedTotal,
      fruitCents: fruitCents,
      totalIsExplicit: true,
    ),
    error: null,
  );
}

class ValidatedReceiptForm {
  const ValidatedReceiptForm({
    required this.payerId,
    required this.totalCents,
    required this.fruitCents,
    required this.participantIds,
    required this.personalExtras,
    required this.items,
    required this.note,
  });

  final String payerId;
  final int totalCents;
  final int fruitCents;
  final List<String> participantIds;
  final Map<String, int> personalExtras;
  final List<CreateReceiptItemInput> items;
  final String note;

  int get lunchCents => totalCents - fruitCents;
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

({LunchSplitPreview? preview, String? warning, ResolvedReceiptAmounts? amounts})
    computeReceiptSplitPreview({
  required String totalRaw,
  required String fruitRaw,
  required Set<String> participantIds,
  required String Function(String memberId) rawExtraFor,
}) {
  final resolved = resolveReceiptAmounts(
    totalRaw: totalRaw,
    fruitRaw: fruitRaw,
  );
  final amounts = resolved.amounts;
  if (amounts == null) {
    return (
      preview: null,
      warning: resolved.error,
      amounts: null,
    );
  }

  final parsedExtras = parsePersonalExtrasInputs(
    participantIds: participantIds,
    rawValueFor: rawExtraFor,
  );
  if (parsedExtras.error != null) {
    return (preview: null, warning: parsedExtras.error, amounts: amounts);
  }

  final lunchCents = amounts.lunchCents;
  final extras = parsedExtras.extras ?? const <String, int>{};
  final totalExtras = extras.values.fold<int>(0, (sum, v) => sum + v);
  if (totalExtras > lunchCents) {
    return (
      preview: null,
      warning:
          "Persoonlijke extra's (${formatEuro(totalExtras)}) zijn hoger dan het lunchbedrag (${formatEuro(lunchCents)}).",
      amounts: amounts,
    );
  }

  return (
    preview: calculateLunchSplit(
      lunchCents: lunchCents,
      participantIds: participantIds,
      personalExtrasByMemberId: extras,
    ),
    warning: null,
    amounts: amounts,
  );
}

({ValidatedReceiptForm? value, String? error}) validateReceiptForm({
  required String? payerId,
  required List<Member> selectableMembers,
  required String totalRaw,
  required String fruitRaw,
  required Set<String> selectedParticipantIds,
  required String Function(String memberId) rawExtraFor,
  required List<ReceiptItemRawInput> itemInputs,
  required String noteRaw,
}) {
  if (payerId == null || !selectableMembers.any((m) => m.id == payerId)) {
    return (value: null, error: 'Kies een betaler.');
  }

  final resolved = resolveReceiptAmounts(
    totalRaw: totalRaw,
    fruitRaw: fruitRaw,
  );
  final amounts = resolved.amounts;
  if (amounts == null) {
    return (value: null, error: resolved.error);
  }

  if (amounts.totalCents <= 0) {
    return (
      value: null,
      error: 'Vul een totaalbedrag of fruitbedrag groter dan € 0,00 in.',
    );
  }

  final lunchCents = amounts.lunchCents;
  if (lunchCents > 0 && selectedParticipantIds.isEmpty) {
    return (
      value: null,
      error: 'Selecteer minimaal één deelnemer voor het lunchbedrag.',
    );
  }

  var personalExtras = const <String, int>{};
  if (lunchCents > 0) {
    final parsedExtras = parsePersonalExtrasInputs(
      participantIds: selectedParticipantIds,
      rawValueFor: rawExtraFor,
    );
    if (parsedExtras.error != null) {
      return (value: null, error: parsedExtras.error);
    }
    personalExtras = parsedExtras.extras ?? const <String, int>{};
    final totalExtras = personalExtras.values.fold<int>(0, (sum, v) => sum + v);
    if (totalExtras > lunchCents) {
      return (
        value: null,
        error:
            "Persoonlijke extra's mogen samen niet hoger zijn dan het lunchbedrag.",
      );
    }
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
      totalCents: amounts.totalCents,
      fruitCents: amounts.fruitCents,
      participantIds:
          lunchCents > 0 ? selectedParticipantIds.toList() : const [],
      personalExtras: lunchCents > 0 ? personalExtras : const {},
      items: parsedItems,
      note: noteRaw.trim(),
    ),
    error: null,
  );
}
