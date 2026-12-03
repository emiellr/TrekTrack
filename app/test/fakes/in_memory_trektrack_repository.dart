import 'dart:async';

import 'package:trektrack/data/trektrack_repository.dart';
import 'package:trektrack/domain/fruit_reimbursement.dart';
import 'package:trektrack/domain/lunch_statistics.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/domain/receipt.dart';
import 'package:trektrack/domain/settlement.dart';

class InMemoryTrekTrackRepository implements TrekTrackRepository {
  InMemoryTrekTrackRepository({
    List<Member> members = const [],
    Map<String, String> passwordsByEmail = const {},
    List<Settlement> settlements = const [],
    Member? initialSession,
    List<Receipt> initialReceipts = const [],
  })  : _members = List<Member>.from(members),
        _passwordsByEmail = Map<String, String>.from(passwordsByEmail),
        _settlements = List<Settlement>.from(settlements),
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
  final List<Settlement> _settlements;
  final StreamController<void> _balanceChangesController =
      StreamController<void>.broadcast();
  Member? _currentMember;
  int _nextReceiptSeq = 1;
  int _nextMemberSeq = 100;
  int _nextSettlementSeq = 1;

  List<Receipt> get receipts => List.unmodifiable(_receipts);
  List<Settlement> get settlements => List.unmodifiable(_settlements);

  void _emitChange() {
    if (!_balanceChangesController.isClosed) {
      _balanceChangesController.add(null);
    }
  }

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
      ..sort((a, b) {
        if (a.archived != b.archived) return a.archived ? 1 : -1;
        final nameCmp = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        return nameCmp != 0 ? nameCmp : a.id.compareTo(b.id);
      });
    return all;
  }

  @override
  Future<Member> createMember(CreateMemberInput input) async {
    if (_currentMember == null || !_currentMember!.isAdmin) {
      throw const MemberException(
        'Alleen beheerders kunnen leden aanmaken.',
      );
    }
    final name = input.name.trim();
    final email = input.email.trim().toLowerCase();
    if (name.isEmpty) {
      throw const MemberException('Naam is verplicht.');
    }
    if (email.isEmpty || !email.contains('@')) {
      throw const MemberException('Vul een geldig e-mailadres in.');
    }
    if (input.password.length < 8) {
      throw const MemberException(
        'Wachtwoord moet minimaal 8 tekens bevatten.',
      );
    }
    if (_members.any((m) => m.email.toLowerCase() == email)) {
      throw const MemberException('Er bestaat al een lid met dit e-mailadres.');
    }

    final member = Member(
      id: 'm${_nextMemberSeq++}',
      name: name,
      email: email,
      role: input.role,
      archived: false,
      balanceCents: 0,
    );
    _members.add(member);
    _passwordsByEmail[email] = input.password;
    _emitChange();
    return member;
  }

  @override
  Future<Member> updateMember(
    String memberId, {
    MemberRole? role,
    bool? archived,
    String? name,
  }) async {
    if (_currentMember == null || !_currentMember!.isAdmin) {
      throw const MemberException(
        'Alleen beheerders kunnen rollen of archivering wijzigen.',
      );
    }
    final idx = _members.indexWhere((m) => m.id == memberId);
    if (idx == -1) {
      throw const MemberException('Lid niet gevonden.');
    }
    final updated = _members[idx].copyWith(
      role: role,
      archived: archived,
      name: name?.trim(),
    );
    _members[idx] = updated;
    if (_currentMember?.id == memberId) {
      _currentMember = updated;
    }
    _emitChange();
    return updated;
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
    _emitChange();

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
  Future<List<Settlement>> listSettlements() async {
    if (_currentMember == null) {
      throw const AuthException('Niet ingelogd.');
    }
    final sorted = List<Settlement>.from(_settlements)
      ..sort((a, b) {
        final dateCmp = b.date.compareTo(a.date);
        if (dateCmp != 0) return dateCmp;
        final aCreated = a.created ?? a.date;
        final bCreated = b.created ?? b.date;
        return bCreated.compareTo(aCreated);
      });
    return sorted;
  }

  @override
  Future<Settlement> createSettlement(CreateSettlementInput input) async {
    if (_currentMember == null || !_currentMember!.isAdmin) {
      throw const SettlementException(
        'Alleen beheerders kunnen verrekeningen aanmaken.',
      );
    }
    if (input.amountCents == 0) {
      throw const SettlementException(
        'Bedrag moet ongelijk aan € 0,00 zijn.',
      );
    }
    final memberIdx = _members.indexWhere((m) => m.id == input.memberId);
    if (memberIdx == -1) {
      throw const SettlementException('Lid niet gevonden.');
    }

    final settlement = Settlement(
      id: 's${_nextSettlementSeq++}',
      memberId: input.memberId,
      amountCents: input.amountCents,
      date: input.date,
      note: input.note.trim(),
      createdBy: _currentMember!.id,
      created: DateTime.now(),
    );
    _settlements.add(settlement);
    _members[memberIdx] = _members[memberIdx].copyWith(
      balanceCents: _members[memberIdx].balanceCents + input.amountCents,
    );
    _emitChange();
    return settlement;
  }

  @override
  Future<void> deleteSettlement(String settlementId) async {
    if (_currentMember == null || !_currentMember!.isAdmin) {
      throw const SettlementException(
        'Alleen beheerders kunnen verrekeningen verwijderen.',
      );
    }
    final idx = _settlements.indexWhere((s) => s.id == settlementId);
    if (idx == -1) {
      throw const SettlementException('Verrekening niet gevonden.');
    }
    final removed = _settlements.removeAt(idx);
    final memberIdx = _members.indexWhere((m) => m.id == removed.memberId);
    if (memberIdx != -1) {
      _members[memberIdx] = _members[memberIdx].copyWith(
        balanceCents: _members[memberIdx].balanceCents - removed.amountCents,
      );
    }
    _emitChange();
  }

  @override
  Future<List<MonthlyFruitSummary>> listMonthlyFruitSummaries(
    String month,
  ) async {
    if (_currentMember == null) {
      throw const AuthException('Niet ingelogd.');
    }

    final byMember = <String, List<Receipt>>{};
    for (final receipt in _receipts) {
      if (receipt.fruitCents <= 0) continue;
      if (monthKeyFromDate(receipt.date) != month) continue;
      byMember.putIfAbsent(receipt.payerId, () => <Receipt>[]).add(receipt);
    }

    final membersById = <String, Member>{
      for (final m in _members) m.id: m,
    };

    final summaries = <MonthlyFruitSummary>[];
    for (final entry in byMember.entries) {
      final member = membersById[entry.key];
      if (member == null) continue;
      var openCents = 0;
      var reimbursedCents = 0;
      var openCount = 0;
      var reimbursedCount = 0;
      for (final r in entry.value) {
        if (r.fruitStatus == ReceiptFruitStatus.reimbursed) {
          reimbursedCents += r.fruitCents;
          reimbursedCount++;
        } else {
          openCents += r.fruitCents;
          openCount++;
        }
      }
      summaries.add(
        MonthlyFruitSummary(
          id: '${month}_${member.id}',
          month: month,
          memberId: member.id,
          memberName: member.name,
          memberEmail: member.email,
          memberArchived: member.archived,
          openCents: openCents,
          reimbursedCents: reimbursedCents,
          totalCents: openCents + reimbursedCents,
          openCount: openCount,
          reimbursedCount: reimbursedCount,
          receiptCount: entry.value.length,
        ),
      );
    }

    summaries.sort((a, b) {
      final nameCmp =
          a.memberName.toLowerCase().compareTo(b.memberName.toLowerCase());
      return nameCmp != 0 ? nameCmp : a.memberId.compareTo(b.memberId);
    });
    return summaries;
  }

  @override
  Future<MarkFruitReimbursementsResult> markFruitReimbursements({
    required ReceiptFruitStatus status,
    List<String>? receiptIds,
    String? memberId,
    String? month,
  }) async {
    if (_currentMember == null) {
      throw const AuthException('Niet ingelogd.');
    }
    if (!_currentMember!.isAdmin) {
      throw const FruitReimbursementException(
        'Alleen beheerders kunnen de fruitvergoeding-status wijzigen.',
      );
    }

    final hasIds = receiptIds != null;
    final hasMemberOrMonth = memberId != null || month != null;
    if (hasIds == hasMemberOrMonth) {
      throw const FruitReimbursementException(
        'Geef ofwel receiptIds ofwel memberId en month op.',
      );
    }

    final targetIndices = <int>[];
    if (hasIds) {
      if (receiptIds.isEmpty) {
        throw const FruitReimbursementException(
          'Geef minimaal één geldig bonnetje-ID op.',
        );
      }
      final uniqueIds = receiptIds.toSet();
      for (final id in uniqueIds) {
        final idx = _receipts.indexWhere((r) => r.id == id);
        if (idx == -1) {
          throw const FruitReimbursementException('Bonnetje niet gevonden.');
        }
        if (_receipts[idx].fruitCents <= 0) {
          throw const FruitReimbursementException(
            'Dit bonnetje heeft geen fruitbedrag om te markeren.',
          );
        }
        targetIndices.add(idx);
      }
    } else {
      if (memberId == null ||
          memberId.isEmpty ||
          month == null ||
          !RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(month)) {
        throw const FruitReimbursementException(
          'Ongeldige lid- of maandselectie.',
        );
      }
      for (var i = 0; i < _receipts.length; i++) {
        final r = _receipts[i];
        if (r.payerId == memberId &&
            r.fruitCents > 0 &&
            monthKeyFromDate(r.date) == month) {
          targetIndices.add(i);
        }
      }
    }

    final updatedIds = <String>[];
    for (final idx in targetIndices) {
      final existing = _receipts[idx];
      if (existing.fruitStatus != status) {
        _receipts[idx] = existing.copyWith(
          fruitStatus: status,
          updatedBy: _currentMember!.id,
        );
        updatedIds.add(existing.id);
      }
    }

    if (updatedIds.isNotEmpty) {
      _emitChange();
    }

    return MarkFruitReimbursementsResult(
      status: status,
      updatedCount: updatedIds.length,
      updatedIds: updatedIds,
    );
  }

  @override
  Future<LunchStatistics> getLunchStatistics() async {
    if (_currentMember == null) {
      throw const AuthException('Niet ingelogd.');
    }

    final lunchReceipts = _receipts.where((r) => r.lunchCents > 0).toList();
    var totalLunchCents = 0;
    var totalParticipations = 0;
    final timesPaidByMember = <String, int>{};
    final paidCentsByMember = <String, int>{};
    final participationsByMember = <String, int>{};
    final shareCentsByMember = <String, int>{};

    for (final receipt in lunchReceipts) {
      totalLunchCents += receipt.lunchCents;
      timesPaidByMember[receipt.payerId] =
          (timesPaidByMember[receipt.payerId] ?? 0) + 1;
      paidCentsByMember[receipt.payerId] =
          (paidCentsByMember[receipt.payerId] ?? 0) + receipt.lunchCents;

      for (final participant in receipt.participants) {
        totalParticipations += 1;
        participationsByMember[participant.memberId] =
            (participationsByMember[participant.memberId] ?? 0) + 1;
        shareCentsByMember[participant.memberId] =
            (shareCentsByMember[participant.memberId] ?? 0) +
                participant.shareCents;
      }
    }

    final avgCostPerParticipantCents = totalParticipations > 0
        ? (totalLunchCents / totalParticipations).round()
        : 0;

    final memberStats = _members.map((member) {
      final timesPaid = timesPaidByMember[member.id] ?? 0;
      final paidCents = paidCentsByMember[member.id] ?? 0;
      final participations = participationsByMember[member.id] ?? 0;
      final shareCents = shareCentsByMember[member.id] ?? 0;
      final avgCost =
          participations > 0 ? (shareCents / participations).round() : 0;
      return MemberLunchStatistic(
        memberId: member.id,
        memberName: member.name,
        archived: member.archived,
        timesPaid: timesPaid,
        totalLunchPaidCents: paidCents,
        lunchParticipations: participations,
        totalLunchShareCents: shareCents,
        avgLunchCostCents: avgCost,
      );
    }).toList()
      ..sort((a, b) {
        final paidCmp = b.timesPaid.compareTo(a.timesPaid);
        if (paidCmp != 0) return paidCmp;
        final nameCmp =
            a.memberName.toLowerCase().compareTo(b.memberName.toLowerCase());
        return nameCmp != 0 ? nameCmp : a.memberId.compareTo(b.memberId);
      });

    return LunchStatistics(
      totalLunchRuns: lunchReceipts.length,
      totalLunchCents: totalLunchCents,
      totalParticipations: totalParticipations,
      avgCostPerParticipantCents: avgCostPerParticipantCents,
      memberStats: memberStats,
    );
  }

  @override
  Stream<void> watchBalanceChanges() => _balanceChangesController.stream;

  void dispose() {
    _balanceChangesController.close();
  }
}
