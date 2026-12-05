import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:trektrack/data/pocketbase_trektrack_repository.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/domain/receipt.dart';

import 'fakes/in_memory_trektrack_repository.dart';

void main() {
  group('PocketBaseTrekTrackRepository receipt contract', () {
    test(
      'createReceipt sends total_cents and fruit_cents without lunch_cents and parses derived lunchCents',
      () async {
        Map<String, dynamic>? capturedBody;
        Uri? capturedUrl;
        String? capturedMethod;

        final mockClient = MockClient((request) async {
          capturedMethod = request.method;
          capturedUrl = request.url;
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;

          return http.Response(
            jsonEncode({
              'receipt': {
                'id': 'r_100',
                'date': '2026-12-05 00:00:00.000Z',
                'payer': 'm1',
                'total_cents': 1000,
                'fruit_cents': 200,
                'fruit_status': 'open',
                'photo': '',
                'note': 'AH lunch + fruit',
                'source': 'manual',
                'external_id': '',
                'created_by': 'm1',
                'updated_by': 'm1',
              },
              'participants': [
                {
                  'id': 'p1',
                  'receipt': 'r_100',
                  'member': 'm1',
                  'personal_extra_cents': 0,
                  'share_cents': 400,
                },
                {
                  'id': 'p2',
                  'receipt': 'r_100',
                  'member': 'm2',
                  'personal_extra_cents': 0,
                  'share_cents': 400,
                },
              ],
              'items': const <dynamic>[],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final pb = PocketBase(
          'http://127.0.0.1:8090',
          httpClientFactory: () => mockClient,
        );
        final repo = PocketBaseTrekTrackRepository(pb);

        final created = await repo.createReceipt(
          CreateReceiptInput(
            date: DateTime(2026, 12, 5),
            payerId: 'm1',
            participantIds: const ['m1', 'm2'],
            totalCents: 1000,
            fruitCents: 200,
            note: 'AH lunch + fruit',
          ),
        );

        expect(capturedMethod, 'POST');
        expect(capturedUrl?.path, '/api/trektrack/receipts');
        expect(capturedBody, isNotNull);
        expect(capturedBody!['total_cents'], 1000);
        expect(capturedBody!['fruit_cents'], 200);
        expect(capturedBody!.containsKey('lunch_cents'), isFalse);

        expect(created.id, 'r_100');
        expect(created.totalCents, 1000);
        expect(created.fruitCents, 200);
        expect(created.lunchCents, 800);
      },
    );

    test(
      'updateReceipt sends total_cents and fruit_cents without lunch_cents and parses derived lunchCents',
      () async {
        Map<String, dynamic>? capturedBody;
        Uri? capturedUrl;
        String? capturedMethod;

        final mockClient = MockClient((request) async {
          capturedMethod = request.method;
          capturedUrl = request.url;
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;

          return http.Response(
            jsonEncode({
              'receipt': {
                'id': 'r_100',
                'date': '2026-12-05 00:00:00.000Z',
                'payer': 'm1',
                'total_cents': 1450,
                'fruit_cents': 450,
                'fruit_status': 'open',
                'photo': '',
                'note': 'Bijgewerkt',
                'source': 'manual',
                'external_id': '',
                'created_by': 'm1',
                'updated_by': 'm2',
              },
              'participants': [
                {
                  'id': 'p1',
                  'receipt': 'r_100',
                  'member': 'm1',
                  'personal_extra_cents': 0,
                  'share_cents': 500,
                },
                {
                  'id': 'p2',
                  'receipt': 'r_100',
                  'member': 'm2',
                  'personal_extra_cents': 0,
                  'share_cents': 500,
                },
              ],
              'items': const <dynamic>[],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final pb = PocketBase(
          'http://127.0.0.1:8090',
          httpClientFactory: () => mockClient,
        );
        final repo = PocketBaseTrekTrackRepository(pb);

        final updated = await repo.updateReceipt(
          'r_100',
          UpdateReceiptInput(
            date: DateTime(2026, 12, 5),
            payerId: 'm1',
            participantIds: const ['m1', 'm2'],
            totalCents: 1450,
            fruitCents: 450,
            note: 'Bijgewerkt',
          ),
        );

        expect(capturedMethod, 'PATCH');
        expect(capturedUrl?.path, '/api/trektrack/receipts/r_100');
        expect(capturedBody, isNotNull);
        expect(capturedBody!['total_cents'], 1450);
        expect(capturedBody!['fruit_cents'], 450);
        expect(capturedBody!.containsKey('lunch_cents'), isFalse);

        expect(updated.totalCents, 1450);
        expect(updated.fruitCents, 450);
        expect(updated.lunchCents, 1000);
      },
    );

    test(
      'getReceipt reads total_cents and fruit_cents from PocketBase collection record',
      () async {
        final mockClient = MockClient((request) async {
          return http.Response(
            jsonEncode({
              'id': 'r_200',
              'collectionId': 'receipts',
              'collectionName': 'receipts',
              'date': '2026-12-05 00:00:00.000Z',
              'payer': 'm1',
              'total_cents': 1250,
              'fruit_cents': 350,
              'fruit_status': 'open',
              'photo': '',
              'note': 'Record check',
              'source': 'manual',
              'external_id': '',
              'created_by': 'm1',
              'updated_by': 'm1',
              'expand': {
                'receipt_participants_via_receipt': const <dynamic>[],
                'receipt_items_via_receipt': const <dynamic>[],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final pb = PocketBase(
          'http://127.0.0.1:8090',
          httpClientFactory: () => mockClient,
        );
        final repo = PocketBaseTrekTrackRepository(pb);

        final receipt = await repo.getReceipt('r_200');
        expect(receipt, isNotNull);
        expect(receipt!.totalCents, 1250);
        expect(receipt.fruitCents, 350);
        expect(receipt.lunchCents, 900);
      },
    );
  });

  group('InMemoryTrekTrackRepository receipt contract', () {
    final anna = Member(
      id: 'm1',
      name: 'Anna Admin',
      email: 'anna@example.com',
      role: MemberRole.admin,
      balanceCents: 0,
    );
    final bram = Member(
      id: 'm2',
      name: 'Bram Bakker',
      email: 'bram@example.com',
      role: MemberRole.member,
      balanceCents: 0,
    );

    test(
      'credits payer with derived lunchCents (totalCents - fruitCents) and rejects fruitCents > totalCents',
      () async {
        final repo = InMemoryTrekTrackRepository(
          members: [anna, bram],
          initialSession: anna,
        );

        await expectLater(
          repo.createReceipt(
            CreateReceiptInput(
              date: DateTime(2026, 12, 5),
              payerId: anna.id,
              participantIds: [anna.id, bram.id],
              totalCents: 500,
              fruitCents: 600,
            ),
          ),
          throwsA(isA<ReceiptException>()),
        );

        await expectLater(
          repo.createReceipt(
            CreateReceiptInput(
              date: DateTime(2026, 12, 5),
              payerId: anna.id,
              participantIds: const [],
              totalCents: 0,
              fruitCents: 0,
            ),
          ),
          throwsA(isA<ReceiptException>()),
        );

        final created = await repo.createReceipt(
          CreateReceiptInput(
            date: DateTime(2026, 12, 5),
            payerId: anna.id,
            participantIds: [anna.id, bram.id],
            totalCents: 1000,
            fruitCents: 200,
          ),
        );

        expect(created.totalCents, 1000);
        expect(created.fruitCents, 200);
        expect(created.lunchCents, 800);

        final members = await repo.listActiveMembers();
        final byId = {for (final m in members) m.id: m};
        // Anna pays €8,00 lunch, share €4,00 -> +€4,00; Bram share €4,00 -> -€4,00
        expect(byId[anna.id]?.balanceCents, 400);
        expect(byId[bram.id]?.balanceCents, -400);
      },
    );
  });
}
