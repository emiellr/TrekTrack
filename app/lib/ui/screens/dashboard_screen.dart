import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../domain/member.dart';
import '../../domain/payer_selection.dart';
import '../../domain/receipt.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../shell/editorial_layout.dart';
import '../widgets/editorial_illustrations.dart';
import '../widgets/lunch_statistics_card.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final Set<String> _selectedMemberIds = {};

  void _toggleMember(String memberId) {
    setState(() {
      if (!_selectedMemberIds.add(memberId)) {
        _selectedMemberIds.remove(memberId);
      }
    });
  }

  void _selectAllMembers(List<Member> members) {
    setState(() {
      _selectedMemberIds
        ..clear()
        ..addAll(members.map((m) => m.id));
    });
  }

  void _clearSelectedMembers() {
    setState(() {
      _selectedMemberIds.clear();
    });
  }

  Future<void> _openPrefilledReceipt(
    Member suggestedPayer,
    Set<String> selectedMemberIds,
  ) async {
    final saved = await context.push<bool>(
      '/bonnetje/nieuw',
      extra: ReceiptPrefill(
        payerId: suggestedPayer.id,
        participantIds: selectedMemberIds.toList(),
      ),
    );
    if (saved == true && mounted) {
      setState(() {
        _selectedMemberIds.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(activeMembersProvider);
    final statsAsync = ref.watch(lunchStatisticsProvider);
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final isDesktop = EditorialLayout.isDesktop(context);

    return Scaffold(
      floatingActionButton: isDesktop
          ? null
          : FloatingActionButton.extended(
              key: const Key('new-receipt-button'),
              onPressed: () => context.push('/bonnetje/nieuw'),
              backgroundColor: palette.spotlight,
              foregroundColor: palette.onSpotlight,
              elevation: 0,
              focusElevation: 0,
              hoverElevation: 0,
              highlightElevation: 0,
              shape: StadiumBorder(
                side: BorderSide(
                  color: palette.onSpotlight.withValues(alpha: 0.16),
                  width: 1,
                ),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Nieuw bonnetje'),
            ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(activeMembersProvider);
          ref.invalidate(lunchStatisticsProvider);
          await Future.wait([
            ref.read(activeMembersProvider.future),
            ref.read(lunchStatisticsProvider.future),
          ]);
        },
        child: membersAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Kan leden niet laden.',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: palette.negative.ink,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => ref.invalidate(activeMembersProvider),
                child: const Text('Opnieuw proberen'),
              ),
            ],
          ),
          data: (members) {
            if (members.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                children: const [
                  EditorialEmptyState(
                    illustration: EditorialIllustrationKind.emptyMembers,
                    title: 'Geen actieve leden gevonden.',
                    subtitle:
                        'Voeg een lid toe via Beheer om samen de lunchbalans bij te houden.',
                  ),
                ],
              );
            }

            final activeIds = members.map((m) => m.id).toSet();
            final effectiveSelectedIds =
                _selectedMemberIds.intersection(activeIds);
            final suggestedPayer = selectSuggestedPayer(
              members,
              effectiveSelectedIds,
            );

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(
                    context: context,
                    members: members,
                    suggestedPayer: suggestedPayer,
                    selectedMemberIds: effectiveSelectedIds,
                  ),
                  for (final member in members) ...[
                    const SizedBox(height: 8),
                    _buildMemberTile(
                      context: context,
                      member: member,
                      isSelected: effectiveSelectedIds.contains(member.id),
                      isSuggestedPayer: suggestedPayer?.id == member.id,
                    ),
                  ],
                  statsAsync.when(
                    data: (stats) => Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: LunchStatisticsCard(stats: stats),
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader({
    required BuildContext context,
    required List<Member> members,
    required Member? suggestedPayer,
    required Set<String> selectedMemberIds,
  }) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final selectedCount = selectedMemberIds.length;
    final participantLabel =
        selectedCount == 1 ? '1 deelnemer' : '$selectedCount deelnemers';
    final allSelected = members.isNotEmpty && selectedCount == members.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Lunchbalans',
          style: theme.textTheme.headlineMedium?.copyWith(
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                'Wie gaat er mee?',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: palette.ink,
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  key: const Key('select-all-members'),
                  onPressed:
                      allSelected ? null : () => _selectAllMembers(members),
                  child: const Text('Iedereen'),
                ),
                TextButton(
                  key: const Key('clear-selected-members'),
                  onPressed: selectedCount == 0 ? null : _clearSelectedMembers,
                  child: const Text('Niemand'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (suggestedPayer != null)
          Card(
            key: const Key('suggested-payer-card'),
            elevation: 0,
            color: palette.warmCream,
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
                        Icons.payments_outlined,
                        size: 18,
                        color: palette.amber.ink,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Aan de beurt om te betalen ($participantLabel)',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: palette.amber.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          suggestedPayer.name,
                          key: const Key('suggested-payer-name'),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: palette.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        formatEuro(suggestedPayer.balanceCents),
                        key: const Key('suggested-payer-balance'),
                        style: AppTypography.tabularCurrency(
                          theme.textTheme.titleMedium?.copyWith(
                            color: palette.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('fill-receipt-button'),
                      style: AppButtonStyles.spotlight(context),
                      onPressed: () => _openPrefilledReceipt(
                        suggestedPayer,
                        selectedMemberIds,
                      ),
                      icon: const Icon(Icons.receipt_long),
                      label: const Text('Bonnetje invullen'),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Text(
            'Tik op wie er vandaag meegaat om te zien wie er aan de beurt is.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: palette.inkMuted,
            ),
          ),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _buildMemberTile({
    required BuildContext context,
    required Member member,
    required bool isSelected,
    required bool isSuggestedPayer,
  }) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final isDark = theme.brightness == Brightness.dark;
    final balanceColor = member.balanceCents < 0
        ? palette.negative.ink
        : member.balanceCents > 0
            ? palette.positive.ink
            : palette.ink;

    final cardColor = isSuggestedPayer
        ? palette.warmCream
        : isSelected
            ? palette.softCream
            : palette.surface;

    final borderSide = isSuggestedPayer
        ? BorderSide(
            color: isDark ? palette.spotlight : palette.ink,
            width: 2,
          )
        : BorderSide(
            color: isSelected ? palette.borderWarm : palette.border,
            width: 1,
          );

    return Card(
      key: Key('member-tile-${member.id}'),
      elevation: 0,
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: borderSide,
      ),
      child: ListTile(
        onTap: () => _toggleMember(member.id),
        leading: Checkbox(
          value: isSelected,
          onChanged: (_) => _toggleMember(member.id),
        ),
        title: Text(
          member.name,
          style: theme.textTheme.titleSmall?.copyWith(
            color: palette.ink,
            fontWeight: isSuggestedPayer ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
        subtitle: isSuggestedPayer
            ? Text(
                'Aan de beurt',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: palette.amber.ink,
                  fontWeight: FontWeight.w700,
                ),
              )
            : null,
        trailing: Text(
          formatEuro(member.balanceCents),
          style: AppTypography.tabularCurrency(
            theme.textTheme.titleMedium?.copyWith(
              color: balanceColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
