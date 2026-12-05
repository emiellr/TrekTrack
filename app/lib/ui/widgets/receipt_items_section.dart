import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/member.dart';
import '../../domain/receipt.dart';
import '../../theme/app_theme.dart';

/// Mutable controller-backed draft for a single Receipt Item row in the form.
class ReceiptItemDraft {
  ReceiptItemDraft({
    String name = '',
    String amount = '',
    String quantity = '1',
    this.category = ReceiptItemCategory.lunch,
    this.assignedToId,
  })  : nameController = TextEditingController(text: name),
        amountController = TextEditingController(text: amount),
        quantityController = TextEditingController(text: quantity);

  final TextEditingController nameController;
  final TextEditingController amountController;
  final TextEditingController quantityController;
  ReceiptItemCategory category;
  String? assignedToId;

  void dispose() {
    nameController.dispose();
    amountController.dispose();
    quantityController.dispose();
  }
}

/// Collapsible form section for optional product-level Receipt Items.
class ReceiptItemsSection extends StatelessWidget {
  const ReceiptItemsSection({
    super.key,
    required this.drafts,
    required this.expanded,
    required this.enabled,
    required this.activeMembers,
    required this.onToggleExpanded,
    required this.onAddItem,
    required this.onRemoveItem,
    required this.onCategoryChanged,
    required this.onAssignedMemberChanged,
  });

  final List<ReceiptItemDraft> drafts;
  final bool expanded;
  final bool enabled;
  final List<Member> activeMembers;
  final VoidCallback onToggleExpanded;
  final VoidCallback onAddItem;
  final void Function(int index) onRemoveItem;
  final void Function(int index, ReceiptItemCategory category) onCategoryChanged;
  final void Function(int index, String? memberId) onAssignedMemberChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final title = drafts.isEmpty
        ? 'Artikelen (optioneel)'
        : 'Artikelen (${drafts.length})';

    return Card(
      elevation: 0,
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: BorderSide(color: palette.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            key: const Key('receipt-items-toggle'),
            leading: Icon(Icons.receipt_long_outlined, color: palette.ink),
            title: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                color: palette.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              'Optionele uitsplitsing per product',
              style: theme.textTheme.bodySmall?.copyWith(
                color: palette.inkMuted,
              ),
            ),
            trailing: Icon(
              expanded ? Icons.expand_less : Icons.expand_more,
              color: palette.inkMuted,
            ),
            onTap: onToggleExpanded,
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < drafts.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    _ReceiptItemCard(
                      theme: theme,
                      palette: palette,
                      index: i,
                      draft: drafts[i],
                      enabled: enabled,
                      activeMembers: activeMembers,
                      onRemove: () => onRemoveItem(i),
                      onCategoryChanged: (cat) => onCategoryChanged(i, cat),
                      onAssignedMemberChanged: (memberId) =>
                          onAssignedMemberChanged(i, memberId),
                    ),
                  ],
                  if (drafts.isNotEmpty) const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('add-receipt-item-button'),
                    onPressed: enabled ? onAddItem : null,
                    icon: const Icon(Icons.add),
                    label: const Text('Artikel toevoegen'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ReceiptItemCard extends StatelessWidget {
  const _ReceiptItemCard({
    required this.theme,
    required this.palette,
    required this.index,
    required this.draft,
    required this.enabled,
    required this.activeMembers,
    required this.onRemove,
    required this.onCategoryChanged,
    required this.onAssignedMemberChanged,
  });

  final ThemeData theme;
  final EditorialPalette palette;
  final int index;
  final ReceiptItemDraft draft;
  final bool enabled;
  final List<Member> activeMembers;
  final VoidCallback onRemove;
  final void Function(ReceiptItemCategory category) onCategoryChanged;
  final void Function(String? memberId) onAssignedMemberChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppTheme.inputRadius),
        border: Border.all(color: palette.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: Key('receipt-item-name-$index'),
                  controller: draft.nameController,
                  enabled: enabled,
                  decoration: const InputDecoration(
                    labelText: 'Product',
                    hintText: 'Bijv. Volkoren brood',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: Key('remove-receipt-item-$index'),
                tooltip: 'Artikel verwijderen',
                onPressed: enabled ? onRemove : null,
                icon: Icon(Icons.delete_outline, color: palette.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  key: Key('receipt-item-amount-$index'),
                  controller: draft.amountController,
                  enabled: enabled,
                  style: AppTypography.tabularCurrency(
                    theme.textTheme.bodyMedium,
                  ),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,€ ]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Bedrag',
                    hintText: '0,00',
                    prefixText: '€ ',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: TextField(
                  key: Key('receipt-item-quantity-$index'),
                  controller: draft.quantityController,
                  enabled: enabled,
                  style: AppTypography.tabularCurrency(
                    theme.textTheme.bodyMedium,
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Aantal',
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<ReceiptItemCategory>(
                  key: Key('receipt-item-category-$index'),
                  initialValue: draft.category,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Categorie',
                    isDense: true,
                  ),
                  items: [
                    for (final cat in ReceiptItemCategory.values)
                      DropdownMenuItem<ReceiptItemCategory>(
                        value: cat,
                        child: Text(cat.dutchLabel),
                      ),
                  ],
                  onChanged: enabled
                      ? (value) {
                          if (value != null) {
                            onCategoryChanged(value);
                          }
                        }
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  key: Key('receipt-item-assigned-$index'),
                  initialValue: draft.assignedToId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Voor (optioneel)',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Niemand'),
                    ),
                    for (final member in activeMembers)
                      DropdownMenuItem<String?>(
                        value: member.id,
                        child: Text(
                          member.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: enabled ? onAssignedMemberChanged : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
