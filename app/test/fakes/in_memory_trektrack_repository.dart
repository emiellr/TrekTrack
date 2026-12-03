import 'dart:async';

import 'package:trektrack/data/trektrack_repository.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/domain/receipt.dart';

class InMemoryTrekTrackRepository implements TrekTrackRepository {
  InMemoryTrekTrackRepository({
    List<Member> members = const [],
    Map<String, String> passwordsByEmail = const {},
    Member? initialSession,
  })  : _members = List<Member>.from(members),
        _passwordsByEmail = Map<String, String>.from(passwordsByEmail),
        _currentMember = initialSession;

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
    return updated;
  }

  @override
  Stream<void> watchBalanceChanges() => _balanceChangesController.stream;

  void dispose() {
    _balanceChangesController.close();
  }
}
