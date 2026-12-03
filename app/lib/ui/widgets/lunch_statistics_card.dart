import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../domain/lunch_statistics.dart';

class LunchStatisticsCard extends StatelessWidget {
  const LunchStatisticsCard({
    super.key,
    required this.stats,
  });

  final LunchStatistics stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeMembers = stats.activeMemberStats;
    final runLabel = switch (stats.totalLunchRuns) {
      0 => 'Nog geen lunches',
      1 => '1 lunch',
      final n => '$n lunches',
    };
    final avgLabel = stats.hasLunchData
        ? '${formatEuro(stats.avgCostPerParticipantCents)} p.p.'
        : '—';

    return Card(
      key: const Key('lunch-statistics-card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.insights_outlined,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Lunchstatistieken',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  runLabel,
                  key: const Key('lunch-stats-run-count'),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Gem. lunch p.p.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  avgLabel,
                  key: const Key('lunch-stats-avg-cost'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
            if (activeMembers.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Keer betaald',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final stat in activeMembers)
                    Container(
                      key: Key('lunch-stats-member-${stat.memberId}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: stat.timesPaid > 0
                            ? theme.colorScheme.secondaryContainer
                            : theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        '${stat.memberName} · ${stat.timesPaid}×',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: stat.timesPaid > 0
                              ? theme.colorScheme.onSecondaryContainer
                              : theme.colorScheme.onSurfaceVariant,
                          fontWeight: stat.timesPaid > 0
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
