import 'dart:async';

import 'package:trektrack/data/trektrack_repository.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/domain/receipt.dart';

class InMemoryTrekTrackRepository implements TrekTrackRepository {
  InMemoryTrekTrackRepository({
    List<Member> members = const [],
    Map<String, String> passwordsByEmail = const {},
    Member? initialSession,
    List<Receipt> initialReceipts = const [],
  })  : _members = List<Member>.from(members),
        _passwordsByEmail = Map<String, String>.from(passwordsByEmail),
        _currentMember = initialSession {
    for (final r in initialReceipts) {
      _receipts.add(r);
      _applyBalanceDelta(r, sign: 1);
    }
    _nextReceiptSeq = _receipts.length + 1;
  }

  final List<Member> _members;
  final Map<String, String> _passwordsByEmail;
  final List<Receipt> _receipts = [];
  final Map<String, ReceiptPhoto> _photosByReceiptId = {};
  final StreamController<void> _balanceChangesController =
      StreamController<void>.broadcast();
  Member? _currentMember;
  int _nextReceiptSeq = 1;

  List<Receipt> get receipts => List.unmodifiable(_receipts);

  ReceiptPhoto? photoFor(String receiptId) => _photosByReceiptId[receiptId];

  @override
  Member? get currentMember => _currentMember;

  @override
  Future<Member?> restoreSession() async {
    return _currentMember;
  }

  @override
  Future<Member> signIn({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    final expectedPassword = _passwordsByEmail[normalized];
    if (expectedPassword == null || expectedPassword != password) {
      throw const AuthException('Onjuist e-mailadres of wachtwoord.');
    }

    final member = _members.firstWhere(
      (m) => m.email.toLowerCase() == normalized,
      orElse: () =>
          throw const AuthException('Onjuist e-mailadres of wachtwoord.'),
    );
    _currentMember = member;
    return member;
  }

  @override
  Future<void> signOut() async {
    _currentMember = null;
  }

  @override
  Future<List<Member>> listActiveMembers() async {
    if (_currentMember == null) {
      throw const AuthException('Niet ingelogd.');
    }
    final active = _members.where((m) => !m.archived).toList()
      ..sort((a, b) {
        final cmp = a.balanceCents.compareTo(b.balanceCents);
        if (cmp != 0) return cmp;
        final nameCmp = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        return nameCmp != 0 ? nameCmp : a.id.compareTo(b.id);
      });
    return active;
  }

  @override
  Future<List<Member>> listAllMembers() async {
    if (_currentMember == null) {
      throw const AuthException('Niet ingelogd.');
    }
    final all = List<Member>.from(_members)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return all;
  }

  @override
  Future<Receipt> createReceipt(CreateReceiptInput input) async {
    if (_currentMember == null) {
      throw const AuthException('Niet ingelogd.');
    }
    if (input.lunchCents < 0 || input.fruitCents < 0) {
      throw const ReceiptException('Bedragen mogen niet negatief zijn.');
    }
    if (input.lunchCents == 0 && input.fruitCents == 0) {
      throw const ReceiptException(
        'Vul een lunchbedrag of fruitbedrag groter dan € 0,00 in.',
      );
    }

    final payerIndex = _members.indexWhere((m) => m.id == input.payerId);
    if (payerIndex == -1 || _members[payerIndex].archived) {
      throw const ReceiptException('Kies een actieve betaler.');
    }

    final uniqueIds = <String>{};
    for (final pid in input.participantIds) {
      if (!uniqueIds.add(pid)) {
        throw const ReceiptException(
          'Dezelfde deelnemer mag niet dubbel worden opgegeven.',
        );
      }
      final idx = _members.indexWhere((m) => m.id == pid);
      if (idx == -1 || _members[idx].archived) {
        throw const ReceiptException('Alle deelnemers moeten actief zijn.');
      }
    }

    final externalId = input.externalId.trim();
    if (externalId.isNotEmpty &&
        _receipts.any((r) => r.externalId == externalId)) {
      throw const ReceiptException(
        'Er bestaat al een bonnetje met dit external_id.',
      );
    }

    final split = calculateLunchSplit(
      lunchCents: input.lunchCents,
      participantIds: uniqueIds,
      personalExtrasByMemberId: input.personalExtrasByMemberId,
    );

    final receiptId = 'r${_nextReceiptSeq++}';
    final items = <ReceiptItem>[];
    for (var i = 0; i < input.items.length; i++) {
      final item = input.items[i];
      final trimmedName = item.name.trim();
      if (trimmedName.isEmpty) {
        throw const ReceiptException('Elk artikel moet een naam hebben.');
      }
      if (item.amountCents < 0) {
        throw const ReceiptException('Artikelbedrag mag niet negatief zijn.');
      }
      if (item.quantity < 1) {
        throw const ReceiptException('Aantal moet minimaal 1 zijn.');
      }
      final assigned = item.assignedToId?.trim();
      if (assigned != null && assigned.isNotEmpty) {
        final idx = _members.indexWhere((m) => m.id == assigned);
        if (idx == -1 || _members[idx].archived) {
          throw const ReceiptException('Toegewezen lid moet actief zijn.');
        }
      }
      items.add(
        ReceiptItem(
          id: '${receiptId}_i$i',
          receiptId: receiptId,
          name: trimmedName,
          amountCents: item.amountCents,
          quantity: item.quantity,
          category: item.category,
          assignedToId:
              (assigned == null || assigned.isEmpty) ? null : assigned,
        ),
      );
    }

    final participants = input.lunchCents > 0
        ? <ReceiptParticipant>[
            for (var i = 0; i < split.shares.length; i++)
              ReceiptParticipant(
                id: '${receiptId}_p$i',
                receiptId: receiptId,
                memberId: split.shares[i].memberId,
                personalExtraCents: split.shares[i].personalExtraCents,
                shareCents: split.shares[i].totalShareCents,
              ),
          ]
        : const <ReceiptParticipant>[];

    // Apply Lunch Balance delta (+lunchCents for payer, -shareCents for participants; fruit excluded).
    _members[payerIndex] = _members[payerIndex].copyWith(
      balanceCents: _members[payerIndex].balanceCents + input.lunchCents,
    );
    for (final p in participants) {
      final idx = _members.indexWhere((m) => m.id == p.memberId);
      _members[idx] = _members[idx].copyWith(
        balanceCents: _members[idx].balanceCents - p.shareCents,
      );
    }

    final photoName = input.photo?.filename ?? '';
    final photoUrl = photoName.isNotEmpty
        ? '/api/files/receipts/$receiptId/${Uri.encodeComponent(photoName)}'
        : '';
    if (input.photo != null) {
      _photosByReceiptId[receiptId] = input.photo!;
    }

    final receipt = Receipt(
      id: receiptId,
      date: input.date,
      payerId: input.payerId,
      lunchCents: input.lunchCents,
      fruitCents: input.fruitCents,
      fruitStatus: ReceiptFruitStatus.open,
      photo: photoName,
      photoUrl: photoUrl,
      note: input.note.trim(),
      source: input.source,
      externalId: externalId,
      createdBy: _currentMember!.id,
      updatedBy: _currentMember!.id,
      participants: participants,
      items: items,
    );
    _receipts.add(receipt);

    if (!_balanceChangesController.isClosed) {
      _balanceChangesController.add(null);
    }

    return receipt;
  }

  @override
  Future<List<Receipt>> listReceipts({
    String? month,
    String? payerId,
  }) async {
    if (_currentMember == null) {
      throw const AuthException('Niet ingelogd.');
    }
    final filtered = _receipts.where((r) {
      if (month != null && month.isNotEmpty) {
        final key =
            '${r.date.year.toString().padLeft(4, '0')}-${r.date.month.toString().padLeft(2, '0')}';
        if (key != month) return false;
      }
      if (payerId != null && payerId.isNotEmpty && r.payerId != payerId) {
        return false;
      }
      return true;
    }).toList();

    // Reverse chronological order (newest date first, tie-break by newest insertion)
    final indexMap = <String, int>{
      for (var i = 0; i < _receipts.length; i++) _receipts[i].id: i,
    };
    filtered.sort((a, b) {
      final aDate = DateTime(a.date.year, a.date.month, a.date.day);
      final bDate = DateTime(b.date.year, b.date.month, b.date.day);
      final cmp = bDate.compareTo(aDate);
      if (cmp != 0) return cmp;
      return (indexMap[b.id] ?? 0).compareTo(indexMap[a.id] ?? 0);
    });
    return filtered;
  }

  @override
  Future<Receipt?> getReceipt(String id) async {
    if (_currentMember == null) {
      throw const AuthException('Niet ingelogd.');
    }
    for (final r in _receipts) {
      if (r.id == id) return r;
    }
    return null;
  }

  @override
  Future<Receipt> updateReceipt(String id, UpdateReceiptInput input) async {
    if (_currentMember == null) {
      throw const AuthException('Niet ingelogd.');
    }
    final existingIdx = _receipts.indexWhere((r) => r.id == id);
    if (existingIdx == -1) {
      throw const ReceiptException('Bonnetje niet gevonden.');
    }
    final existing = _receipts[existingIdx];
    final isAdmin = _currentMember!.isAdmin;

    if (existing.fruitStatus == ReceiptFruitStatus.reimbursed && !isAdmin) {
      throw const ReceiptException(
        'Dit bonnetje is vergrendeld omdat de fruitvergoeding al is vergoed. Alleen een beheerder kan het wijzigen.',
      );
    }

    final nextFruitStatus = input.fruitStatus ?? existing.fruitStatus;
    if (nextFruitStatus != existing.fruitStatus && !isAdmin) {
      throw const ReceiptException(
        'Alleen beheerders kunnen de fruitstatus wijzigen.',
      );
    }

    if (input.lunchCents < 0 || input.fruitCents < 0) {
      throw const ReceiptException('Bedragen mogen niet negatief zijn.');
    }
    if (input.lunchCents == 0 && input.fruitCents == 0) {
      throw const ReceiptException(
        'Vul een lunchbedrag of fruitbedrag groter dan € 0,00 in.',
      );
    }

    final allowedArchivedIds = <String>{
      existing.payerId,
      for (final p in existing.participants) p.memberId,
    };

    final payerIndex = _members.indexWhere((m) => m.id == input.payerId);
    if (payerIndex == -1 ||
        (_members[payerIndex].archived &&
            !allowedArchivedIds.contains(input.payerId))) {
      throw const ReceiptException('Kies een actieve betaler.');
    }

    final uniqueIds = <String>{};
    for (final pid in input.participantIds) {
      if (!uniqueIds.add(pid)) {
        throw const ReceiptException(
          'Dezelfde deelnemer mag niet dubbel worden opgegeven.',
        );
      }
      final idx = _members.indexWhere((m) => m.id == pid);
      if (idx == -1 ||
          (_members[idx].archived && !allowedArchivedIds.contains(pid))) {
        throw const ReceiptException('Alle deelnemers moeten actief zijn.');
      }
    }

    if (input.lunchCents > 0 && uniqueIds.isEmpty) {
      throw const ReceiptException(
        'Selecteer minimaal één deelnemer bij een lunchbedrag groter dan € 0,00.',
      );
    }

    final sortedIds = uniqueIds.toList()..sort();
    var totalPersonalExtras = 0;
    for (final pid in sortedIds) {
      final extra = input.personalExtrasByMemberId[pid] ?? 0;
      if (extra < 0) {
        throw const ReceiptException(
          'Persoonlijke extra mag niet negatief zijn.',
        );
      }
      totalPersonalExtras += extra;
    }
    if (totalPersonalExtras > input.lunchCents) {
      throw const ReceiptException(
        "Persoonlijke extra's mogen samen niet hoger zijn dan het lunchbedrag.",
      );
    }

    final participants = <ReceiptParticipant>[];
    if (input.lunchCents > 0 && sortedIds.isNotEmpty) {
      final sharedPool = input.lunchCents - totalPersonalExtras;
      final baseShare = sharedPool ~/ sortedIds.length;
      final remainder = sharedPool % sortedIds.length;
      for (var i = 0; i < sortedIds.length; i++) {
        final pid = sortedIds[i];
        final extra = input.personalExtrasByMemberId[pid] ?? 0;
        final share = baseShare + (i < remainder ? 1 : 0) + extra;
        participants.add(
          ReceiptParticipant(
            id: '${id}_p$i',
            receiptId: id,
            memberId: pid,
            personalExtraCents: extra,
            shareCents: share,
          ),
        );
      }
    }

    final nextItems = input.items == null
        ? existing.items
        : [
            for (var i = 0; i < input.items!.length; i++)
              ReceiptItem(
                id: '${id}_i$i',
                receiptId: id,
                name: input.items![i].name.trim(),
                amountCents: input.items![i].amountCents,
                quantity: input.items![i].quantity,
                category: input.items![i].category,
                assignedToId: input.items![i].assignedToId,
              ),
          ];

    final updated = Receipt(
      id: existing.id,
      date: input.date,
      payerId: input.payerId,
      lunchCents: input.lunchCents,
      fruitCents: input.fruitCents,
      fruitStatus: nextFruitStatus,
      photo: existing.photo,
      photoUrl: existing.photoUrl,
      note: input.note.trim(),
      source: existing.source,
      externalId: existing.externalId,
      createdBy: existing.createdBy,
      updatedBy: _currentMember!.id,
      participants: participants,
      items: nextItems,
    );

    // Reverse old receipt impact and apply updated receipt impact
    _applyBalanceDelta(existing, sign: -1);
    _applyBalanceDelta(updated, sign: 1);
    _receipts[existingIdx] = updated;

    if (!_balanceChangesController.isClosed) {
      _balanceChangesController.add(null);
    }

    return updated;
  }

  @override
  Future<void> deleteReceipt(String id) async {
    if (_currentMember == null) {
      throw const AuthException('Niet ingelogd.');
    }
    final existingIdx = _receipts.indexWhere((r) => r.id == id);
    if (existingIdx == -1) {
      throw const ReceiptException('Bonnetje niet gevonden.');
    }
    final existing = _receipts[existingIdx];
    if (existing.fruitStatus == ReceiptFruitStatus.reimbursed &&
        !_currentMember!.isAdmin) {
      throw const ReceiptException(
        'Dit bonnetje is vergrendeld omdat de fruitvergoeding al is vergoed. Alleen een beheerder kan het verwijderen.',
      );
    }

    _applyBalanceDelta(existing, sign: -1);
    _receipts.removeAt(existingIdx);
    _photosByReceiptId.remove(id);

    if (!_balanceChangesController.isClosed) {
      _balanceChangesController.add(null);
    }
  }

  @override
  Future<Receipt> uploadReceiptPhoto(
    String receiptId,
    ReceiptPhoto photo,
  ) async {
    if (_currentMember == null) {
      throw const AuthException('Niet ingelogd.');
    }
    final idx = _receipts.indexWhere((r) => r.id == receiptId);
    if (idx == -1) {
      throw const ReceiptException('Bonnetje niet gevonden.');
    }
    final existing = _receipts[idx];
    if (existing.fruitStatus == ReceiptFruitStatus.reimbursed &&
        !_currentMember!.isAdmin) {
      throw const ReceiptException(
        'Dit bonnetje is al vergoed en kan alleen door een beheerder worden gewijzigd.',
      );
    }
    _photosByReceiptId[receiptId] = photo;
    final updated = existing.copyWith(
      photo: photo.filename,
      photoUrl:
          '/api/files/receipts/$receiptId/${Uri.encodeComponent(photo.filename)}',
      updatedBy: _currentMember!.id,
    );
    _receipts[idx] = updated;
    if (!_balanceChangesController.isClosed) {
      _balanceChangesController.add(null);
    }
    return updated;
  }

  @override
  Future<Receipt> deleteReceiptPhoto(String receiptId) async {
    if (_currentMember == null) {
      throw const AuthException('Niet ingelogd.');
    }
    final idx = _receipts.indexWhere((r) => r.id == receiptId);
    if (idx == -1) {
      throw const ReceiptException('Bonnetje niet gevonden.');
    }
    final existing = _receipts[idx];
    if (existing.fruitStatus == ReceiptFruitStatus.reimbursed &&
        !_currentMember!.isAdmin) {
      throw const ReceiptException(
        'Dit bonnetje is al vergoed en kan alleen door een beheerder worden gewijzigd.',
      );
    }
    _photosByReceiptId.remove(receiptId);
    final updated = existing.copyWith(
      photo: '',
      photoUrl: '',
      updatedBy: _currentMember!.id,
    );
    _receipts[idx] = updated;
    if (!_balanceChangesController.isClosed) {
      _balanceChangesController.add(null);
    }
    return updated;
  }

  void _applyBalanceDelta(Receipt receipt, {required int sign}) {
    final payerIdx = _members.indexWhere((m) => m.id == receipt.payerId);
    if (payerIdx != -1) {
      _members[payerIdx] = _members[payerIdx].copyWith(
        balanceCents:
            _members[payerIdx].balanceCents + sign * receipt.lunchCents,
      );
    }
    for (final p in receipt.participants) {
      final idx = _members.indexWhere((m) => m.id == p.memberId);
      if (idx != -1) {
        _members[idx] = _members[idx].copyWith(
          balanceCents: _members[idx].balanceCents - sign * p.shareCents,
        );
      }
    }
  }

  @override
  Stream<void> watchBalanceChanges() => _balanceChangesController.stream;

  void dispose() {
    _balanceChangesController.close();
  }
}
