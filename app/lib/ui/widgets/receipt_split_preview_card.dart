import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../domain/member.dart';
import '../../domain/receipt.dart';
import '../../domain/receipt_form_validator.dart';
import '../../theme/app_theme.dart';

/// Live Shared Pool + per-participant Personal Extra inputs and share preview.
class ReceiptSplitPreviewCard extends StatelessWidget {
  const ReceiptSplitPreviewCard({
    super.key,
    required this.selectedMembers,
    required this.preview,
    required this.previewWarning,
    required this.enabled,
    required this.extraControllerFor,
    required this.onExtraChanged,
    this.amounts,
  });

  final List<Member> selectedMembers;
  final LunchSplitPreview? preview;
  final String? previewWarning;
  final bool enabled;
  final TextEditingController Function(String memberId) extraControllerFor;
  final VoidCallback onExtraChanged;
  final ResolvedReceiptAmounts? amounts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;

    return Card(
      elevation: 0,
      color: palette.softCream,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: BorderSide(color: palette.borderWarm, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              "Verdeling & persoonlijke extra's",
              style: theme.textTheme.titleSmall?.copyWith(
                color: palette.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (preview != null && amounts != null && amounts!.fruitCents > 0) ...[
              const SizedBox(height: 4),
              Text(
                'Totaal ${formatEuro(amounts!.totalCents)} − fruit ${formatEuro(amounts!.fruitCents)} = lunch ${formatEuro(amounts!.lunchCents)}',
                key: const Key('split-preview-lunch-breakdown'),
                style: AppTypography.tabularCurrency(
                  theme.textTheme.bodySmall?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (preview != null)
              Container(
                key: const Key('shared-pool-summary'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: palette.borderWarm, width: 1),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Gedeelde pot (${selectedMembers.length} deelnemers)',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: palette.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatEuro(preview!.sharedPoolCents),
                      style: AppTypography.tabularCurrency(
                        theme.textTheme.titleSmall?.copyWith(
                          color: palette.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else if (previewWarning != null)
              Container(
                key: const Key('shared-pool-summary'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: palette.negative.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: palette.negative.mid, width: 1),
                ),
                child: Text(
                  previewWarning!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.negative.ink,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            for (var i = 0; i < selectedMembers.length; i++) ...[
              if (i > 0) Divider(height: 18, color: palette.borderWarm),
              _ParticipantSplitRow(
                member: selectedMembers[i],
                share: preview?.shareFor(selectedMembers[i].id),
                controller: extraControllerFor(selectedMembers[i].id),
                enabled: enabled,
                onChanged: onExtraChanged,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ParticipantSplitRow extends StatelessWidget {
  const _ParticipantSplitRow({
    required this.member,
    required this.share,
    required this.controller,
    required this.enabled,
    required this.onChanged,
  });

  final Member member;
  final LunchSplitShare? share;
  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final subtitle = share == null
        ? '—'
        : share!.personalExtraCents > 0
            ? 'Gedeeld ${formatEuro(share!.sharedPoolShareCents)} + extra ${formatEuro(share!.personalExtraCents)}'
            : 'Gedeelde pot ${formatEuro(share!.sharedPoolShareCents)}';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                member.name,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: palette.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                subtitle,
                style: AppTypography.tabularCurrency(
                  theme.textTheme.bodySmall?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 112,
          child: TextField(
            key: Key('personal-extra-input-${member.id}'),
            controller: controller,
            enabled: enabled,
            onChanged: (_) => onChanged(),
            style: AppTypography.tabularCurrency(theme.textTheme.bodyMedium),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,€ ]')),
            ],
            decoration: const InputDecoration(
              labelText: 'Extra',
              hintText: '0,00',
              prefixText: '€ ',
              isDense: true,
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          key: Key('participant-share-${member.id}'),
          width: 78,
          child: Align(
            alignment: Alignment.centerRight,
            child: Text(
              share == null ? '—' : formatEuro(share!.totalShareCents),
              style: AppTypography.tabularCurrency(
                theme.textTheme.titleSmall?.copyWith(
                  color: palette.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
