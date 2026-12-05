import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../domain/lunch_statistics.dart';
import '../../theme/app_theme.dart';
import 'editorial_badge_pill.dart';

class LunchStatisticsCard extends StatelessWidget {
  const LunchStatisticsCard({
    super.key,
    required this.stats,
  });

  final LunchStatistics stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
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
      elevation: 0,
      color: palette.softCream,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: BorderSide(color: palette.borderWarm, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.insights_outlined,
                  size: 18,
                  color: palette.sky.ink,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Lunchstatistieken',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: palette.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                EditorialBadgePill(
                  textKey: const Key('lunch-stats-run-count'),
                  label: runLabel,
                  backgroundColor: palette.surface,
                  borderColor: palette.borderWarm,
                  foregroundColor: palette.inkMuted,
                  textStyle: theme.textTheme.labelMedium?.copyWith(
                    color: palette.inkMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Gem. lunch p.p.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: palette.inkMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  avgLabel,
                  key: const Key('lunch-stats-avg-cost'),
                  style: AppTypography.tabularCurrency(
                    theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                    ),
                  ),
                ),
              ],
            ),
            if (activeMembers.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Keer betaald',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final stat in activeMembers)
                    if (stat.timesPaid > 0)
                      EditorialBadgePill.tone(
                        palette.sky,
                        containerKey: Key('lunch-stats-member-${stat.memberId}'),
                        label: '${stat.memberName} · ${stat.timesPaid}×',
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        textStyle: AppTypography.tabularCurrency(
                          theme.textTheme.labelMedium?.copyWith(
                            color: palette.sky.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    else
                      EditorialBadgePill(
                        containerKey: Key('lunch-stats-member-${stat.memberId}'),
                        label: '${stat.memberName} · ${stat.timesPaid}×',
                        backgroundColor: palette.surface,
                        borderColor: palette.border,
                        foregroundColor: palette.inkMuted,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        textStyle: AppTypography.tabularCurrency(
                          theme.textTheme.labelMedium?.copyWith(
                            color: palette.inkMuted,
                            fontWeight: FontWeight.w500,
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
