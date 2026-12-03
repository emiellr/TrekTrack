import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../domain/member.dart';
import '../../domain/settlement.dart';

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

    if (settlements.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          emptyMessage,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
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
    final isPositive = settlement.amountCents > 0;
    final amountColor =
        isPositive ? theme.colorScheme.primary : theme.colorScheme.error;

    final memberName = member != null
        ? (member!.archived ? '${member!.name} (gearchiveerd)' : member!.name)
        : 'Onbekend lid';

    return Card(
      key: Key('settlement-tile-${settlement.id}'),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.secondaryContainer,
          foregroundColor: theme.colorScheme.onSecondaryContainer,
          child: const Icon(Icons.swap_horiz),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                memberName,
                style: theme.textTheme.titleMedium,
              ),
            ),
            Text(
              formatSignedEuro(settlement.amountCents),
              style: theme.textTheme.titleMedium?.copyWith(
                color: amountColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              'Verrekening • $dateLabel',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (settlement.note.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(settlement.note),
            ],
          ],
        ),
        trailing: onDelete == null
            ? null
            : IconButton(
                key: Key('delete-settlement-${settlement.id}'),
                tooltip: 'Verrekening verwijderen',
                icon: const Icon(Icons.delete_outline),
                onPressed: isBusy ? null : onDelete,
              ),
      ),
    );
  }
}
