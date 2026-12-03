import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:pocketbase/pocketbase.dart';

import '../domain/fruit_reimbursement.dart';
import '../domain/lunch_statistics.dart';
import '../domain/member.dart';
import '../domain/receipt.dart';
import '../domain/settlement.dart';
import 'trektrack_repository.dart';

class PocketBaseTrekTrackRepository implements TrekTrackRepository {
  PocketBaseTrekTrackRepository(this._pb);

  final PocketBase _pb;

  PocketBase get client => _pb;

  @override
  Member? get currentMember {
    if (!_pb.authStore.isValid) return null;
    final record = _pb.authStore.record;
    if (record == null) return null;
    return _memberFromRecord(record);
  }

  @override
  Future<Member?> restoreSession() async {
    if (!_pb.authStore.isValid) {
      return null;
    }
    try {
      final auth = await _pb.collection('users').authRefresh();
      return _memberFromRecord(auth.record);
    } on ClientException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        _pb.authStore.clear();
        return null;
      }
      // Keep locally stored session when offline/transient network error occurs.
      return currentMember;
    }
  }

  @override
  Future<Member> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final auth = await _pb.collection('users').authWithPassword(
            email.trim(),
            password,
          );
      return _memberFromRecord(auth.record);
    } on ClientException catch (e) {
      if (e.statusCode == 400 || e.statusCode == 401 || e.statusCode == 403) {
        throw const AuthException('Onjuist e-mailadres of wachtwoord.');
      }
      throw const AuthException('Kan geen verbinding maken met de server.');
    }
  }

  @override
  Future<void> signOut() async {
    _pb.authStore.clear();
  }

  @override
  Future<List<Member>> listActiveMembers() async {
    final records = await _pb.collection('member_balances').getFullList(
          filter: 'archived = false',
          sort: 'balance_cents,name',
        );
    return records.map(_memberFromRecord).toList();
  }

  @override
  Future<List<Member>> listAllMembers() async {
    final records = await _pb.collection('member_balances').getFullList(
          sort: 'archived,name',
        );
    return records.map(_memberFromRecord).toList();
  }

  @override
  Future<Member> createMember(CreateMemberInput input) async {
    try {
      final record = await _pb.collection('users').create(
            body: {
              'name': input.name.trim(),
              'email': input.email.trim(),
              'emailVisibility': true,
              'password': input.password,
              'passwordConfirm': input.password,
              'role': input.role.toApi(),
              'archived': false,
            },
          );
      return _memberFromRecord(record);
    } on ClientException catch (e) {
      throw MemberException(
        _extractClientError(
          e,
          fallback: 'Aanmaken van lid is mislukt.',
        ),
      );
    }
  }

  @override
  Future<Member> updateMember(
    String memberId, {
    MemberRole? role,
    bool? archived,
    String? name,
  }) async {
    final body = <String, dynamic>{};
    if (role != null) body['role'] = role.toApi();
    if (archived != null) body['archived'] = archived;
    if (name != null) body['name'] = name.trim();

    try {
      final record = await _pb.collection('users').update(
            memberId,
            body: body,
          );
      return _memberFromRecord(record);
    } on ClientException catch (e) {
      throw MemberException(
        _extractClientError(
          e,
          fallback: 'Bijwerken van lid is mislukt.',
        ),
      );
    }
  }

  @override
  Future<Receipt> createReceipt(CreateReceiptInput input) async {
    try {
      final participantSet = input.participantIds.toSet();
      final body = <String, dynamic>{
        'date': _formatApiDate(input.date),
        'payer': input.payerId,
        'lunch_cents': input.lunchCents,
        'fruit_cents': input.fruitCents,
        'note': input.note.trim(),
        'source': input.source.toApi(),
        if (input.externalId.trim().isNotEmpty)
          'external_id': input.externalId.trim(),
        'participants': [
          for (final id in input.participantIds)
            {
              'member': id,
              'personal_extra_cents': input.personalExtrasByMemberId[id] ?? 0,
            },
        ],
        if (input.items.isNotEmpty)
          'items': [
            for (final item in input.items)
              {
                'name': item.name.trim(),
                'amount_cents': item.amountCents,
                'quantity': item.quantity,
                'category': item.category.toApi(),
                if (item.assignedToId != null && item.assignedToId!.isNotEmpty)
                  'assigned_to': item.assignedToId,
              },
          ],
      };

      final extraNonParticipants = <String, int>{
        for (final entry in input.personalExtrasByMemberId.entries)
          if (!participantSet.contains(entry.key)) entry.key: entry.value,
      };
      if (extraNonParticipants.isNotEmpty) {
        body['personal_extras'] = extraNonParticipants;
      }

      final response = await _pb.send<Map<String, dynamic>>(
        '/api/trektrack/receipts',
        method: 'POST',
        body: body,
      );
      final created = _receiptFromApiPayload(response);
      if (input.photo != null) {
        final withPhoto = await uploadReceiptPhoto(created.id, input.photo!);
        return withPhoto.copyWith(
          participants: created.participants,
          items: created.items,
        );
      }
      return created;
    } on ReceiptException {
      rethrow;
    } on ClientException catch (e) {
      final message = e.response['message'];
      if (message is String && message.isNotEmpty) {
        throw ReceiptException(message);
      }
      throw const ReceiptException('Opslaan van bonnetje is mislukt.');
    }
  }

  @override
  Future<List<Receipt>> listReceipts({
    String? month,
    String? payerId,
  }) async {
    final filters = <String>[];
    if (month != null && month.isNotEmpty) {
      final range = _monthFilterRange(month);
      if (range != null) {
        filters.add('date >= "${range.$1}" && date < "${range.$2}"');
      }
    }
    if (payerId != null && payerId.isNotEmpty) {
      final escaped = payerId.replaceAll('"', '');
      filters.add('payer = "$escaped"');
    }

    final records = await _pb.collection('receipts').getFullList(
          filter: filters.isEmpty ? '' : filters.join(' && '),
          sort: '-date,-created',
          expand: 'receipt_participants_via_receipt,receipt_items_via_receipt',
        );
    return records.map(_receiptFromRecord).toList();
  }

  @override
  Future<Receipt?> getReceipt(String id) async {
    try {
      final record = await _pb.collection('receipts').getOne(
            id,
            expand: 'receipt_participants_via_receipt,receipt_items_via_receipt',
          );
      return _receiptFromRecord(record);
    } on ClientException catch (e) {
      if (e.statusCode == 404) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<Receipt> updateReceipt(String id, UpdateReceiptInput input) async {
    try {
      final body = <String, dynamic>{
        'date': _formatApiDate(input.date),
        'payer': input.payerId,
        'lunch_cents': input.lunchCents,
        'fruit_cents': input.fruitCents,
        'note': input.note.trim(),
        'participants': [
          for (final memberId in input.participantIds)
            {
              'member': memberId,
              'personal_extra_cents':
                  input.personalExtrasByMemberId[memberId] ?? 0,
            },
        ],
      };
      if (input.fruitStatus != null) {
        body['fruit_status'] = input.fruitStatus!.toApi();
      }
      if (input.items != null) {
        body['items'] = [
          for (final item in input.items!)
            {
              'name': item.name.trim(),
              'amount_cents': item.amountCents,
              'quantity': item.quantity,
              'category': item.category.toApi(),
              if (item.assignedToId != null && item.assignedToId!.isNotEmpty)
                'assigned_to': item.assignedToId,
            },
        ];
      }
      final response = await _pb.send<Map<String, dynamic>>(
        '/api/trektrack/receipts/$id',
        method: 'PATCH',
        body: body,
      );
      return _receiptFromApiPayload(response);
    } on ClientException catch (e) {
      final message = e.response['message'];
      if (message is String && message.isNotEmpty) {
        throw ReceiptException(message);
      }
      throw const ReceiptException('Bijwerken van bonnetje is mislukt.');
    }
  }

  @override
  Future<void> deleteReceipt(String id) async {
    try {
      await _pb.send<dynamic>(
        '/api/trektrack/receipts/$id',
        method: 'DELETE',
      );
    } on ClientException catch (e) {
      final message = e.response['message'];
      if (message is String && message.isNotEmpty) {
        throw ReceiptException(message);
      }
      throw const ReceiptException('Verwijderen van bonnetje is mislukt.');
    }
  }

  @override
  Future<Receipt> uploadReceiptPhoto(
    String receiptId,
    ReceiptPhoto photo,
  ) async {
    try {
      final mediaType = _parseMediaType(photo.mimeType);
      final response = await _pb.send<Map<String, dynamic>>(
        '/api/trektrack/receipts/$receiptId/photo',
        method: 'POST',
        files: [
          http.MultipartFile.fromBytes(
            'photo',
            photo.bytes,
            filename: photo.filename,
            contentType: mediaType,
          ),
        ],
      );
      return _receiptFromApiPayload(response);
    } on ClientException catch (e) {
      throw ReceiptException(
        _extractClientError(
          e,
          fallback: 'Uploaden van bonnetjefoto is mislukt.',
        ),
      );
    }
  }

  @override
  Future<Receipt> deleteReceiptPhoto(String receiptId) async {
    try {
      final response = await _pb.send<Map<String, dynamic>>(
        '/api/trektrack/receipts/$receiptId/photo',
        method: 'DELETE',
      );
      return _receiptFromApiPayload(response);
    } on ClientException catch (e) {
      throw ReceiptException(
        _extractClientError(
          e,
          fallback: 'Verwijderen van bonnetjefoto is mislukt.',
        ),
      );
    }
  }

  MediaType _parseMediaType(String mimeType) {
    try {
      return MediaType.parse(mimeType);
    } catch (_) {
      return MediaType('image', 'jpeg');
    }
  }

  @override
  Future<List<Settlement>> listSettlements() async {
    final records = await _pb.collection('settlements').getFullList(
          sort: '-date,-created',
        );
    return records.map(_settlementFromRecord).toList();
  }

  @override
  Future<Settlement> createSettlement(CreateSettlementInput input) async {
    try {
      final record = await _pb.collection('settlements').create(
            body: {
              'member': input.memberId,
              'amount_cents': input.amountCents,
              'date': _formatApiDate(input.date),
              'note': input.note.trim(),
            },
          );
      return _settlementFromRecord(record);
    } on ClientException catch (e) {
      throw SettlementException(
        _extractClientError(
          e,
          fallback: 'Opslaan van verrekening is mislukt.',
        ),
      );
    }
  }

  @override
  Future<void> deleteSettlement(String settlementId) async {
    try {
      await _pb.collection('settlements').delete(settlementId);
    } on ClientException catch (e) {
      throw SettlementException(
        _extractClientError(
          e,
          fallback: 'Verwijderen van verrekening is mislukt.',
        ),
      );
    }
  }

  @override
  Future<List<MonthlyFruitSummary>> listMonthlyFruitSummaries(
    String month,
  ) async {
    final escapedMonth = month.replaceAll('"', '');
    final records = await _pb.collection('monthly_fruit_summary').getFullList(
          filter: 'month = "$escapedMonth"',
          sort: 'member_name,member',
        );
    return records.map(_monthlyFruitSummaryFromRecord).toList();
  }

  @override
  Future<MarkFruitReimbursementsResult> markFruitReimbursements({
    required ReceiptFruitStatus status,
    List<String>? receiptIds,
    String? memberId,
    String? month,
  }) async {
    final body = <String, dynamic>{
      'status': status.toApi(),
      'receipt_ids': ?receiptIds,
      'member': ?memberId,
      'month': ?month,
    };

    try {
      final response = await _pb.send<Map<String, dynamic>>(
        '/api/trektrack/fruit-reimbursements/mark',
        method: 'POST',
        body: body,
      );
      final rawIds = (response['updated_ids'] as List<dynamic>?) ?? const [];
      return MarkFruitReimbursementsResult(
        status: ReceiptFruitStatus.fromApi(
          response['status'] as String? ?? status.toApi(),
        ),
        updatedCount: (response['updated_count'] as num?)?.toInt() ?? 0,
        updatedIds: rawIds.whereType<String>().toList(),
      );
    } on ClientException catch (e) {
      throw FruitReimbursementException(
        _extractClientError(
          e,
          fallback: 'Bijwerken van fruitvergoeding-status is mislukt.',
        ),
      );
    }
  }

  MonthlyFruitSummary _monthlyFruitSummaryFromRecord(RecordModel record) {
    return MonthlyFruitSummary(
      id: record.id,
      month: record.getStringValue('month'),
      memberId: record.getStringValue('member'),
      memberName: record.getStringValue('member_name'),
      memberEmail: record.getStringValue('member_email'),
      memberArchived: record.getBoolValue('member_archived'),
      openCents: record.getIntValue('open_cents'),
      reimbursedCents: record.getIntValue('reimbursed_cents'),
      totalCents: record.getIntValue('total_cents'),
      openCount: record.getIntValue('open_count'),
      reimbursedCount: record.getIntValue('reimbursed_count'),
      receiptCount: record.getIntValue('receipt_count'),
    );
  }

  @override
  Future<LunchStatistics> getLunchStatistics() async {
    final results = await Future.wait([
      _pb.collection('lunch_overview_statistics').getFullList(),
      _pb.collection('lunch_statistics').getFullList(sort: '-times_paid,name'),
    ]);
    final overviewRecords = results[0];
    final memberRecords = results[1];

    final overview = overviewRecords.isNotEmpty ? overviewRecords.first : null;
    final memberStats = memberRecords
        .map(
          (record) => MemberLunchStatistic(
            memberId: record.id,
            memberName: record.getStringValue('name'),
            archived: record.getBoolValue('archived'),
            timesPaid: record.getIntValue('times_paid'),
            totalLunchPaidCents: record.getIntValue('total_lunch_paid_cents'),
            lunchParticipations: record.getIntValue('lunch_participations'),
            totalLunchShareCents: record.getIntValue('total_lunch_share_cents'),
            avgLunchCostCents: record.getIntValue('avg_lunch_cost_cents'),
          ),
        )
        .toList();

    return LunchStatistics(
      totalLunchRuns: overview?.getIntValue('total_lunch_runs') ?? 0,
      totalLunchCents: overview?.getIntValue('total_lunch_cents') ?? 0,
      totalParticipations: overview?.getIntValue('total_participations') ?? 0,
      avgCostPerParticipantCents:
          overview?.getIntValue('avg_cost_per_participant_cents') ?? 0,
      memberStats: memberStats,
    );
  }

  @override
  Stream<void> watchBalanceChanges() {
    late final StreamController<void> controller;
    final unsubscribers = <UnsubscribeFunc>[];
    var cancelled = false;

    void notify(_) {
      if (!controller.isClosed) {
        controller.add(null);
      }
    }

    controller = StreamController<void>(
      onListen: () async {
        for (final collectionName in const ['receipts', 'settlements', 'users']) {
          if (cancelled) break;
          try {
            final unsub =
                await _pb.collection(collectionName).subscribe('*', notify);
            if (cancelled) {
              await unsub();
            } else {
              unsubscribers.add(unsub);
            }
          } catch (_) {
            // Swallow transient SSE subscription errors; user can still refresh.
          }
        }
      },
      onCancel: () async {
        cancelled = true;
        final toClean = List<UnsubscribeFunc>.from(unsubscribers);
        unsubscribers.clear();
        for (final unsub in toClean) {
          try {
            await unsub();
          } catch (_) {
            // Ignore unsubscribe cleanup failures.
          }
        }
      },
    );

    return controller.stream;
  }

  String _extractClientError(ClientException e, {required String fallback}) {
    final message = e.response['message'];
    if (message is String && message.isNotEmpty) {
      return message;
    }
    return fallback;
  }

  String _formatApiDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Receipt _receiptFromApiPayload(Map<String, dynamic> payload) {
    final receiptJson =
        (payload['receipt'] as Map<String, dynamic>?) ?? payload;
    final rawParticipants =
        (payload['participants'] as List<dynamic>?) ?? const [];
    final rawItems = (payload['items'] as List<dynamic>?) ?? const [];

    final participants = rawParticipants
        .whereType<Map<String, dynamic>>()
        .map(
          (p) => ReceiptParticipant(
            id: p['id'] as String? ?? '',
            receiptId: p['receipt'] as String? ?? '',
            memberId: p['member'] as String? ?? '',
            personalExtraCents: (p['personal_extra_cents'] as num?)?.toInt() ?? 0,
            shareCents: (p['share_cents'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList();

    final items = rawItems
        .whereType<Map<String, dynamic>>()
        .map((item) {
          final assigned = (item['assigned_to'] as String? ?? '').trim();
          return ReceiptItem(
            id: item['id'] as String? ?? '',
            receiptId: item['receipt'] as String? ?? '',
            name: item['name'] as String? ?? '',
            amountCents: (item['amount_cents'] as num?)?.toInt() ?? 0,
            quantity: (item['quantity'] as num?)?.toInt() ?? 1,
            category: ReceiptItemCategory.fromApi(
              item['category'] as String? ?? 'lunch',
            ),
            assignedToId: assigned.isEmpty ? null : assigned,
          );
        })
        .toList();

    final dateRaw = receiptJson['date'] as String? ?? '';
    final parsedDate = DateTime.tryParse(dateRaw) ?? DateTime.now();
    final photo = receiptJson['photo'] as String? ?? '';
    final rawPhotoUrl = receiptJson['photo_url'] as String? ?? '';
    final resolvedPhotoUrl = rawPhotoUrl.isNotEmpty
        ? _pb.buildURL(rawPhotoUrl).toString()
        : photo.isNotEmpty
            ? _pb
                .buildURL(
                  '/api/files/receipts/${receiptJson['id']}/${Uri.encodeComponent(photo)}',
                )
                .toString()
            : '';

    return Receipt(
      id: receiptJson['id'] as String? ?? '',
      date: parsedDate,
      payerId: receiptJson['payer'] as String? ?? '',
      lunchCents: (receiptJson['lunch_cents'] as num?)?.toInt() ?? 0,
      fruitCents: (receiptJson['fruit_cents'] as num?)?.toInt() ?? 0,
      fruitStatus: ReceiptFruitStatus.fromApi(
        receiptJson['fruit_status'] as String? ?? 'open',
      ),
      photo: photo,
      photoUrl: resolvedPhotoUrl,
      note: receiptJson['note'] as String? ?? '',
      source: ReceiptSource.fromApi(
        receiptJson['source'] as String? ?? 'manual',
      ),
      externalId: receiptJson['external_id'] as String? ?? '',
      createdBy: receiptJson['created_by'] as String? ?? '',
      updatedBy: receiptJson['updated_by'] as String? ?? '',
      participants: participants,
      items: items,
    );
  }

  (String, String)? _monthFilterRange(String month) {
    final parts = month.split('-');
    if (parts.length != 2) return null;
    final year = int.tryParse(parts[0]);
    final monthNum = int.tryParse(parts[1]);
    if (year == null || monthNum == null || monthNum < 1 || monthNum > 12) {
      return null;
    }
    final nextYear = monthNum == 12 ? year + 1 : year;
    final nextMonth = monthNum == 12 ? 1 : monthNum + 1;
    final start =
        '${year.toString().padLeft(4, '0')}-${monthNum.toString().padLeft(2, '0')}-01 00:00:00';
    final end =
        '${nextYear.toString().padLeft(4, '0')}-${nextMonth.toString().padLeft(2, '0')}-01 00:00:00';
    return (start, end);
  }

  Receipt _receiptFromRecord(RecordModel record) {
    final expanded = record.get<List<RecordModel>>(
      'expand.receipt_participants_via_receipt',
      const [],
    );
    final participants = expanded
        .map(
          (p) => ReceiptParticipant(
            id: p.id,
            receiptId: p.getStringValue('receipt'),
            memberId: p.getStringValue('member'),
            personalExtraCents: p.getIntValue('personal_extra_cents'),
            shareCents: p.getIntValue('share_cents'),
          ),
        )
        .toList();

    final expandedItems = record.get<List<RecordModel>>(
      'expand.receipt_items_via_receipt',
      const [],
    );
    final items = expandedItems.map((item) {
      final assigned = item.getStringValue('assigned_to').trim();
      return ReceiptItem(
        id: item.id,
        receiptId: item.getStringValue('receipt'),
        name: item.getStringValue('name'),
        amountCents: item.getIntValue('amount_cents'),
        quantity: item.getIntValue('quantity'),
        category: ReceiptItemCategory.fromApi(item.getStringValue('category')),
        assignedToId: assigned.isEmpty ? null : assigned,
      );
    }).toList();

    final dateRaw = record.getStringValue('date');
    final parsedDate = DateTime.tryParse(dateRaw) ?? DateTime.now();

    final photoName = record.getStringValue('photo');
    final photoUrl = photoName.isNotEmpty
        ? _pb.files.getURL(record, photoName).toString()
        : '';

    return Receipt(
      id: record.id,
      date: parsedDate,
      payerId: record.getStringValue('payer'),
      lunchCents: record.getIntValue('lunch_cents'),
      fruitCents: record.getIntValue('fruit_cents'),
      fruitStatus: ReceiptFruitStatus.fromApi(
        record.getStringValue('fruit_status'),
      ),
      photo: photoName,
      photoUrl: photoUrl,
      note: record.getStringValue('note'),
      source: ReceiptSource.fromApi(record.getStringValue('source')),
      externalId: record.getStringValue('external_id'),
      createdBy: record.getStringValue('created_by'),
      updatedBy: record.getStringValue('updated_by'),
      participants: participants,
      items: items,
    );
  }

  Settlement _settlementFromRecord(RecordModel record) {
    final dateRaw = record.getStringValue('date');
    final createdRaw = record.getStringValue('created');
    return Settlement(
      id: record.id,
      memberId: record.getStringValue('member'),
      amountCents: record.getIntValue('amount_cents'),
      date: DateTime.tryParse(dateRaw) ?? DateTime.now(),
      note: record.getStringValue('note'),
      createdBy: record.getStringValue('created_by'),
      created: createdRaw.isNotEmpty ? DateTime.tryParse(createdRaw) : null,
    );
  }

  Member _memberFromRecord(RecordModel record) {
    return Member(
      id: record.id,
      name: record.getStringValue('name'),
      email: record.getStringValue('email'),
      role: MemberRole.fromApi(record.getStringValue('role')),
      archived: record.getBoolValue('archived'),
      balanceCents: record.getIntValue('balance_cents'),
    );
  }
}
