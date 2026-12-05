import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../domain/member.dart';
import '../../domain/receipt.dart';
import '../../state/providers.dart';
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
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bonnetje verwijderen?'),
        content: const Text(
          'Weet je zeker dat je dit bonnetje wilt verwijderen? '
          'De lunchbalansen worden direct opnieuw berekend.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuleren'),
          ),
          FilledButton(
            key: const Key('confirm-delete-receipt'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Verwijderen'),
          ),
        ],
      ),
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

    final isAdmin = auth.member?.isAdmin ?? false;
    final members = membersAsync.valueOrNull ?? const <Member>[];
    final membersById = <String, Member>{
      for (final m in members) m.id: m,
    };

    return Scaffold(
      appBar: AppBar(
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
                    color: theme.colorScheme.error,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonal(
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
                    FilledButton.tonal(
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

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isLockedForMember) ...[
                      const ReceiptLockedBanner(),
                      const SizedBox(height: 16),
                    ] else if (isReimbursed && isAdmin) ...[
                      Card(
                        key: const Key('receipt-admin-override-banner'),
                        color: theme.colorScheme.tertiaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.admin_panel_settings_outlined,
                                color: theme.colorScheme.onTertiaryContainer,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Fruitvergoeding is vergoed. Als beheerder kun je dit bonnetje nog bewerken of verwijderen.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color:
                                        theme.colorScheme.onTertiaryContainer,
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
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Overzicht',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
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
                            ),
                            _DetailRow(
                              key: const Key('receipt-detail-lunch'),
                              label: 'Lunchtotaal',
                              value: formatEuro(receipt.lunchCents),
                            ),
                            _DetailRow(
                              key: const Key('receipt-detail-fruit'),
                              label: 'Fruittotaal',
                              value: formatEuro(receipt.fruitCents),
                            ),
                            _DetailRow(
                              label: 'Fruitvergoeding',
                              value: isReimbursed ? 'Vergoed' : 'Open',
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
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Deelnemers (${receipt.participants.length})',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (receipt.participants.isEmpty)
                              Text(
                                'Geen lunchdeelnemers (alleen fruit).',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              )
                            else
                              for (final p in receipt.participants)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    _memberName(membersById, p.memberId),
                                  ),
                                  subtitle: p.personalExtraCents > 0
                                      ? Text(
                                          'incl. ${formatEuro(p.personalExtraCents)} persoonlijk extra',
                                        )
                                      : null,
                                  trailing: Text(
                                    formatEuro(p.shareCents),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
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
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Artikelen (${receipt.items.length})',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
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
                                  ),
                                  subtitle: Text(
                                    item.assignedToId != null &&
                                            item.assignedToId!.isNotEmpty
                                        ? '${item.category.dutchLabel} • Voor ${_memberName(membersById, item.assignedToId!)}'
                                        : item.category.dutchLabel,
                                  ),
                                  trailing: Text(
                                    formatEuro(item.amountCents),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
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
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Bonnetjesfoto',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 12),
                              ClipRRect(
                                key: const Key('receipt-detail-photo'),
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  receipt.photoUrl,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => Container(
                                    padding: const EdgeInsets.all(16),
                                    alignment: Alignment.center,
                                    color: theme
                                        .colorScheme.surfaceContainerHighest,
                                    child: const Text(
                                      'Foto kan momenteel niet worden weergegeven.',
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
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Auditgegevens',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Aangemaakt door: ${_memberName(membersById, receipt.createdBy)}',
                              key: const Key('receipt-created-by'),
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Laatst bewerkt door: ${_memberName(membersById, receipt.updatedBy)}',
                              key: const Key('receipt-updated-by'),
                              style: theme.textTheme.bodyMedium,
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
                              onPressed: _isDeleting
                                  ? null
                                  : () => context.push(
                                        '/geschiedenis/${receipt.id}/bewerken',
                                      ),
                              icon: const Icon(Icons.edit_outlined),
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
                              style: OutlinedButton.styleFrom(
                                foregroundColor: theme.colorScheme.error,
                              ),
                              icon: _isDeleting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.delete_outline),
                              label: const Text('Verwijderen'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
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
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
