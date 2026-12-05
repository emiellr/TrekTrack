import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../domain/member.dart';
import '../../domain/settlement.dart';
import '../../theme/app_theme.dart';

/// Reusable widget displaying recorded [Settlement]s alongside resolved
/// [Member] names (including archived members).
class SettlementsListSection extends StatelessWidget {
  const SettlementsListSection({
    super.key,
    required this.settlements,
    required this.membersById,
    this.busySettlementIds = const {},
    this.onDelete,
    this.emptyMessage = 'Nog geen verrekeningen vastgelegd.',
  });

  final List<Settlement> settlements;
  final Map<String, Member> membersById;
  final Set<String> busySettlementIds;
  final Future<void> Function(Settlement settlement)? onDelete;
  final String emptyMessage;

  static final DateFormat _nlDateFormat = DateFormat('dd-MM-yyyy');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;

    if (settlements.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          emptyMessage,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: palette.inkMuted,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final settlement in settlements) ...[
          _SettlementTile(
            settlement: settlement,
            member: membersById[settlement.memberId],
            dateLabel: _nlDateFormat.format(settlement.date),
            isBusy: busySettlementIds.contains(settlement.id),
            onDelete: onDelete == null ? null : () => onDelete!(settlement),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _SettlementTile extends StatelessWidget {
  const _SettlementTile({
    required this.settlement,
    required this.member,
    required this.dateLabel,
    required this.isBusy,
    this.onDelete,
  });

  final Settlement settlement;
  final Member? member;
  final String dateLabel;
  final bool isBusy;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final isPositive = settlement.amountCents > 0;
    final amountTone = isPositive ? palette.positive : palette.negative;

    final memberName = member?.displayName ?? 'Onbekend lid';

    return Card(
      key: Key('settlement-tile-${settlement.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: amountTone.surface,
                border: Border.all(color: amountTone.mid, width: 1),
              ),
              child: Icon(
                Icons.swap_horiz,
                size: 20,
                color: amountTone.ink,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          memberName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: palette.ink,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        formatSignedEuro(settlement.amountCents),
                        style: AppTypography.tabularCurrency(
                          theme.textTheme.titleMedium?.copyWith(
                            color: amountTone.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: palette.sky.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: palette.sky.mid,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          'Verrekening',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: palette.sky.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        dateLabel,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.inkMuted,
                        ),
                      ),
                    ],
                  ),
                  if (settlement.note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      settlement.note,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.inkMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onDelete != null) ...[
              const SizedBox(width: 4),
              IconButton(
                key: Key('delete-settlement-${settlement.id}'),
                tooltip: 'Verrekening verwijderen',
                icon: Icon(
                  Icons.delete_outline,
                  color: palette.negative.ink,
                ),
                onPressed: isBusy ? null : onDelete,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
