import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../domain/member.dart';
import '../../domain/receipt.dart';
import '../../state/providers.dart';

class NewReceiptScreen extends ConsumerStatefulWidget {
  const NewReceiptScreen({
    super.key,
    this.prefill,
    this.editingReceiptId,
  });

  final ReceiptPrefill? prefill;
  final String? editingReceiptId;

  bool get isEditMode => editingReceiptId != null;

  @override
  ConsumerState<NewReceiptScreen> createState() => _NewReceiptScreenState();
}

class _NewReceiptScreenState extends ConsumerState<NewReceiptScreen> {
  final _lunchController = TextEditingController();
  final _fruitController = TextEditingController();
  final _noteController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  String? _selectedPayerId;
  final Set<String> _selectedParticipantIds = {};
  final Map<String, int> _preservedPersonalExtras = {};
  ReceiptFruitStatus _selectedFruitStatus = ReceiptFruitStatus.open;
  bool _initializedFromData = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  static final DateFormat _nlDateFormat = DateFormat('dd-MM-yyyy');

  static String _formatCentsForInput(int cents) {
    if (cents <= 0) return '';
    final euros = cents ~/ 100;
    final rem = (cents % 100).toString().padLeft(2, '0');
    return '$euros,$rem';
  }

  @override
  void dispose() {
    _lunchController.dispose();
    _fruitController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _initializeDefaultsIfNeeded(
    List<Member> members, {
    Receipt? editingReceipt,
  }) {
    if (_initializedFromData || members.isEmpty) return;
    if (widget.isEditMode && editingReceipt == null) return;
    _initializedFromData = true;

    if (editingReceipt != null) {
      _selectedDate = editingReceipt.date;
      _selectedPayerId = editingReceipt.payerId;
      _lunchController.text = _formatCentsForInput(editingReceipt.lunchCents);
      _fruitController.text = _formatCentsForInput(editingReceipt.fruitCents);
      _noteController.text = editingReceipt.note;
      _selectedFruitStatus = editingReceipt.fruitStatus;
      _selectedParticipantIds
        ..clear()
        ..addAll(editingReceipt.participants.map((p) => p.memberId));
      _preservedPersonalExtras
        ..clear()
        ..addEntries(
          editingReceipt.participants
              .where((p) => p.personalExtraCents > 0)
              .map((p) => MapEntry(p.memberId, p.personalExtraCents)),
        );
      return;
    }

    final activeIds = members.map((m) => m.id).toSet();
    final prefill = widget.prefill;

    if (prefill?.payerId != null && activeIds.contains(prefill!.payerId)) {
      _selectedPayerId = prefill.payerId;
    } else {
      final currentId = ref.read(authStateProvider).member?.id;
      if (currentId != null && activeIds.contains(currentId)) {
        _selectedPayerId = currentId;
      } else {
        _selectedPayerId = members.first.id;
      }
    }

    if (prefill != null && prefill.participantIds.isNotEmpty) {
      for (final id in prefill.participantIds) {
        if (activeIds.contains(id)) {
          _selectedParticipantIds.add(id);
        }
      }
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: const Locale('nl', 'NL'),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _submit(List<Member> selectableMembers) async {
    setState(() {
      _errorMessage = null;
    });

    final payerId = _selectedPayerId;
    if (payerId == null || !selectableMembers.any((m) => m.id == payerId)) {
      setState(() {
        _errorMessage = 'Kies een betaler.';
      });
      return;
    }

    final lunchRaw = _lunchController.text.trim();
    final fruitRaw = _fruitController.text.trim();

    final lunchCents = lunchRaw.isEmpty ? 0 : parseEuroToCents(lunchRaw);
    if (lunchCents == null) {
      setState(() {
        _errorMessage = 'Vul een geldig niet-negatief lunchbedrag in (bijv. 12,50).';
      });
      return;
    }

    final fruitCents = fruitRaw.isEmpty ? 0 : parseEuroToCents(fruitRaw);
    if (fruitCents == null) {
      setState(() {
        _errorMessage = 'Vul een geldig niet-negatief fruitbedrag in (bijv. 4,50).';
      });
      return;
    }

    if (lunchCents == 0 && fruitCents == 0) {
      setState(() {
        _errorMessage = 'Vul een lunchbedrag of fruitbedrag groter dan € 0,00 in.';
      });
      return;
    }

    if (lunchCents > 0 && _selectedParticipantIds.isEmpty) {
      setState(() {
        _errorMessage = 'Selecteer minimaal één deelnemer voor het lunchbedrag.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final repository = ref.read(trekTrackRepositoryProvider);
      final isAdmin = ref.read(authStateProvider).member?.isAdmin ?? false;

      if (widget.isEditMode) {
        final editingId = widget.editingReceiptId!;
        final extrasForSelected = <String, int>{
          for (final id in _selectedParticipantIds)
            if (_preservedPersonalExtras.containsKey(id))
              id: _preservedPersonalExtras[id]!,
        };
        await repository.updateReceipt(
          editingId,
          UpdateReceiptInput(
            date: _selectedDate,
            payerId: payerId,
            participantIds: _selectedParticipantIds.toList(),
            personalExtrasByMemberId: extrasForSelected,
            lunchCents: lunchCents,
            fruitCents: fruitCents,
            fruitStatus: isAdmin ? _selectedFruitStatus : null,
            note: _noteController.text.trim(),
          ),
        );
        ref.invalidate(activeMembersProvider);
        ref.invalidate(allMembersProvider);
        ref.invalidate(receiptsProvider);
        ref.invalidate(receiptDetailProvider(editingId));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bonnetje bijgewerkt.')),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/geschiedenis/$editingId');
        }
      } else {
        await repository.createReceipt(
          CreateReceiptInput(
            date: _selectedDate,
            payerId: payerId,
            participantIds: _selectedParticipantIds.toList(),
            lunchCents: lunchCents,
            fruitCents: fruitCents,
            note: _noteController.text.trim(),
          ),
        );
        ref.invalidate(activeMembersProvider);
        ref.invalidate(receiptsProvider);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bonnetje opgeslagen.')),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/');
        }
      }
    } on ReceiptException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isSubmitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Opslaan van bonnetje is mislukt. Probeer het opnieuw.';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final membersAsync = widget.isEditMode
        ? ref.watch(allMembersProvider)
        : ref.watch(activeMembersProvider);
    final editingReceiptAsync = widget.isEditMode
        ? ref.watch(receiptDetailProvider(widget.editingReceiptId!))
        : null;
    final auth = ref.watch(authStateProvider);
    final isAdmin = auth.member?.isAdmin ?? false;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditMode ? 'Bonnetje bewerken' : 'Nieuw bonnetje'),
        leading: IconButton(
          tooltip: 'Terug',
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else if (widget.isEditMode) {
              context.go('/geschiedenis/${widget.editingReceiptId}');
            } else {
              context.go('/');
            }
          },
        ),
      ),
      body: membersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Kan leden niet laden.',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () => ref.invalidate(
                    widget.isEditMode
                        ? allMembersProvider
                        : activeMembersProvider,
                  ),
                  child: const Text('Opnieuw proberen'),
                ),
              ],
            ),
          ),
        ),
        data: (loadedMembers) {
          if (widget.isEditMode) {
            if (editingReceiptAsync == null || editingReceiptAsync.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (editingReceiptAsync.hasError) {
              return const Center(child: Text('Kan bonnetje niet laden.'));
            }
            final editingReceipt = editingReceiptAsync.valueOrNull;
            if (editingReceipt == null) {
              return const Center(child: Text('Bonnetje niet gevonden.'));
            }
            if (editingReceipt.fruitStatus == ReceiptFruitStatus.reimbursed &&
                !isAdmin) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Card(
                    key: const Key('receipt-locked-banner'),
                    color: theme.colorScheme.secondaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Dit bonnetje is vergrendeld omdat de fruitvergoeding al is vergoed. '
                        'Alleen een beheerder kan dit bonnetje bewerken.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            // Include active members plus any archived member already referenced by this receipt
            final referencedIds = <String>{
              editingReceipt.payerId,
              for (final p in editingReceipt.participants) p.memberId,
            };
            final selectableMembers = loadedMembers
                .where((m) => !m.archived || referencedIds.contains(m.id))
                .toList();

            return _buildForm(
              context,
              theme,
              selectableMembers,
              editingReceipt: editingReceipt,
              isAdmin: isAdmin,
            );
          }

          return _buildForm(
            context,
            theme,
            loadedMembers,
            isAdmin: isAdmin,
          );
        },
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    ThemeData theme,
    List<Member> members, {
    Receipt? editingReceipt,
    required bool isAdmin,
  }) {
    if (members.isEmpty) {
      return const Center(
        child: Text('Geen actieve leden beschikbaar.'),
      );
    }

    _initializeDefaultsIfNeeded(members, editingReceipt: editingReceipt);
    final sortedAlphabetically = List<Member>.from(members)
      ..sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_errorMessage != null) ...[
                Card(
                  color: theme.colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      _errorMessage!,
                      key: const Key('receipt-error'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              // Date selector
              InkWell(
                key: const Key('receipt-date-field'),
                onTap: _isSubmitting ? null : _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Datum',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.calendar_today_outlined),
                  ),
                  child: Text(_nlDateFormat.format(_selectedDate)),
                ),
              ),
              const SizedBox(height: 16),
              // Payer selector
              DropdownButtonFormField<String>(
                key: const Key('receipt-payer-dropdown'),
                initialValue: _selectedPayerId,
                decoration: const InputDecoration(
                  labelText: 'Betaler',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person_outline),
                ),
                items: [
                  for (final member in sortedAlphabetically)
                    DropdownMenuItem<String>(
                      value: member.id,
                      child: Text(
                        member.archived
                            ? '${member.name} (gearchiveerd)'
                            : member.name,
                      ),
                    ),
                ],
                onChanged: _isSubmitting
                    ? null
                    : (value) {
                        setState(() {
                          _selectedPayerId = value;
                        });
                      },
              ),
              const SizedBox(height: 16),
              // Lunch Total input
              TextField(
                key: const Key('receipt-lunch-input'),
                controller: _lunchController,
                enabled: !_isSubmitting,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,€ ]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Lunchbedrag',
                  hintText: '0,00',
                  prefixText: '€ ',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              // Optional Fruit Total input
              TextField(
                key: const Key('receipt-fruit-input'),
                controller: _fruitController,
                enabled: !_isSubmitting,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,€ ]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Fruitbedrag (optioneel)',
                  hintText: '0,00',
                  prefixText: '€ ',
                  helperText:
                      'Kantoorfruit telt niet mee voor de lunchbalans.',
                  border: OutlineInputBorder(),
                ),
              ),
              if (widget.isEditMode && isAdmin) ...[
                const SizedBox(height: 16),
                DropdownButtonFormField<ReceiptFruitStatus>(
                  key: const Key('receipt-fruit-status-dropdown'),
                  initialValue: _selectedFruitStatus,
                  decoration: const InputDecoration(
                    labelText: 'Status fruitvergoeding',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.verified_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: ReceiptFruitStatus.open,
                      child: Text('Open'),
                    ),
                    DropdownMenuItem(
                      value: ReceiptFruitStatus.reimbursed,
                      child: Text('Vergoed'),
                    ),
                  ],
                  onChanged: _isSubmitting
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() {
                              _selectedFruitStatus = value;
                            });
                          }
                        },
                ),
              ],
              const SizedBox(height: 20),
              // Participants multi-select
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Deelnemers (${_selectedParticipantIds.length})',
                    style: theme.textTheme.titleMedium,
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: _isSubmitting
                            ? null
                            : () {
                                setState(() {
                                  _selectedParticipantIds
                                    ..clear()
                                    ..addAll(members.map((m) => m.id));
                                });
                              },
                        child: const Text('Iedereen'),
                      ),
                      TextButton(
                        onPressed: _isSubmitting
                            ? null
                            : () {
                                setState(() {
                                  _selectedParticipantIds.clear();
                                });
                              },
                        child: const Text('Niemand'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final member in sortedAlphabetically)
                    FilterChip(
                      key: Key('participant-chip-${member.id}'),
                      label: Text(
                        member.archived
                            ? '${member.name} (gearchiveerd)'
                            : member.name,
                      ),
                      selected: _selectedParticipantIds.contains(member.id),
                      onSelected: _isSubmitting
                          ? null
                          : (selected) {
                              setState(() {
                                if (selected) {
                                  _selectedParticipantIds.add(member.id);
                                } else {
                                  _selectedParticipantIds.remove(member.id);
                                }
                              });
                            },
                    ),
                ],
              ),
              const SizedBox(height: 20),
              // Optional note
              TextField(
                key: const Key('receipt-note-input'),
                controller: _noteController,
                enabled: !_isSubmitting,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notitie (optioneel)',
                  hintText: 'Bijv. Albert Heijn broodjes en fruit',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                key: const Key('receipt-submit'),
                onPressed: _isSubmitting ? null : () => _submit(members),
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: Text(
                  widget.isEditMode
                      ? 'Wijzigingen opslaan'
                      : 'Bonnetje opslaan',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
