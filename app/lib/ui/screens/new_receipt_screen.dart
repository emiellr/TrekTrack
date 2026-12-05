import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../domain/member.dart';
import '../../domain/receipt.dart';
import '../../state/providers.dart';
import '../widgets/receipt_photo_section.dart';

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

class _ReceiptItemDraft {
  _ReceiptItemDraft({
    String name = '',
    String amount = '',
    String quantity = '1',
    this.category = ReceiptItemCategory.lunch,
    this.assignedToId,
  })  : nameController = TextEditingController(text: name),
        amountController = TextEditingController(text: amount),
        quantityController = TextEditingController(text: quantity);

  final TextEditingController nameController;
  final TextEditingController amountController;
  final TextEditingController quantityController;
  ReceiptItemCategory category;
  String? assignedToId;

  void dispose() {
    nameController.dispose();
    amountController.dispose();
    quantityController.dispose();
  }
}

class _NewReceiptScreenState extends ConsumerState<NewReceiptScreen> {
  final _lunchController = TextEditingController();
  final _fruitController = TextEditingController();
  final _noteController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  String? _selectedPayerId;
  final Set<String> _selectedParticipantIds = {};
  final Map<String, TextEditingController> _personalExtraControllers = {};
  final List<_ReceiptItemDraft> _itemDrafts = [];
  bool _itemsExpanded = false;
  ReceiptFruitStatus _selectedFruitStatus = ReceiptFruitStatus.open;
  ReceiptPhoto? _selectedPhoto;
  String _existingPhotoName = '';
  String _existingPhotoUrl = '';
  bool _removeExistingPhoto = false;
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
  void initState() {
    super.initState();
    _lunchController.addListener(_onAmountsChanged);
    _fruitController.addListener(_onAmountsChanged);
  }

  void _onAmountsChanged() {
    setState(() {});
  }

  int get _parsedLunchCents {
    final raw = _lunchController.text.trim();
    if (raw.isEmpty) return 0;
    return parseEuroToCents(raw) ?? 0;
  }

  int get _parsedFruitCents {
    final raw = _fruitController.text.trim();
    if (raw.isEmpty) return 0;
    return parseEuroToCents(raw) ?? 0;
  }

  bool get _hasOriginalPhoto =>
      _existingPhotoName.isNotEmpty || _existingPhotoUrl.isNotEmpty;

  bool get _hasActiveExistingPhoto => !_removeExistingPhoto && _hasOriginalPhoto;

  bool get _shouldShowFruitPhotoReminder =>
      _parsedFruitCents > 0 && _selectedPhoto == null && !_hasActiveExistingPhoto;

  bool get _isFruitOnly => _parsedLunchCents == 0 && _parsedFruitCents > 0;

  Future<void> _pickPhoto({bool preferCamera = false}) async {
    try {
      final picker = ref.read(receiptPhotoPickerProvider);
      final picked = await picker.pickPhoto(preferCamera: preferCamera);
      if (picked != null && mounted) {
        setState(() {
          _selectedPhoto = picked;
          _removeExistingPhoto = false;
          _errorMessage = null;
        });
      }
    } on ReceiptException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Foto kiezen is mislukt. Probeer het opnieuw.';
      });
    }
  }

  void _removePhoto() {
    setState(() {
      _selectedPhoto = null;
      if (_hasOriginalPhoto) {
        _removeExistingPhoto = true;
      }
    });
  }

  @override
  void dispose() {
    _lunchController.removeListener(_onAmountsChanged);
    _fruitController.removeListener(_onAmountsChanged);
    _lunchController.dispose();
    _fruitController.dispose();
    _noteController.dispose();
    for (final controller in _personalExtraControllers.values) {
      controller.dispose();
    }
    for (final draft in _itemDrafts) {
      draft.dispose();
    }
    super.dispose();
  }

  TextEditingController _extraControllerFor(String memberId) {
    return _personalExtraControllers.putIfAbsent(
      memberId,
      TextEditingController.new,
    );
  }

  void _clearExtraFor(String memberId) {
    _personalExtraControllers[memberId]?.clear();
  }

  ({Map<String, int>? extras, String? error}) _parseSelectedPersonalExtras() {
    final extras = <String, int>{};
    for (final memberId in _selectedParticipantIds) {
      final raw = _personalExtraControllers[memberId]?.text.trim() ?? '';
      if (raw.isEmpty) {
        continue;
      }
      final cents = parseEuroToCents(raw);
      if (cents == null) {
        return (
          extras: null,
          error:
              'Vul een geldige niet-negatieve persoonlijke extra in (bijv. 2,50).',
        );
      }
      if (cents > 0) {
        extras[memberId] = cents;
      }
    }
    return (extras: extras, error: null);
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
      _existingPhotoName = editingReceipt.photo;
      _existingPhotoUrl = editingReceipt.photoUrl;
      _removeExistingPhoto = false;
      _selectedParticipantIds
        ..clear()
        ..addAll(editingReceipt.participants.map((p) => p.memberId));
      for (final p in editingReceipt.participants) {
        if (p.personalExtraCents > 0) {
          _extraControllerFor(p.memberId).text =
              _formatCentsForInput(p.personalExtraCents);
        }
      }
      for (final item in editingReceipt.items) {
        _itemDrafts.add(
          _ReceiptItemDraft(
            name: item.name,
            amount: _formatCentsForInput(item.amountCents),
            quantity: item.quantity.toString(),
            category: item.category,
            assignedToId: item.assignedToId,
          ),
        );
      }
      if (_itemDrafts.isNotEmpty) {
        _itemsExpanded = true;
      }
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
        _errorMessage =
            'Vul een geldig niet-negatief lunchbedrag in (bijv. 12,50).';
      });
      return;
    }

    final fruitCents = fruitRaw.isEmpty ? 0 : parseEuroToCents(fruitRaw);
    if (fruitCents == null) {
      setState(() {
        _errorMessage =
            'Vul een geldig niet-negatief fruitbedrag in (bijv. 4,50).';
      });
      return;
    }

    if (lunchCents == 0 && fruitCents == 0) {
      setState(() {
        _errorMessage =
            'Vul een lunchbedrag of fruitbedrag groter dan € 0,00 in.';
      });
      return;
    }

    if (lunchCents > 0 && _selectedParticipantIds.isEmpty) {
      setState(() {
        _errorMessage =
            'Selecteer minimaal één deelnemer voor het lunchbedrag.';
      });
      return;
    }

    final parsedExtras = _parseSelectedPersonalExtras();
    if (parsedExtras.error != null) {
      setState(() {
        _errorMessage = parsedExtras.error;
      });
      return;
    }
    final personalExtras = parsedExtras.extras ?? const <String, int>{};
    final totalExtras = personalExtras.values.fold<int>(0, (sum, v) => sum + v);
    if (totalExtras > lunchCents) {
      setState(() {
        _errorMessage =
            "Persoonlijke extra's mogen samen niet hoger zijn dan het lunchbedrag.";
      });
      return;
    }

    final parsedItems = <CreateReceiptItemInput>[];
    for (var i = 0; i < _itemDrafts.length; i++) {
      final draft = _itemDrafts[i];
      final name = draft.nameController.text.trim();
      if (name.isEmpty) {
        setState(() {
          _errorMessage = 'Vul een productnaam in voor artikel ${i + 1}.';
        });
        return;
      }
      final amountRaw = draft.amountController.text.trim();
      final amountCents = parseEuroToCents(amountRaw);
      if (amountCents == null) {
        setState(() {
          _errorMessage =
              'Vul een geldig niet-negatief bedrag in voor artikel ${i + 1}.';
        });
        return;
      }
      final qtyRaw = draft.quantityController.text.trim();
      final quantity = qtyRaw.isEmpty ? 1 : int.tryParse(qtyRaw);
      if (quantity == null || quantity < 1) {
        setState(() {
          _errorMessage =
              'Vul een geldig aantal (minimaal 1) in voor artikel ${i + 1}.';
        });
        return;
      }
      parsedItems.add(
        CreateReceiptItemInput(
          name: name,
          amountCents: amountCents,
          quantity: quantity,
          category: draft.category,
          assignedToId: draft.assignedToId,
        ),
      );
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final repository = ref.read(trekTrackRepositoryProvider);
      final isAdmin = ref.read(authStateProvider).member?.isAdmin ?? false;

      if (widget.isEditMode) {
        final editingId = widget.editingReceiptId!;
        await repository.updateReceipt(
          editingId,
          UpdateReceiptInput(
            date: _selectedDate,
            payerId: payerId,
            participantIds:
                lunchCents > 0 ? _selectedParticipantIds.toList() : const [],
            personalExtrasByMemberId: personalExtras,
            items: parsedItems,
            lunchCents: lunchCents,
            fruitCents: fruitCents,
            fruitStatus: isAdmin ? _selectedFruitStatus : null,
            note: _noteController.text.trim(),
          ),
        );
        if (_selectedPhoto != null) {
          await repository.uploadReceiptPhoto(editingId, _selectedPhoto!);
        } else if (_removeExistingPhoto && _hasOriginalPhoto) {
          await repository.deleteReceiptPhoto(editingId);
        }
        ref.invalidate(activeMembersProvider);
        ref.invalidate(allMembersProvider);
        ref.invalidate(receiptsProvider);
        ref.invalidate(receiptDetailProvider(editingId));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bonnetje bijgewerkt.')),
        );
        if (context.canPop()) {
          context.pop(true);
        } else {
          context.go('/geschiedenis/$editingId');
        }
      } else {
        await repository.createReceipt(
          CreateReceiptInput(
            date: _selectedDate,
            payerId: payerId,
            participantIds:
                lunchCents > 0 ? _selectedParticipantIds.toList() : const [],
            lunchCents: lunchCents,
            fruitCents: fruitCents,
            note: _noteController.text.trim(),
            personalExtrasByMemberId: personalExtras,
            items: parsedItems,
            photo: _selectedPhoto,
          ),
        );
        ref.invalidate(activeMembersProvider);
        ref.invalidate(receiptsProvider);
        if (!mounted) return;
        final snackMessage = fruitCents > 0 && _selectedPhoto == null
            ? 'Bonnetje opgeslagen. Tip: voeg later zo mogelijk een foto toe voor de fruitvergoeding.'
            : 'Bonnetje opgeslagen.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(snackMessage)),
        );
        if (context.canPop()) {
          context.pop(true);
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
            if (editingReceipt.isLockedFor(auth.member)) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Card(
                    key: const Key('receipt-locked-banner'),
                    color: theme.colorScheme.secondaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        receiptLockedMessage,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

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
                onChanged: (_) => setState(() {}),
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
                                  for (final id in _selectedParticipantIds) {
                                    _clearExtraFor(id);
                                  }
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
              if (_isFruitOnly) ...[
                Text(
                  'Alleen kantoorfruit: deelnemers zijn niet nodig en de lunchbalans verandert niet.',
                  key: const Key('fruit-only-participants-hint'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
              ],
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
                                  _clearExtraFor(member.id);
                                }
                              });
                            },
                    ),
                ],
              ),
              if (_selectedParticipantIds.isNotEmpty) ...[
                const SizedBox(height: 16),
                _buildSplitPreviewCard(
                  theme: theme,
                  selectedMembers: sortedAlphabetically
                      .where((m) => _selectedParticipantIds.contains(m.id))
                      .toList(),
                ),
              ],
              const SizedBox(height: 20),
              // Optional collapsible Receipt Items section
              _buildReceiptItemsSection(
                theme: theme,
                activeMembers: sortedAlphabetically,
              ),
              const SizedBox(height: 20),
              if (_shouldShowFruitPhotoReminder) ...[
                FruitPhotoReminderBanner(
                  enabled: !_isSubmitting,
                  onAddPhoto: () => _pickPhoto(preferCamera: false),
                ),
                const SizedBox(height: 12),
              ],
              // Optional receipt photo
              ReceiptPhotoSection(
                selectedPhoto: _selectedPhoto,
                existingPhotoName:
                    _hasActiveExistingPhoto ? _existingPhotoName : '',
                existingPhotoUrl:
                    _hasActiveExistingPhoto ? _existingPhotoUrl : '',
                enabled: !_isSubmitting,
                onPickPhoto: _pickPhoto,
                onRemovePhoto: _removePhoto,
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

  Widget _buildSplitPreviewCard({
    required ThemeData theme,
    required List<Member> selectedMembers,
  }) {
    final lunchRaw = _lunchController.text.trim();
    final lunchCents = lunchRaw.isEmpty ? 0 : parseEuroToCents(lunchRaw);
    final parsedExtras = _parseSelectedPersonalExtras();

    LunchSplitPreview? preview;
    String? previewWarning;

    if (lunchCents == null) {
      previewWarning = 'Vul een geldig lunchbedrag in voor de verdeling.';
    } else if (parsedExtras.error != null) {
      previewWarning = parsedExtras.error;
    } else {
      final extras = parsedExtras.extras ?? const <String, int>{};
      final totalExtras = extras.values.fold<int>(0, (sum, v) => sum + v);
      if (totalExtras > lunchCents) {
        previewWarning =
            "Persoonlijke extra's (${formatEuro(totalExtras)}) zijn hoger dan het lunchbedrag (${formatEuro(lunchCents)}).";
      } else {
        preview = calculateLunchSplit(
          lunchCents: lunchCents,
          participantIds: _selectedParticipantIds,
          personalExtrasByMemberId: extras,
        );
      }
    }

    return Card.outlined(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              "Verdeling & persoonlijke extra's",
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            if (preview != null)
              Container(
                key: const Key('shared-pool-summary'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Gedeelde pot (${selectedMembers.length} deelnemers)',
                      style: theme.textTheme.bodyMedium,
                    ),
                    Text(
                      formatEuro(preview.sharedPoolCents),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else if (previewWarning != null)
              Container(
                key: const Key('shared-pool-summary'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  previewWarning,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            for (var i = 0; i < selectedMembers.length; i++) ...[
              if (i > 0) const Divider(height: 16),
              _buildParticipantSplitRow(
                theme: theme,
                member: selectedMembers[i],
                share: preview?.shareFor(selectedMembers[i].id),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildParticipantSplitRow({
    required ThemeData theme,
    required Member member,
    required LunchSplitShare? share,
  }) {
    final controller = _extraControllerFor(member.id);
    final subtitle = share == null
        ? '—'
        : share.personalExtraCents > 0
            ? 'Gedeeld ${formatEuro(share.sharedPoolShareCents)} + extra ${formatEuro(share.personalExtraCents)}'
            : 'Gedeelde pot ${formatEuro(share.sharedPoolShareCents)}';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                member.name,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 112,
          child: TextField(
            key: Key('personal-extra-input-${member.id}'),
            controller: controller,
            enabled: !_isSubmitting,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,€ ]')),
            ],
            decoration: const InputDecoration(
              labelText: 'Extra',
              hintText: '0,00',
              prefixText: '€ ',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          key: Key('participant-share-${member.id}'),
          width: 76,
          child: Align(
            alignment: Alignment.centerRight,
            child: Text(
              share == null ? '—' : formatEuro(share.totalShareCents),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReceiptItemsSection({
    required ThemeData theme,
    required List<Member> activeMembers,
  }) {
    final title = _itemDrafts.isEmpty
        ? 'Artikelen (optioneel)'
        : 'Artikelen (${_itemDrafts.length})';

    return Card.outlined(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            key: const Key('receipt-items-toggle'),
            leading: const Icon(Icons.receipt_long_outlined),
            title: Text(title),
            subtitle: const Text('Optionele uitsplitsing per product'),
            trailing: Icon(
              _itemsExpanded ? Icons.expand_less : Icons.expand_more,
            ),
            onTap: () {
              setState(() {
                _itemsExpanded = !_itemsExpanded;
              });
            },
          ),
          if (_itemsExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < _itemDrafts.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    _buildReceiptItemCard(
                      theme: theme,
                      index: i,
                      draft: _itemDrafts[i],
                      activeMembers: activeMembers,
                    ),
                  ],
                  if (_itemDrafts.isNotEmpty) const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('add-receipt-item-button'),
                    onPressed: _isSubmitting
                        ? null
                        : () {
                            setState(() {
                              _itemDrafts.add(_ReceiptItemDraft());
                            });
                          },
                    icon: const Icon(Icons.add),
                    label: const Text('Artikel toevoegen'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildReceiptItemCard({
    required ThemeData theme,
    required int index,
    required _ReceiptItemDraft draft,
    required List<Member> activeMembers,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: Key('receipt-item-name-$index'),
                  controller: draft.nameController,
                  enabled: !_isSubmitting,
                  decoration: const InputDecoration(
                    labelText: 'Product',
                    hintText: 'Bijv. Volkoren brood',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: Key('remove-receipt-item-$index'),
                tooltip: 'Artikel verwijderen',
                onPressed: _isSubmitting
                    ? null
                    : () {
                        setState(() {
                          final removed = _itemDrafts.removeAt(index);
                          removed.dispose();
                        });
                      },
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  key: Key('receipt-item-amount-$index'),
                  controller: draft.amountController,
                  enabled: !_isSubmitting,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,€ ]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Bedrag',
                    hintText: '0,00',
                    prefixText: '€ ',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: TextField(
                  key: Key('receipt-item-quantity-$index'),
                  controller: draft.quantityController,
                  enabled: !_isSubmitting,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Aantal',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<ReceiptItemCategory>(
                  key: Key('receipt-item-category-$index'),
                  initialValue: draft.category,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Categorie',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final cat in ReceiptItemCategory.values)
                      DropdownMenuItem<ReceiptItemCategory>(
                        value: cat,
                        child: Text(cat.dutchLabel),
                      ),
                  ],
                  onChanged: _isSubmitting
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() {
                              draft.category = value;
                            });
                          }
                        },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  key: Key('receipt-item-assigned-$index'),
                  initialValue: draft.assignedToId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Voor (optioneel)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Niemand'),
                    ),
                    for (final member in activeMembers)
                      DropdownMenuItem<String?>(
                        value: member.id,
                        child: Text(
                          member.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _isSubmitting
                      ? null
                      : (value) {
                          setState(() {
                            draft.assignedToId = value;
                          });
                        },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
