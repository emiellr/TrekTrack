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
  });

  final ReceiptPrefill? prefill;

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
  ReceiptPhoto? _selectedPhoto;
  bool _initializedFromMembers = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  static final DateFormat _nlDateFormat = DateFormat('dd-MM-yyyy');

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

  bool get _shouldShowFruitPhotoReminder =>
      _parsedFruitCents > 0 && _selectedPhoto == null;

  bool get _isFruitOnly => _parsedLunchCents == 0 && _parsedFruitCents > 0;

  Future<void> _pickPhoto({bool preferCamera = false}) async {
    try {
      final picker = ref.read(receiptPhotoPickerProvider);
      final picked = await picker.pickPhoto(preferCamera: preferCamera);
      if (picked != null && mounted) {
        setState(() {
          _selectedPhoto = picked;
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
    });
  }

  @override
  void dispose() {
    _lunchController.removeListener(_onAmountsChanged);
    _fruitController.removeListener(_onAmountsChanged);
    _lunchController.dispose();
    _fruitController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _initializeDefaultsIfNeeded(List<Member> members) {
    if (_initializedFromMembers || members.isEmpty) return;
    _initializedFromMembers = true;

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

  Future<void> _submit(List<Member> activeMembers) async {
    setState(() {
      _errorMessage = null;
    });

    final payerId = _selectedPayerId;
    if (payerId == null || !activeMembers.any((m) => m.id == payerId)) {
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
      await repository.createReceipt(
        CreateReceiptInput(
          date: _selectedDate,
          payerId: payerId,
          participantIds:
              lunchCents > 0 ? _selectedParticipantIds.toList() : const [],
          lunchCents: lunchCents,
          fruitCents: fruitCents,
          note: _noteController.text.trim(),
          photo: _selectedPhoto,
        ),
      );
      ref.invalidate(activeMembersProvider);
      if (!mounted) return;
      final snackMessage = fruitCents > 0 && _selectedPhoto == null
          ? 'Bonnetje opgeslagen. Tip: voeg later zo mogelijk een foto toe voor de fruitdeclaratie.'
          : 'Bonnetje opgeslagen.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(snackMessage)),
      );
      if (context.canPop()) {
        context.pop(true);
      } else {
        context.go('/');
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
    final membersAsync = ref.watch(activeMembersProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nieuw bonnetje'),
        leading: IconButton(
          tooltip: 'Terug',
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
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
                  'Kan actieve leden niet laden.',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () => ref.invalidate(activeMembersProvider),
                  child: const Text('Opnieuw proberen'),
                ),
              ],
            ),
          ),
        ),
        data: (members) {
          if (members.isEmpty) {
            return const Center(
              child: Text('Geen actieve leden beschikbaar.'),
            );
          }

          _initializeDefaultsIfNeeded(members);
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
                          child: Text(member.name),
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
                          label: Text(member.name),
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
                    label: const Text('Bonnetje opslaan'),
                  ),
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
