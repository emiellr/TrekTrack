import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../domain/member.dart';
import '../../domain/receipt.dart';
import '../../domain/receipt_form_validator.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../shell/editorial_layout.dart';
import '../widgets/receipt_items_section.dart';
import '../widgets/receipt_locked_banner.dart';
import '../widgets/receipt_photo_section.dart';
import '../widgets/receipt_split_preview_card.dart';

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
  final _totalController = TextEditingController();
  final _fruitController = TextEditingController();
  final _noteController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  String? _selectedPayerId;
  final Set<String> _selectedParticipantIds = {};
  final Map<String, TextEditingController> _personalExtraControllers = {};
  final List<ReceiptItemDraft> _itemDrafts = [];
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
    _totalController.addListener(_onAmountsChanged);
    _fruitController.addListener(_onAmountsChanged);
  }

  void _onAmountsChanged() {
    setState(() {});
  }

  ({ResolvedReceiptAmounts? amounts, String? error}) get _resolvedAmounts =>
      resolveReceiptAmounts(
        totalRaw: _totalController.text,
        fruitRaw: _fruitController.text,
      );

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

  bool get _isFruitOnly => _resolvedAmounts.amounts?.isFruitOnly ?? false;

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
    _totalController.removeListener(_onAmountsChanged);
    _fruitController.removeListener(_onAmountsChanged);
    _totalController.dispose();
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
      _totalController.text = _formatCentsForInput(editingReceipt.totalCents);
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
          ReceiptItemDraft(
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

    final validation = validateReceiptForm(
      payerId: _selectedPayerId,
      selectableMembers: selectableMembers,
      totalRaw: _totalController.text,
      fruitRaw: _fruitController.text,
      selectedParticipantIds: _selectedParticipantIds,
      rawExtraFor: (memberId) => _personalExtraControllers[memberId]?.text ?? '',
      itemInputs: [
        for (final draft in _itemDrafts)
          ReceiptItemRawInput(
            name: draft.nameController.text,
            amount: draft.amountController.text,
            quantity: draft.quantityController.text,
            category: draft.category,
            assignedToId: draft.assignedToId,
          ),
      ],
      noteRaw: _noteController.text,
    );

    final validated = validation.value;
    if (validated == null) {
      setState(() {
        _errorMessage = validation.error;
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
        await repository.updateReceipt(
          editingId,
          UpdateReceiptInput(
            date: _selectedDate,
            payerId: validated.payerId,
            participantIds: validated.participantIds,
            personalExtrasByMemberId: validated.personalExtras,
            items: validated.items,
            totalCents: validated.totalCents,
            fruitCents: validated.fruitCents,
            fruitStatus: isAdmin ? _selectedFruitStatus : null,
            note: validated.note,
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
            payerId: validated.payerId,
            participantIds: validated.participantIds,
            totalCents: validated.totalCents,
            fruitCents: validated.fruitCents,
            note: validated.note,
            personalExtrasByMemberId: validated.personalExtras,
            items: validated.items,
            photo: _selectedPhoto,
          ),
        );
        ref.invalidate(activeMembersProvider);
        ref.invalidate(receiptsProvider);
        if (!mounted) return;
        final snackMessage = validated.fruitCents > 0 && _selectedPhoto == null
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
    final palette = context.editorialPalette;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: palette.canvas,
        foregroundColor: palette.ink,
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
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: palette.border,
          ),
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
                    color: palette.negative.ink,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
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
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: ReceiptLockedBanner(),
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

    final palette = context.editorialPalette;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      child: EditorialContentColumn(
        maxWidth: 680,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errorMessage != null) ...[
              Card(
                elevation: 0,
                color: palette.negative.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                  side: BorderSide(color: palette.negative.mid, width: 1),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    _errorMessage!,
                    key: const Key('receipt-error'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: palette.negative.ink,
                      fontWeight: FontWeight.w500,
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
              borderRadius: BorderRadius.circular(AppTheme.inputRadius),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Datum',
                  prefixIcon: Icon(Icons.calendar_today_outlined),
                ),
                child: Text(
                  _nlDateFormat.format(_selectedDate),
                  style: AppTypography.tabularCurrency(
                    theme.textTheme.bodyMedium,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Payer selector
            DropdownButtonFormField<String>(
              key: const Key('receipt-payer-dropdown'),
              initialValue: _selectedPayerId,
              decoration: const InputDecoration(
                labelText: 'Betaler',
                prefixIcon: Icon(Icons.person_outline),
              ),
              items: [
                for (final member in sortedAlphabetically)
                  DropdownMenuItem<String>(
                    value: member.id,
                    child: Text(member.displayName),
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
            // Receipt Total input
            TextField(
              key: const Key('receipt-total-input'),
              controller: _totalController,
              enabled: !_isSubmitting,
              onChanged: (_) => setState(() {}),
              style: AppTypography.tabularCurrency(theme.textTheme.bodyLarge),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,€ ]')),
              ],
              decoration: const InputDecoration(
                labelText: 'Totaalbedrag',
                hintText: '0,00',
                prefixText: '€ ',
                helperText:
                    'Het volledige bedrag op de kassabon, inclusief eventueel kantoorfruit.',
                helperMaxLines: 2,
              ),
            ),
            const SizedBox(height: 16),
            // Optional Fruit Total input
            TextField(
              key: const Key('receipt-fruit-input'),
              controller: _fruitController,
              enabled: !_isSubmitting,
              style: AppTypography.tabularCurrency(theme.textTheme.bodyLarge),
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
                    'Wordt automatisch afgetrokken van het totaalbedrag en telt niet mee voor de lunchbalans.',
                helperMaxLines: 2,
              ),
            ),
            _buildDerivedLunchSummary(theme, palette),
            if (widget.isEditMode && isAdmin) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<ReceiptFruitStatus>(
                key: const Key('receipt-fruit-status-dropdown'),
                initialValue: _selectedFruitStatus,
                decoration: const InputDecoration(
                  labelText: 'Status fruitvergoeding',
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
            // Participants multi-select (hidden for fruit-only receipts)
            if (_isFruitOnly)
              Text(
                'Alleen kantoorfruit: deelnemers zijn niet nodig en de lunchbalans verandert niet.',
                key: const Key('fruit-only-participants-hint'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: palette.inkMuted,
                ),
              )
            else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Deelnemers (${_selectedParticipantIds.length})',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: palette.ink,
                      ),
                    ),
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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final member in sortedAlphabetically)
                    FilterChip(
                      key: Key('participant-chip-${member.id}'),
                      label: Text(member.displayName),
                      selected: _selectedParticipantIds.contains(member.id),
                      shape: const StadiumBorder(),
                      backgroundColor: palette.surface,
                      selectedColor: palette.warmCream,
                      side: BorderSide(
                        color: _selectedParticipantIds.contains(member.id)
                            ? palette.borderWarm
                            : palette.border,
                        width: 1,
                      ),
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
                Builder(
                  builder: (_) {
                    final splitResult = computeReceiptSplitPreview(
                      totalRaw: _totalController.text,
                      fruitRaw: _fruitController.text,
                      participantIds: _selectedParticipantIds,
                      rawExtraFor: (memberId) =>
                          _personalExtraControllers[memberId]?.text ?? '',
                    );
                    return ReceiptSplitPreviewCard(
                      selectedMembers: sortedAlphabetically
                          .where((m) => _selectedParticipantIds.contains(m.id))
                          .toList(),
                      preview: splitResult.preview,
                      previewWarning: splitResult.warning,
                      enabled: !_isSubmitting,
                      extraControllerFor: _extraControllerFor,
                      onExtraChanged: () => setState(() {}),
                      amounts: splitResult.amounts,
                    );
                  },
                ),
              ],
            ],
            const SizedBox(height: 20),
            // Optional collapsible Receipt Items section
            ReceiptItemsSection(
              drafts: _itemDrafts,
              expanded: _itemsExpanded,
              enabled: !_isSubmitting,
              activeMembers: sortedAlphabetically,
              onToggleExpanded: () {
                setState(() {
                  _itemsExpanded = !_itemsExpanded;
                });
              },
              onAddItem: () {
                setState(() {
                  _itemDrafts.add(ReceiptItemDraft());
                });
              },
              onRemoveItem: (index) {
                setState(() {
                  final removed = _itemDrafts.removeAt(index);
                  removed.dispose();
                });
              },
              onCategoryChanged: (index, category) {
                setState(() {
                  _itemDrafts[index].category = category;
                });
              },
              onAssignedMemberChanged: (index, memberId) {
                setState(() {
                  _itemDrafts[index].assignedToId = memberId;
                });
              },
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
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const Key('receipt-submit'),
              style: AppButtonStyles.primary(context),
              onPressed: _isSubmitting ? null : () => _submit(members),
              icon: _isSubmitting
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.onStructuralCta,
                      ),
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
    );
  }

  Widget _buildDerivedLunchSummary(ThemeData theme, EditorialPalette palette) {
    final resolved = _resolvedAmounts;
    final amounts = resolved.amounts;
    final isError = amounts == null && resolved.error != null;

    final String message;
    if (isError) {
      message = resolved.error!;
    } else if (amounts != null && amounts.totalCents > 0) {
      message = amounts.fruitCents > 0
          ? 'Lunchbedrag: ${formatEuro(amounts.lunchCents)} (totaal ${formatEuro(amounts.totalCents)} − fruit ${formatEuro(amounts.fruitCents)})'
          : 'Lunchbedrag: ${formatEuro(amounts.lunchCents)}';
    } else {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        key: const Key('derived-lunch-summary'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isError ? palette.negative.surface : palette.sky.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isError ? palette.negative.mid : palette.sky.mid,
            width: 1,
          ),
        ),
        child: Text(
          message,
          style: AppTypography.tabularCurrency(
            isError
                ? theme.textTheme.bodySmall?.copyWith(
                    color: palette.negative.ink,
                    fontWeight: FontWeight.w500,
                  )
                : theme.textTheme.bodyMedium?.copyWith(
                    color: palette.sky.ink,
                    fontWeight: FontWeight.w600,
                  ),
          ),
        ),
      ),
    );
  }
}
