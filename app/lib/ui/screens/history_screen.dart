import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../domain/member.dart';
import '../../domain/month_key.dart';
import '../../domain/receipt.dart';
import '../../domain/settlement.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../shell/editorial_layout.dart';
import '../widgets/editorial_illustrations.dart';
import '../widgets/settlements_list_section.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  MonthKey? _selectedMonth;
  String? _selectedPayerId;

  static final DateFormat _nlDateFormat = DateFormat('dd-MM-yyyy');

  @override
  Widget build(BuildContext context) {
    final receiptsAsync = ref.watch(receiptsProvider);
    final settlementsAsync = ref.watch(settlementsProvider);
    final membersAsync = ref.watch(allMembersProvider);
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final isDesktop = EditorialLayout.isDesktop(context);

    final members = membersAsync.valueOrNull ?? const <Member>[];
    final membersById = <String, Member>{
      for (final m in members) m.id: m,
    };
    final allSettlements =
        settlementsAsync.valueOrNull ?? const <Settlement>[];

    return Scaffold(
      floatingActionButton: isDesktop
          ? null
          : FloatingActionButton.extended(
              key: const Key('history-new-receipt-button'),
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
          ref.invalidate(receiptsProvider);
          ref.invalidate(settlementsProvider);
          ref.invalidate(allMembersProvider);
          await Future.wait([
            ref.read(receiptsProvider.future),
            ref.read(settlementsProvider.future),
            ref.read(allMembersProvider.future),
          ]);
        },
        child: receiptsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Kan geschiedenis niet laden.',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () {
                  ref.invalidate(receiptsProvider);
                  ref.invalidate(settlementsProvider);
                  ref.invalidate(allMembersProvider);
                },
                child: const Text('Opnieuw proberen'),
              ),
            ],
          ),
          data: (allReceipts) {
            final availableMonths = <MonthKey>{
              for (final r in allReceipts) MonthKey.fromDate(r.date),
              for (final s in allSettlements) MonthKey.fromDate(s.date),
            }.toList()
              ..sort((a, b) => b.compareTo(a));

            final activeMonth =
                _selectedMonth != null && availableMonths.contains(_selectedMonth)
                    ? _selectedMonth
                    : null;

            final payerOptions = List<Member>.from(members)
              ..sort((a, b) =>
                  a.name.toLowerCase().compareTo(b.name.toLowerCase()));
            final activePayerId = _selectedPayerId != null &&
                    payerOptions.any((m) => m.id == _selectedPayerId)
                ? _selectedPayerId
                : null;

            final filteredReceipts = allReceipts.where((r) {
              if (activeMonth != null && MonthKey.fromDate(r.date) != activeMonth) {
                return false;
              }
              if (activePayerId != null && r.payerId != activePayerId) {
                return false;
              }
              return true;
            }).toList();

            final filteredSettlements = allSettlements.where((s) {
              if (activeMonth != null && MonthKey.fromDate(s.date) != activeMonth) {
                return false;
              }
              if (activePayerId != null && s.memberId != activePayerId) {
                return false;
              }
              return true;
            }).toList();

            final hasFilters = activeMonth != null || activePayerId != null;

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              children: [
                // Filter bar
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 220,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Maand',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<MonthKey?>(
                            key: const Key('history-month-filter'),
                            isExpanded: true,
                            value: activeMonth,
                            dropdownColor: palette.surface,
                            borderRadius: BorderRadius.circular(
                              AppTheme.inputRadius,
                            ),
                            iconEnabledColor: palette.inkMuted,
                            style: theme.textTheme.bodyMedium,
                            items: [
                              const DropdownMenuItem<MonthKey?>(
                                value: null,
                                child: Text('Alle maanden'),
                              ),
                              for (final m in availableMonths)
                                DropdownMenuItem<MonthKey?>(
                                  value: m,
                                  child: Text(m.dutchName),
                                ),
                            ],
                            onChanged: (value) {
                              setState(() {
                                _selectedMonth = value;
                              });
                            },
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Betaler',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String?>(
                            key: const Key('history-payer-filter'),
                            isExpanded: true,
                            value: activePayerId,
                            dropdownColor: palette.surface,
                            borderRadius: BorderRadius.circular(
                              AppTheme.inputRadius,
                            ),
                            iconEnabledColor: palette.inkMuted,
                            style: theme.textTheme.bodyMedium,
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Alle betalers'),
                              ),
                              for (final member in payerOptions)
                                DropdownMenuItem<String?>(
                                  value: member.id,
                                  child: Text(member.name),
                                ),
                            ],
                            onChanged: (value) {
                              setState(() {
                                _selectedPayerId = value;
                              });
                            },
                          ),
                        ),
                      ),
                    ),
                    if (hasFilters)
                      TextButton.icon(
                        key: const Key('history-clear-filters'),
                        style: AppButtonStyles.text(context),
                        onPressed: () {
                          setState(() {
                            _selectedMonth = null;
                            _selectedPayerId = null;
                          });
                        },
                        icon: const Icon(Icons.clear, size: 18),
                        label: const Text('Filters wissen'),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (allReceipts.isEmpty && allSettlements.isEmpty)
                  const EditorialEmptyState(
                    key: Key('history-empty-state'),
                    illustration: EditorialIllustrationKind.emptyReceipts,
                    title: 'Nog geen bonnetjes vastgelegd.',
                    subtitle:
                        'Leg een eerste lunch- of fruitbonnetje vast om de geschiedenis te vullen.',
                  )
                else ...[
                  if (allReceipts.isNotEmpty) ...[
                    if (filteredReceipts.isEmpty)
                      const EditorialEmptyState(
                        key: Key('history-filtered-empty-state'),
                        illustration: EditorialIllustrationKind.emptyReceipts,
                        illustrationSize: 100,
                        padding: EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 24,
                        ),
                        title: 'Geen bonnetjes gevonden voor deze filters.',
                        subtitle:
                            'Pas de maand- of betalerfilter aan of wis alle filters.',
                      )
                    else
                      for (final receipt in filteredReceipts)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _ReceiptHistoryCard(
                            receipt: receipt,
                            payerName:
                                membersById[receipt.payerId]?.name ?? 'Onbekend',
                            formattedDate: _nlDateFormat.format(receipt.date),
                            onTap: () =>
                                context.push('/geschiedenis/${receipt.id}'),
                          ),
                        ),
                  ],
                  if (filteredSettlements.isNotEmpty) ...[
                    if (allReceipts.isNotEmpty) const SizedBox(height: 16),
                    Text(
                      'Verrekeningen',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    SettlementsListSection(
                      settlements: filteredSettlements,
                      membersById: membersById,
                    ),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ReceiptHistoryCard extends StatelessWidget {
  const _ReceiptHistoryCard({
    required this.receipt,
    required this.payerName,
    required this.formattedDate,
    required this.onTap,
  });

  final Receipt receipt;
  final String payerName;
  final String formattedDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final isReimbursed = receipt.fruitStatus == ReceiptFruitStatus.reimbursed;
    final isFruitOnly = receipt.lunchCents == 0 && receipt.fruitCents > 0;

    final Color medallionBg;
    final Color medallionBorder;
    final Color medallionFg;
    final IconData medallionIcon;
    if (isReimbursed) {
      medallionBg = palette.positive.surface;
      medallionBorder = palette.positive.mid;
      medallionFg = palette.positive.ink;
      medallionIcon = Icons.lock_outline;
    } else if (isFruitOnly) {
      medallionBg = palette.amber.surface;
      medallionBorder = palette.amber.mid;
      medallionFg = palette.amber.ink;
      medallionIcon = Icons.apple_outlined;
    } else {
      medallionBg = palette.warmCream;
      medallionBorder = palette.borderWarm;
      medallionFg = palette.ink;
      medallionIcon = Icons.receipt_long_outlined;
    }

    final subtitleParts = <String>[
      formattedDate,
      if (receipt.lunchCents > 0)
        '${receipt.participants.length} ${receipt.participants.length == 1 ? 'deelnemer' : 'deelnemers'}'
      else
        'Alleen fruit',
      if (receipt.note.isNotEmpty) receipt.note,
    ];

    return Card(
      key: Key('receipt-tile-${receipt.id}'),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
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
                  color: medallionBg,
                  border: Border.all(color: medallionBorder, width: 1),
                ),
                child: Icon(
                  medallionIcon,
                  size: 20,
                  color: medallionFg,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            payerName,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: palette.ink,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isReimbursed) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: palette.positive.surface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: palette.positive.mid,
                                width: 1,
                              ),
                            ),
                            child: Text(
                              'Vergoed',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: palette.positive.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitleParts.join(' • '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.inkMuted,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (receipt.lunchCents > 0)
                    Text(
                      'Lunch ${formatEuro(receipt.lunchCents)}',
                      style: AppTypography.tabularCurrency(
                        theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  if (receipt.fruitCents > 0)
                    Text(
                      'Fruit ${formatEuro(receipt.fruitCents)}',
                      style: AppTypography.tabularCurrency(
                        theme.textTheme.bodySmall?.copyWith(
                          color: palette.amber.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
