import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../domain/fruit_reimbursement.dart';
import '../../domain/member.dart';
import '../../domain/month_key.dart';
import '../../domain/receipt.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../widgets/editorial_badge_pill.dart';
import '../widgets/editorial_illustrations.dart';
import '../widgets/editorial_interactive_card.dart';

class FruitScreen extends ConsumerStatefulWidget {
  const FruitScreen({super.key});

  @override
  ConsumerState<FruitScreen> createState() => _FruitScreenState();
}

class _FruitScreenState extends ConsumerState<FruitScreen> {
  static final DateFormat _nlDateFormat = DateFormat('dd-MM-yyyy');

  late MonthKey _selectedMonth;
  final Set<String> _expandedMemberIds = <String>{};
  bool _isMutating = false;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    final now = ref.read(nowProvider)();
    _selectedMonth = MonthKey.fromDate(now);
  }

  List<MonthKey> _monthOptions(MonthKey currentMonth) {
    final nowMonth = MonthKey.fromDate(ref.read(nowProvider)());
    final set = <MonthKey>{currentMonth, nowMonth};
    for (var i = 0; i < 12; i++) {
      set.add(nowMonth.shift(-i));
    }
    final list = set.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  Future<void> _refreshMonth() async {
    final month = _selectedMonth;
    ref.invalidate(monthlyFruitSummariesProvider(month));
    ref.invalidate(monthlyFruitReceiptsProvider(month));
    ref.invalidate(allMembersProvider);
    await Future.wait([
      ref.read(monthlyFruitSummariesProvider(month).future),
      ref.read(monthlyFruitReceiptsProvider(month).future),
      ref.read(allMembersProvider.future),
    ]);
  }

  Future<void> _markStatus({
    required ReceiptFruitStatus status,
    List<String>? receiptIds,
    String? memberId,
    MonthKey? month,
  }) async {
    if (_isMutating) return;
    setState(() {
      _isMutating = true;
    });

    final selectedMonth = _selectedMonth;
    try {
      final repo = ref.read(trekTrackRepositoryProvider);
      final result = await repo.markFruitReimbursements(
        status: status,
        receiptIds: receiptIds,
        memberId: memberId,
        month: month,
      );

      ref.invalidate(monthlyFruitSummariesProvider(selectedMonth));
      ref.invalidate(monthlyFruitReceiptsProvider(selectedMonth));
      ref.invalidate(receiptsProvider);
      for (final id in result.updatedIds) {
        ref.invalidate(receiptDetailProvider(id));
      }

      if (!mounted) return;
      final label = status == ReceiptFruitStatus.reimbursed
          ? 'als uitbetaald gemarkeerd'
          : 'teruggezet op open';
      final count = result.updatedCount;
      final message = count == 0
          ? 'Geen wijzigingen nodig.'
          : count == 1
              ? '1 bonnetje $label.'
              : '$count bonnetjes $label.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } on FruitReimbursementException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bijwerken van fruitvergoeding is mislukt.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isMutating = false;
        });
      }
    }
  }

  Future<void> _exportCsv({
    required MonthKey month,
    required List<Receipt> receipts,
    required Map<String, Member> membersById,
    required List<MonthlyFruitSummary> summaries,
  }) async {
    if (_isExporting || receipts.isEmpty) return;
    setState(() {
      _isExporting = true;
    });

    try {
      final summariesByMemberId = <String, MonthlyFruitSummary>{
        for (final s in summaries) s.memberId: s,
      };
      final csv = buildFruitReimbursementsCsv(
        month: month,
        receipts: receipts,
        membersById: membersById,
        summariesByMemberId: summariesByMemberId,
      );
      final filename = fruitReimbursementsCsvFilename(month);
      await ref.read(fileDownloaderProvider).downloadText(
            filename: filename,
            content: csv,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('CSV geëxporteerd: $filename')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Exporteren naar CSV is mislukt.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isExporting = false;
        });
      }
    }
  }

  Future<void> _downloadPhoto(Receipt receipt) async {
    if (!receipt.hasPhoto) return;
    final filename =
        receipt.photo.isNotEmpty ? receipt.photo : 'bonnetje-${receipt.id}.jpg';
    await ref.read(fileDownloaderProvider).downloadUrl(
          url: receipt.photoUrl,
          filename: filename,
        );
  }

  Future<void> _showPhotoPreview(Receipt receipt) async {
    if (!receipt.hasPhoto) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        final palette = dialogContext.editorialPalette;
        return Dialog(
          key: const Key('fruit-photo-preview-dialog'),
          elevation: 0,
          backgroundColor: palette.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.dialogRadius),
            side: BorderSide(color: palette.border, width: 1),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Bonnetjesfoto (${_nlDateFormat.format(receipt.date)})',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Sluiten',
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(dialogContext).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppTheme.inputRadius),
                        border: Border.all(color: palette.border, width: 1),
                        color: palette.surfaceSubtle,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.network(
                        receipt.photoUrl,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => Container(
                          height: 180,
                          padding: const EdgeInsets.all(16),
                          alignment: Alignment.center,
                          color: palette.surfaceSubtle,
                          child: Text(
                            'Foto kan momenteel niet worden weergegeven.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: palette.inkMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('fruit-photo-dialog-download'),
                        onPressed: () => _downloadPhoto(receipt),
                        icon: const Icon(Icons.download_outlined, size: 18),
                        label: const Text('Downloaden'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        child: const Text('Sluiten'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final month = _selectedMonth;
    final summariesAsync = ref.watch(monthlyFruitSummariesProvider(month));
    final receiptsAsync = ref.watch(monthlyFruitReceiptsProvider(month));
    final membersAsync = ref.watch(allMembersProvider);
    final auth = ref.watch(authStateProvider);
    final theme = Theme.of(context);
    final palette = context.editorialPalette;

    final isAdmin = auth.member?.isAdmin ?? false;
    final members = membersAsync.valueOrNull ?? const <Member>[];
    final membersById = <String, Member>{
      for (final m in members) m.id: m,
    };
    final fruitReceipts = receiptsAsync.valueOrNull ?? const <Receipt>[];
    final monthOptions = _monthOptions(month);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _refreshMonth,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
          children: [
            // Month selector bar
            Card(
              color: palette.softCream,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                side: BorderSide(color: palette.borderWarm, width: 1),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    IconButton(
                      key: const Key('fruit-prev-month'),
                      tooltip: 'Vorige maand',
                      icon: const Icon(Icons.chevron_left),
                      color: palette.ink,
                      onPressed: () {
                        setState(() {
                          _selectedMonth = _selectedMonth.shift(-1);
                          _expandedMemberIds.clear();
                        });
                      },
                    ),
                    Expanded(
                      child: Center(
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<MonthKey>(
                            key: const Key('fruit-month-selector'),
                            value: month,
                            alignment: Alignment.center,
                            dropdownColor: palette.surface,
                            iconEnabledColor: palette.ink,
                            items: [
                              for (final option in monthOptions)
                                DropdownMenuItem<MonthKey>(
                                  value: option,
                                  child: Text(
                                    option.dutchName,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: palette.ink,
                                    ),
                                  ),
                                ),
                            ],
                            onChanged: (value) {
                              if (value == null || value == _selectedMonth) {
                                return;
                              }
                              setState(() {
                                _selectedMonth = value;
                                _expandedMemberIds.clear();
                              });
                            },
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('fruit-next-month'),
                      tooltip: 'Volgende maand',
                      icon: const Icon(Icons.chevron_right),
                      color: palette.ink,
                      onPressed: () {
                        setState(() {
                          _selectedMonth = _selectedMonth.shift(1);
                          _expandedMemberIds.clear();
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            summariesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kan fruitoverzicht niet laden.',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: palette.negative.ink,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () {
                          ref.invalidate(monthlyFruitSummariesProvider(month));
                          ref.invalidate(monthlyFruitReceiptsProvider(month));
                        },
                        child: const Text('Opnieuw proberen'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (summaries) {
                var totalOpenCents = 0;
                var totalReimbursedCents = 0;
                var totalAllCents = 0;
                for (final s in summaries) {
                  totalOpenCents += s.openCents;
                  totalReimbursedCents += s.reimbursedCents;
                  totalAllCents += s.totalCents;
                }

                final receiptsByMember = <String, List<Receipt>>{};
                for (final r in fruitReceipts) {
                  receiptsByMember.putIfAbsent(r.payerId, () => []).add(r);
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Summary totals + CSV export card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              spacing: 16,
                              runSpacing: 12,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Wrap(
                                  spacing: 24,
                                  runSpacing: 12,
                                  children: [
                                    _SummaryMetric(
                                      key: const Key('fruit-total-open'),
                                      label: 'Open',
                                      value: formatEuro(totalOpenCents),
                                      valueColor: totalOpenCents > 0
                                          ? palette.amber.ink
                                          : palette.ink,
                                    ),
                                    _SummaryMetric(
                                      key: const Key('fruit-total-reimbursed'),
                                      label: 'Uitbetaald',
                                      value: formatEuro(totalReimbursedCents),
                                      valueColor: palette.positive.ink,
                                    ),
                                    _SummaryMetric(
                                      key: const Key('fruit-total-all'),
                                      label: 'Totaal',
                                      value: formatEuro(totalAllCents),
                                      valueColor: palette.ink,
                                    ),
                                  ],
                                ),
                                OutlinedButton.icon(
                                  key: const Key('fruit-export-csv'),
                                  onPressed:
                                      fruitReceipts.isEmpty || _isExporting
                                          ? null
                                          : () => _exportCsv(
                                                month: month,
                                                receipts: fruitReceipts,
                                                membersById: membersById,
                                                summaries: summaries,
                                              ),
                                  icon: const Icon(Icons.download_outlined),
                                  label: const Text('Exporteer CSV'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (summaries.isEmpty)
                      EditorialEmptyState(
                        illustration: EditorialIllustrationKind.emptyFruit,
                        title: 'Geen fruitvergoedingen in ${month.dutchName}.',
                        subtitle:
                            'Bonnetjes met fruitkosten voor deze maand verschijnen hier automatisch.',
                      )
                    else
                      for (final summary in summaries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _MemberFruitCard(
                            summary: summary,
                            receipts: receiptsByMember[summary.memberId] ??
                                const <Receipt>[],
                            isExpanded:
                                _expandedMemberIds.contains(summary.memberId),
                            isAdmin: isAdmin,
                            isMutating: _isMutating,
                            dateFormat: _nlDateFormat,
                            onToggleExpand: () {
                              setState(() {
                                if (!_expandedMemberIds
                                    .remove(summary.memberId)) {
                                  _expandedMemberIds.add(summary.memberId);
                                }
                              });
                            },
                            onBulkMark: (status) => _markStatus(
                              status: status,
                              memberId: summary.memberId,
                              month: month,
                            ),
                            onToggleReceiptStatus: (receipt) => _markStatus(
                              status: receipt.fruitStatus ==
                                      ReceiptFruitStatus.reimbursed
                                  ? ReceiptFruitStatus.open
                                  : ReceiptFruitStatus.reimbursed,
                              receiptIds: [receipt.id],
                            ),
                            onViewPhoto: _showPhotoPreview,
                            onDownloadPhoto: _downloadPhoto,
                            onOpenReceipt: (receipt) =>
                                context.push('/geschiedenis/${receipt.id}'),
                          ),
                        ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    super.key,
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: palette.inkMuted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTypography.tabularCurrency(
            theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _MemberFruitCard extends StatefulWidget {
  const _MemberFruitCard({
    required this.summary,
    required this.receipts,
    required this.isExpanded,
    required this.isAdmin,
    required this.isMutating,
    required this.dateFormat,
    required this.onToggleExpand,
    required this.onBulkMark,
    required this.onToggleReceiptStatus,
    required this.onViewPhoto,
    required this.onDownloadPhoto,
    required this.onOpenReceipt,
  });

  final MonthlyFruitSummary summary;
  final List<Receipt> receipts;
  final bool isExpanded;
  final bool isAdmin;
  final bool isMutating;
  final DateFormat dateFormat;
  final VoidCallback onToggleExpand;
  final void Function(ReceiptFruitStatus status) onBulkMark;
  final void Function(Receipt receipt) onToggleReceiptStatus;
  final void Function(Receipt receipt) onViewPhoto;
  final void Function(Receipt receipt) onDownloadPhoto;
  final void Function(Receipt receipt) onOpenReceipt;

  @override
  State<_MemberFruitCard> createState() => _MemberFruitCardState();
}

class _MemberFruitCardState extends State<_MemberFruitCard> {
  bool _headerFocused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final summary = widget.summary;
    final receipts = widget.receipts;
    final isExpanded = widget.isExpanded;
    final isAdmin = widget.isAdmin;
    final isMutating = widget.isMutating;
    final dateFormat = widget.dateFormat;
    final displayName = summary.memberDisplayName;
    final hasOpen = summary.openCents > 0;
    final medallionTone = hasOpen ? palette.amber : palette.positive;
    final receiptCountLabel = summary.receiptCount == 1
        ? '1 bonnetje'
        : '${summary.receiptCount} bonnetjes';

    return EditorialInteractiveCard(
      isFocused: _headerFocused,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: Key('fruit-member-card-${summary.memberId}'),
            onTap: widget.onToggleExpand,
            onFocusChange: (focused) {
              if (_headerFocused != focused) {
                setState(() => _headerFocused = focused);
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: medallionTone.surface,
                      border: Border.all(color: medallionTone.mid, width: 1),
                    ),
                    child: Icon(
                      hasOpen
                          ? Icons.apple_outlined
                          : Icons.check_circle_outline,
                      size: 20,
                      color: medallionTone.ink,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: palette.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            Text(
                              receiptCountLabel,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: palette.inkMuted,
                              ),
                            ),
                            Text(
                              'Open: ${formatEuro(summary.openCents)}',
                              style: AppTypography.tabularCurrency(
                                theme.textTheme.bodySmall?.copyWith(
                                  color: hasOpen
                                      ? palette.amber.ink
                                      : palette.inkMuted,
                                  fontWeight: hasOpen
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            Text(
                              'Uitbetaald: ${formatEuro(summary.reimbursedCents)}',
                              style: AppTypography.tabularCurrency(
                                theme.textTheme.bodySmall?.copyWith(
                                  color: palette.positive.ink,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatEuro(summary.totalCents),
                        style: AppTypography.tabularCurrency(
                          theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      Icon(
                        isExpanded ? Icons.expand_less : Icons.expand_more,
                        color: palette.inkMuted,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isAdmin) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (summary.openCount > 0)
                          FilledButton.icon(
                            key: Key('fruit-bulk-reimburse-${summary.memberId}'),
                            onPressed: isMutating
                                ? null
                                : () =>
                                    widget.onBulkMark(
                                      ReceiptFruitStatus.reimbursed,
                                    ),
                            icon: const Icon(Icons.done_all, size: 18),
                            label: const Text('Alles als uitbetaald markeren'),
                          ),
                        if (summary.reimbursedCount > 0)
                          OutlinedButton.icon(
                            key: Key('fruit-bulk-reopen-${summary.memberId}'),
                            onPressed: isMutating
                                ? null
                                : () =>
                                    widget.onBulkMark(ReceiptFruitStatus.open),
                            icon: const Icon(Icons.undo, size: 18),
                            label: const Text('Alles terugzetten naar open'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (receipts.isEmpty)
                    Text(
                      'Bonnetjes worden geladen...',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.inkMuted,
                      ),
                    )
                  else
                    for (var i = 0; i < receipts.length; i++) ...[
                      if (i > 0) const Divider(height: 16),
                      _FruitReceiptRow(
                        receipt: receipts[i],
                        formattedDate: dateFormat.format(receipts[i].date),
                        isAdmin: isAdmin,
                        isMutating: isMutating,
                        onToggleStatus: () =>
                            widget.onToggleReceiptStatus(receipts[i]),
                        onViewPhoto: () => widget.onViewPhoto(receipts[i]),
                        onDownloadPhoto: () =>
                            widget.onDownloadPhoto(receipts[i]),
                        onOpenDetail: () => widget.onOpenReceipt(receipts[i]),
                      ),
                    ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FruitReceiptRow extends StatelessWidget {
  const _FruitReceiptRow({
    required this.receipt,
    required this.formattedDate,
    required this.isAdmin,
    required this.isMutating,
    required this.onToggleStatus,
    required this.onViewPhoto,
    required this.onDownloadPhoto,
    required this.onOpenDetail,
  });

  final Receipt receipt;
  final String formattedDate;
  final bool isAdmin;
  final bool isMutating;
  final VoidCallback onToggleStatus;
  final VoidCallback onViewPhoto;
  final VoidCallback onDownloadPhoto;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final isReimbursed = receipt.fruitStatus == ReceiptFruitStatus.reimbursed;
    final statusTone = isReimbursed ? palette.positive : palette.amber;

    return Column(
      key: Key('fruit-receipt-row-${receipt.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        formattedDate,
                        style: AppTypography.tabularCurrency(
                          theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      EditorialBadgePill.tone(
                        statusTone,
                        label: isReimbursed ? 'Uitbetaald' : 'Open',
                      ),
                    ],
                  ),
                  if (receipt.note.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      receipt.note,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.inkMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              formatEuro(receipt.fruitCents),
              style: AppTypography.tabularCurrency(
                theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: palette.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (receipt.hasPhoto) ...[
              OutlinedButton.icon(
                key: Key('fruit-photo-view-${receipt.id}'),
                onPressed: onViewPhoto,
                icon: const Icon(Icons.photo_outlined, size: 18),
                label: const Text('Foto bekijken'),
              ),
              IconButton(
                key: Key('fruit-photo-download-${receipt.id}'),
                tooltip: 'Foto downloaden',
                onPressed: onDownloadPhoto,
                icon: const Icon(Icons.download_outlined),
              ),
            ] else
              Text(
                'Geen foto',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            TextButton.icon(
              key: Key('fruit-receipt-detail-${receipt.id}'),
              onPressed: onOpenDetail,
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('Bonnetje'),
            ),
            if (isAdmin)
              OutlinedButton.icon(
                key: Key('fruit-toggle-receipt-${receipt.id}'),
                onPressed: isMutating ? null : onToggleStatus,
                icon: Icon(
                  isReimbursed ? Icons.undo : Icons.check_circle_outline,
                  size: 18,
                ),
                label: Text(
                  isReimbursed ? 'Zet terug op open' : 'Markeer uitbetaald',
                ),
              ),
          ],
        ),
      ],
    );
  }
}
