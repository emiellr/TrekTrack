import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../domain/member.dart';
import '../../domain/receipt.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../shell/editorial_layout.dart';
import '../widgets/receipt_locked_banner.dart';

class ReceiptDetailScreen extends ConsumerStatefulWidget {
  const ReceiptDetailScreen({
    super.key,
    required this.receiptId,
  });

  final String receiptId;

  @override
  ConsumerState<ReceiptDetailScreen> createState() =>
      _ReceiptDetailScreenState();
}

class _ReceiptDetailScreenState extends ConsumerState<ReceiptDetailScreen> {
  static final DateFormat _nlDateFormat = DateFormat('dd-MM-yyyy');
  bool _isDeleting = false;

  Future<void> _confirmAndDelete(Receipt receipt) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final dialogTheme = Theme.of(dialogContext);
        final dialogPalette = dialogContext.editorialPalette;
        final destructiveConfirmStyle =
            AppButtonStyles.primary(dialogContext).copyWith(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return dialogPalette.negative.ink.withValues(alpha: 0.4);
            }
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.pressed)) {
              return dialogPalette.negative.vivid;
            }
            return dialogPalette.negative.ink;
          }),
          foregroundColor: WidgetStatePropertyAll<Color>(
            dialogTheme.colorScheme.onError,
          ),
        );

        return AlertDialog(
          title: const Text('Bonnetje verwijderen?'),
          content: const Text(
            'Weet je zeker dat je dit bonnetje wilt verwijderen? '
            'De lunchbalansen worden direct opnieuw berekend.',
          ),
          actions: [
            TextButton(
              style: AppButtonStyles.text(dialogContext),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annuleren'),
            ),
            FilledButton(
              key: const Key('confirm-delete-receipt'),
              style: destructiveConfirmStyle,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Verwijderen'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isDeleting = true;
    });

    try {
      final repository = ref.read(trekTrackRepositoryProvider);
      await repository.deleteReceipt(receipt.id);
      ref.invalidate(activeMembersProvider);
      ref.invalidate(allMembersProvider);
      ref.invalidate(receiptsProvider);
      ref.invalidate(receiptDetailProvider(receipt.id));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bonnetje verwijderd.')),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/geschiedenis');
      }
    } on ReceiptException catch (e) {
      if (!mounted) return;
      setState(() {
        _isDeleting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isDeleting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Verwijderen van bonnetje is mislukt.')),
      );
    }
  }

  String _memberName(Map<String, Member> membersById, String id) {
    if (id.isEmpty) return 'Onbekend';
    return membersById[id]?.displayName ?? 'Onbekend';
  }

  @override
  Widget build(BuildContext context) {
    final receiptAsync = ref.watch(receiptDetailProvider(widget.receiptId));
    final membersAsync = ref.watch(allMembersProvider);
    final auth = ref.watch(authStateProvider);
    final theme = Theme.of(context);
    final palette = context.editorialPalette;

    final isAdmin = auth.member?.isAdmin ?? false;
    final members = membersAsync.valueOrNull ?? const <Member>[];
    final membersById = <String, Member>{
      for (final m in members) m.id: m,
    };

    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: palette.canvas,
        surfaceTintColor: Colors.transparent,
        title: const Text('Bonnetje'),
        leading: IconButton(
          tooltip: 'Terug',
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/geschiedenis');
            }
          },
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: palette.border,
          ),
        ),
      ),
      body: receiptAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Kan bonnetje niet laden.',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: palette.negative.ink,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () =>
                      ref.invalidate(receiptDetailProvider(widget.receiptId)),
                  child: const Text('Opnieuw proberen'),
                ),
              ],
            ),
          ),
        ),
        data: (receipt) {
          if (receipt == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Bonnetje niet gevonden.'),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => context.go('/geschiedenis'),
                      child: const Text('Terug naar geschiedenis'),
                    ),
                  ],
                ),
              ),
            );
          }

          final isReimbursed = receipt.isReimbursed;
          final isLockedForMember = receipt.isLockedFor(auth.member);
          final statusTone = isReimbursed ? palette.positive : palette.amber;

          final destructiveOutlineStyle =
              AppButtonStyles.outlined(context).copyWith(
            foregroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.disabled)) {
                return palette.negative.ink.withValues(alpha: 0.4);
              }
              if (states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.pressed)) {
                return theme.colorScheme.onError;
              }
              return palette.negative.ink;
            }),
            backgroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.disabled)) {
                return Colors.transparent;
              }
              if (states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.pressed)) {
                return palette.negative.ink;
              }
              return Colors.transparent;
            }),
            side: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.disabled)) {
                return BorderSide(
                  color: palette.negative.ink.withValues(alpha: 0.35),
                  width: 2,
                );
              }
              if (states.contains(WidgetState.focused)) {
                return BorderSide(color: palette.focusRing, width: 2);
              }
              return BorderSide(color: palette.negative.ink, width: 2);
            }),
          );

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 88),
            child: EditorialContentColumn(
              maxWidth: 720,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isLockedForMember) ...[
                    const ReceiptLockedBanner(),
                    const SizedBox(height: 16),
                  ] else if (isReimbursed && isAdmin) ...[
                    Card(
                      key: const Key('receipt-admin-override-banner'),
                      elevation: 0,
                      color: palette.amber.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                        side: BorderSide(color: palette.amber.mid, width: 1),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.admin_panel_settings_outlined,
                              size: 20,
                              color: palette.amber.ink,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Fruitvergoeding is vergoed. Als beheerder kun je dit bonnetje nog bewerken of verwijderen.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: palette.amber.ink,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  // General summary card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Overzicht',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _DetailRow(
                            label: 'Datum',
                            value: _nlDateFormat.format(receipt.date),
                          ),
                          _DetailRow(
                            label: 'Betaler',
                            value: _memberName(membersById, receipt.payerId),
                          ),
                          _DetailRow(
                            key: const Key('receipt-detail-total'),
                            label: 'Totaalbedrag',
                            value: formatEuro(receipt.totalCents),
                            isTabular: true,
                          ),
                          _DetailRow(
                            key: const Key('receipt-detail-lunch'),
                            label: 'Lunchtotaal',
                            value: formatEuro(receipt.lunchCents),
                            isTabular: true,
                          ),
                          _DetailRow(
                            key: const Key('receipt-detail-fruit'),
                            label: 'Fruittotaal',
                            value: formatEuro(receipt.fruitCents),
                            isTabular: true,
                          ),
                          _DetailRow(
                            label: 'Fruitvergoeding',
                            valueWidget: Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: statusTone.surface,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: statusTone.mid,
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  isReimbursed ? 'Vergoed' : 'Open',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: statusTone.ink,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          _DetailRow(
                            label: 'Notitie',
                            value: receipt.note.isNotEmpty
                                ? receipt.note
                                : 'Geen notitie',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Participants breakdown
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Deelnemers (${receipt.participants.length})',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (receipt.participants.isEmpty)
                            Text(
                              'Geen lunchdeelnemers (alleen fruit).',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: palette.inkMuted,
                              ),
                            )
                          else
                            for (final p in receipt.participants)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  _memberName(membersById, p.memberId),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: palette.ink,
                                  ),
                                ),
                                subtitle: p.personalExtraCents > 0
                                    ? Text(
                                        'incl. ${formatEuro(p.personalExtraCents)} persoonlijk extra',
                                        style: AppTypography.tabularCurrency(
                                          theme.textTheme.bodySmall?.copyWith(
                                            color: palette.inkMuted,
                                          ),
                                        ),
                                      )
                                    : null,
                                trailing: Text(
                                  formatEuro(p.shareCents),
                                  style: AppTypography.tabularCurrency(
                                    theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: palette.ink,
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                  // Optional receipt items breakdown
                  if (receipt.items.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Card(
                      key: const Key('receipt-detail-items'),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Artikelen (${receipt.items.length})',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (final item in receipt.items)
                              ListTile(
                                key: Key('receipt-detail-item-${item.id}'),
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  item.quantity > 1
                                      ? '${item.quantity}× ${item.name}'
                                      : item.name,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: palette.ink,
                                  ),
                                ),
                                subtitle: Text(
                                  item.assignedToId != null &&
                                          item.assignedToId!.isNotEmpty
                                      ? '${item.category.dutchLabel} • Voor ${_memberName(membersById, item.assignedToId!)}'
                                      : item.category.dutchLabel,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: palette.inkMuted,
                                  ),
                                ),
                                trailing: Text(
                                  formatEuro(item.amountCents),
                                  style: AppTypography.tabularCurrency(
                                    theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: palette.ink,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  // Optional photo section
                  if (receipt.photoUrl.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bonnetjesfoto',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 12),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: palette.border,
                                  width: 1,
                                ),
                              ),
                              child: ClipRRect(
                                key: const Key('receipt-detail-photo'),
                                borderRadius: BorderRadius.circular(9),
                                child: Image.network(
                                  receipt.photoUrl,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => Container(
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
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  // Audit info card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Auditgegevens',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Aangemaakt door: ${_memberName(membersById, receipt.createdBy)}',
                            key: const Key('receipt-created-by'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: palette.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Laatst bewerkt door: ${_memberName(membersById, receipt.updatedBy)}',
                            key: const Key('receipt-updated-by'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: palette.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!isLockedForMember) ...[
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            key: const Key('receipt-edit-button'),
                            style: AppButtonStyles.primary(context),
                            onPressed: _isDeleting
                                ? null
                                : () => context.push(
                                      '/geschiedenis/${receipt.id}/bewerken',
                                    ),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text('Bewerken'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('receipt-delete-button'),
                            onPressed: _isDeleting
                                ? null
                                : () => _confirmAndDelete(receipt),
                            style: destructiveOutlineStyle,
                            icon: _isDeleting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.delete_outline, size: 18),
                            label: const Text('Verwijderen'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    super.key,
    required this.label,
    this.value,
    this.valueWidget,
    this.isTabular = false,
  }) : assert(value != null || valueWidget != null);

  final String label;
  final String? value;
  final Widget? valueWidget;
  final bool isTabular;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final baseValueStyle = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
      color: palette.ink,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 136,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: palette.inkMuted,
              ),
            ),
          ),
          Expanded(
            child: valueWidget ??
                Text(
                  value!,
                  style: isTabular
                      ? AppTypography.tabularCurrency(baseValueStyle)
                      : baseValueStyle,
                ),
          ),
        ],
      ),
    );
  }
}
