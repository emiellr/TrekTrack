import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trektrack/app.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/domain/receipt.dart';
import 'package:trektrack/state/providers.dart';

import 'fakes/in_memory_trektrack_repository.dart';

void main() {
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
  final clara = Member(
    id: 'm3',
    name: 'Clara Copier',
    email: 'clara@example.com',
    role: MemberRole.member,
    balanceCents: 0,
  );

  testWidgets(
    'history screen lists receipts newest-first, supports month and payer filters, and refreshes on realtime changes',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara],
        initialSession: bram,
      );

      final rNov = await repo.createReceipt(
        CreateReceiptInput(
          date: DateTime(2026, 11, 15),
          payerId: anna.id,
          participantIds: [anna.id, bram.id],
          totalCents: 1000,
          note: 'November broodjes',
        ),
      );
      final rDecOld = await repo.createReceipt(
        CreateReceiptInput(
          date: DateTime(2026, 12, 2),
          payerId: bram.id,
          participantIds: [anna.id, bram.id, clara.id],
          totalCents: 1900,
          fruitCents: 400,
          note: 'December vroeg',
        ),
      );
      final rDecNew = await repo.createReceipt(
        CreateReceiptInput(
          date: DateTime(2026, 12, 5),
          payerId: anna.id,
          participantIds: [anna.id, clara.id],
          totalCents: 800,
          note: 'December laat',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Navigate to Geschiedenis tab
      await tester.tap(find.text('Geschiedenis'));
      await tester.pumpAndSettle();

      // All three receipts visible in reverse chronological order
      expect(find.byKey(Key('receipt-tile-${rDecNew.id}')), findsOneWidget);
      expect(find.byKey(Key('receipt-tile-${rDecOld.id}')), findsOneWidget);
      expect(find.byKey(Key('receipt-tile-${rNov.id}')), findsOneWidget);

      final decNewY =
          tester.getTopLeft(find.byKey(Key('receipt-tile-${rDecNew.id}'))).dy;
      final decOldY =
          tester.getTopLeft(find.byKey(Key('receipt-tile-${rDecOld.id}'))).dy;
      final novY =
          tester.getTopLeft(find.byKey(Key('receipt-tile-${rNov.id}'))).dy;
      expect(decNewY, lessThan(decOldY));
      expect(decOldY, lessThan(novY));

      // Filter by month: november 2026
      await tester.tap(find.byKey(const Key('history-month-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('november 2026').last);
      await tester.pumpAndSettle();

      expect(find.byKey(Key('receipt-tile-${rNov.id}')), findsOneWidget);
      expect(find.byKey(Key('receipt-tile-${rDecNew.id}')), findsNothing);
      expect(find.byKey(Key('receipt-tile-${rDecOld.id}')), findsNothing);

      // Reset month filter to Alle maanden
      await tester.tap(find.byKey(const Key('history-month-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alle maanden').last);
      await tester.pumpAndSettle();

      // Filter by Payer: Bram Bakker
      await tester.tap(find.byKey(const Key('history-payer-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bram Bakker').last);
      await tester.pumpAndSettle();

      expect(find.byKey(Key('receipt-tile-${rDecOld.id}')), findsOneWidget);
      expect(find.byKey(Key('receipt-tile-${rDecNew.id}')), findsNothing);
      expect(find.byKey(Key('receipt-tile-${rNov.id}')), findsNothing);

      // Reset payer filter and verify realtime update when a new receipt arrives
      await tester.tap(find.byKey(const Key('history-payer-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alle betalers').last);
      await tester.pumpAndSettle();

      final rLatest = await repo.createReceipt(
        CreateReceiptInput(
          date: DateTime(2026, 12, 6),
          payerId: clara.id,
          participantIds: [anna.id, bram.id, clara.id],
          totalCents: 900,
          note: 'Realtime bonnetje',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(Key('receipt-tile-${rLatest.id}')), findsOneWidget);
      final latestY =
          tester.getTopLeft(find.byKey(Key('receipt-tile-${rLatest.id}'))).dy;
      final updatedDecNewY =
          tester.getTopLeft(find.byKey(Key('receipt-tile-${rDecNew.id}'))).dy;
      expect(latestY, lessThan(updatedDecNewY));
    },
  );

  testWidgets(
    'member can view full receipt detail (including personal extras, photo, audit info), edit an open receipt, and observe updated Lunch Balances',
    (tester) async {
      final seeded = Receipt(
        id: 'r1',
        date: DateTime(2026, 12, 3),
        payerId: anna.id,
        totalCents: 1650,
        fruitCents: 450,
        fruitStatus: ReceiptFruitStatus.open,
        note: 'Broodjes en appels',
        source: ReceiptSource.manual,
        photoUrl: 'https://example.test/receipt-photo.jpg',
        createdBy: bram.id,
        updatedBy: bram.id,
        participants: [
          ReceiptParticipant(
            id: 'r1_p0',
            receiptId: 'r1',
            memberId: anna.id,
            personalExtraCents: 200,
            shareCents: 700,
          ),
          ReceiptParticipant(
            id: 'r1_p1',
            receiptId: 'r1',
            memberId: bram.id,
            personalExtraCents: 0,
            shareCents: 500,
          ),
        ],
      );

      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara],
        initialSession: clara, // Clara is neither admin, nor payer, nor creator
        initialReceipts: [seeded],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open History and verify compact row continues displaying Lunch and Fruit amounts
      await tester.tap(find.text('Geschiedenis'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('receipt-tile-r1')),
          matching: find.text('Lunch € 12,00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('receipt-tile-r1')),
          matching: find.text('Fruit € 4,50'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('receipt-tile-r1')));
      await tester.pumpAndSettle();

      // Verify full breakdown on Receipt Detail screen with Totaalbedrag above Lunchtotaal and Fruittotaal
      expect(find.text('03-12-2026'), findsOneWidget);
      expect(find.text('Anna Admin'), findsWidgets);
      expect(find.byKey(const Key('receipt-detail-total')), findsOneWidget);
      expect(find.byKey(const Key('receipt-detail-lunch')), findsOneWidget);
      expect(find.byKey(const Key('receipt-detail-fruit')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('receipt-detail-total')),
          matching: find.text('Totaalbedrag'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('receipt-detail-total')),
          matching: find.text('€ 16,50'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('receipt-detail-lunch')),
          matching: find.text('€ 12,00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('receipt-detail-fruit')),
          matching: find.text('€ 4,50'),
        ),
        findsOneWidget,
      );
      final totalY =
          tester.getTopLeft(find.byKey(const Key('receipt-detail-total'))).dy;
      final lunchY =
          tester.getTopLeft(find.byKey(const Key('receipt-detail-lunch'))).dy;
      final fruitY =
          tester.getTopLeft(find.byKey(const Key('receipt-detail-fruit'))).dy;
      expect(totalY, lessThan(lunchY));
      expect(lunchY, lessThan(fruitY));

      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Broodjes en appels'), findsOneWidget);
      expect(find.text('€ 7,00'), findsOneWidget);
      expect(find.text('€ 5,00'), findsOneWidget);
      expect(find.textContaining('€ 2,00'), findsOneWidget);
      expect(find.byKey(const Key('receipt-detail-photo')), findsOneWidget);
      expect(find.byKey(const Key('receipt-created-by')), findsOneWidget);
      expect(find.byKey(const Key('receipt-updated-by')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('receipt-created-by')),
          matching: find.textContaining('Bram Bakker'),
          matchRoot: true,
        ),
        findsOneWidget,
      );

      // Clara edits the open receipt
      await tester.ensureVisible(find.byKey(const Key('receipt-edit-button')));
      await tester.tap(find.byKey(const Key('receipt-edit-button')));
      await tester.pumpAndSettle();

      expect(find.text('Bonnetje bewerken'), findsOneWidget);

      // Edit mode pre-fills Totaalbedrag with totalCents (16,50) and Fruitbedrag with fruitCents (4,50)
      final totalField = tester.widget<TextField>(
        find.byKey(const Key('receipt-total-input')),
      );
      final fruitField = tester.widget<TextField>(
        find.byKey(const Key('receipt-fruit-input')),
      );
      expect(totalField.controller?.text, '16,50');
      expect(fruitField.controller?.text, '4,50');

      // Change Receipt Total to € 14,50 (with € 4,50 fruit -> derived Lunch Total € 10,00)
      await tester.enterText(
        find.byKey(const Key('receipt-total-input')),
        '14,50',
      );
      await tester.enterText(
        find.byKey(const Key('receipt-note-input')),
        'Gecorrigeerde lunch',
      );

      // Save changes
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      // Back on Detail screen with updated values & audit info:
      // created_by preserved (Bram Bakker), updated_by now Clara Copier
      expect(
        find.descendant(
          of: find.byKey(const Key('receipt-detail-total')),
          matching: find.text('€ 14,50'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('receipt-detail-lunch')),
          matching: find.text('€ 10,00'),
        ),
        findsOneWidget,
      );
      expect(find.text('Gecorrigeerde lunch'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('receipt-created-by')),
          matching: find.textContaining('Bram Bakker'),
          matchRoot: true,
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('receipt-updated-by')),
          matching: find.textContaining('Clara Copier'),
          matchRoot: true,
        ),
        findsOneWidget,
      );

      // Navigate back to Dashboard and verify recalculated Lunch Balances:
      // Anna paid €10,00, Anna personal extra €2,00 -> shared pool €8,00 / 2 = €4,00 each
      // Anna share = €6,00 -> net +€4,00; Bram share = €4,00 -> net -€4,00; Clara €0,00
      await tester.tap(find.byTooltip('Terug'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dashboard'));
      await tester.pumpAndSettle();

      expect(find.text('-€ 4,00'), findsOneWidget);
      expect(find.text('€ 4,00'), findsOneWidget);
      expect(find.text('€ 0,00'), findsOneWidget);
    },
  );

  testWidgets(
    'member can delete an open receipt and Lunch Balances recalculate back to zero',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara],
        initialSession: bram,
      );

      final receipt = await repo.createReceipt(
        CreateReceiptInput(
          date: DateTime(2026, 12, 3),
          payerId: anna.id,
          participantIds: [anna.id, bram.id],
          totalCents: 1000,
          note: 'Te verwijderen bon',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Go to History -> Detail
      await tester.tap(find.text('Geschiedenis'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('receipt-tile-${receipt.id}')));
      await tester.pumpAndSettle();

      // Tap delete and confirm
      await tester.ensureVisible(find.byKey(const Key('receipt-delete-button')));
      await tester.tap(find.byKey(const Key('receipt-delete-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-delete-receipt')));
      await tester.pumpAndSettle();

      // Back on History with empty state
      expect(find.text('Nog geen bonnetjes vastgelegd.'), findsOneWidget);
      expect(repo.receipts, isEmpty);

      // Dashboard balances are back to € 0,00 for all 3 members
      await tester.tap(find.text('Dashboard'));
      await tester.pumpAndSettle();
      expect(find.text('€ 0,00'), findsNWidgets(3));
    },
  );

  testWidgets(
    'reimbursed receipt is locked for regular member with Dutch explanation and hides edit/delete actions',
    (tester) async {
      final reimbursedReceipt = Receipt(
        id: 'r_reimb',
        date: DateTime(2026, 12, 1),
        payerId: bram.id,
        totalCents: 1600,
        fruitCents: 600,
        fruitStatus: ReceiptFruitStatus.reimbursed,
        note: 'Al vergoede fruitbon',
        source: ReceiptSource.manual,
        createdBy: bram.id,
        updatedBy: anna.id,
        participants: [
          ReceiptParticipant(
            id: 'r_reimb_p0',
            receiptId: 'r_reimb',
            memberId: anna.id,
            personalExtraCents: 0,
            shareCents: 500,
          ),
          ReceiptParticipant(
            id: 'r_reimb_p1',
            receiptId: 'r_reimb',
            memberId: bram.id,
            personalExtraCents: 0,
            shareCents: 500,
          ),
        ],
      );

      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara],
        initialSession: bram, // regular Member (even though Bram created & paid it!)
        initialReceipts: [reimbursedReceipt],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Geschiedenis'));
      await tester.pumpAndSettle();

      // History card shows Vergoed badge
      expect(find.text('Vergoed'), findsOneWidget);

      // Open receipt detail
      await tester.tap(find.byKey(const Key('receipt-tile-r_reimb')));
      await tester.pumpAndSettle();

      // Locked explanation banner visible, edit & delete buttons hidden
      expect(find.byKey(const Key('receipt-locked-banner')), findsOneWidget);
      expect(find.textContaining('vergrendeld'), findsOneWidget);
      expect(find.textContaining('beheerder'), findsOneWidget);
      expect(find.byKey(const Key('receipt-edit-button')), findsNothing);
      expect(find.byKey(const Key('receipt-delete-button')), findsNothing);
    },
  );

  testWidgets(
    'admin can edit and delete a reimbursed receipt and change its fruit status',
    (tester) async {
      final reimbursedReceipt = Receipt(
        id: 'r_reimb_admin',
        date: DateTime(2026, 12, 1),
        payerId: bram.id,
        totalCents: 1600,
        fruitCents: 600,
        fruitStatus: ReceiptFruitStatus.reimbursed,
        note: 'Al vergoede fruitbon',
        source: ReceiptSource.manual,
        createdBy: bram.id,
        updatedBy: anna.id,
        participants: [
          ReceiptParticipant(
            id: 'r_reimb_admin_p0',
            receiptId: 'r_reimb_admin',
            memberId: anna.id,
            personalExtraCents: 0,
            shareCents: 500,
          ),
          ReceiptParticipant(
            id: 'r_reimb_admin_p1',
            receiptId: 'r_reimb_admin',
            memberId: bram.id,
            personalExtraCents: 0,
            shareCents: 500,
          ),
        ],
      );

      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara],
        initialSession: anna, // Admin
        initialReceipts: [reimbursedReceipt],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Geschiedenis'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-tile-r_reimb_admin')));
      await tester.pumpAndSettle();

      // Admin sees override notice and edit/delete buttons (no locked banner)
      expect(find.byKey(const Key('receipt-locked-banner')), findsNothing);
      expect(
        find.byKey(const Key('receipt-admin-override-banner')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('receipt-edit-button')), findsOneWidget);
      expect(find.byKey(const Key('receipt-delete-button')), findsOneWidget);

      // Admin edits the reimbursed receipt: changes Receipt Total to € 18,00 (with € 6,00 fruit -> € 12,00 lunch) and sets fruit status back to Open
      await tester.ensureVisible(find.byKey(const Key('receipt-edit-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-edit-button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('receipt-total-input')),
        '18,00',
      );
      await tester.ensureVisible(
        find.byKey(const Key('receipt-fruit-status-dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-fruit-status-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      // Detail screen shows updated € 18,00 total, € 12,00 lunch, and Open status
      expect(
        find.descendant(
          of: find.byKey(const Key('receipt-detail-total')),
          matching: find.text('€ 18,00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('receipt-detail-lunch')),
          matching: find.text('€ 12,00'),
        ),
        findsOneWidget,
      );
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Bonnetje bijgewerkt.'), findsOneWidget);

      // Wait for SnackBar to dismiss so bottom actions are unobstructed
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Admin can also delete the receipt
      await tester.ensureVisible(find.byKey(const Key('receipt-delete-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-delete-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-delete-receipt')));
      await tester.pumpAndSettle();

      expect(repo.receipts, isEmpty);
      expect(find.text('Nog geen bonnetjes vastgelegd.'), findsOneWidget);
    },
  );

  testWidgets(
    'receipt detail screen displays saved receipt items with quantity, category, assignee, and amount',
    (tester) async {
      final seeded = Receipt(
        id: 'r_items',
        date: DateTime(2026, 12, 4),
        payerId: anna.id,
        totalCents: 1300,
        fruitCents: 350,
        fruitStatus: ReceiptFruitStatus.open,
        note: 'Met artikelen',
        source: ReceiptSource.manual,
        createdBy: anna.id,
        updatedBy: anna.id,
        participants: [
          ReceiptParticipant(
            id: 'r_items_p0',
            receiptId: 'r_items',
            memberId: anna.id,
            personalExtraCents: 0,
            shareCents: 475,
          ),
          ReceiptParticipant(
            id: 'r_items_p1',
            receiptId: 'r_items',
            memberId: bram.id,
            personalExtraCents: 0,
            shareCents: 475,
          ),
        ],
        items: [
          ReceiptItem(
            id: 'i1',
            receiptId: 'r_items',
            name: 'Volkoren brood',
            amountCents: 400,
            quantity: 2,
            category: ReceiptItemCategory.lunch,
          ),
          ReceiptItem(
            id: 'i2',
            receiptId: 'r_items',
            name: 'Sushi box',
            amountCents: 550,
            quantity: 1,
            category: ReceiptItemCategory.lunch,
            assignedToId: bram.id,
          ),
          ReceiptItem(
            id: 'i3',
            receiptId: 'r_items',
            name: 'Mandarijnen',
            amountCents: 350,
            quantity: 1,
            category: ReceiptItemCategory.fruit,
          ),
        ],
      );

      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara],
        initialSession: clara,
        initialReceipts: [seeded],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Geschiedenis'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-tile-r_items')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('receipt-detail-items')), findsOneWidget);
      expect(find.text('Artikelen (3)'), findsOneWidget);
      expect(find.text('2× Volkoren brood'), findsOneWidget);
      expect(find.text('Lunch'), findsOneWidget);
      expect(find.text('€ 4,00'), findsOneWidget);
      expect(find.text('Sushi box'), findsOneWidget);
      expect(find.text('Lunch • Voor Bram Bakker'), findsOneWidget);
      expect(find.text('€ 5,50'), findsOneWidget);
      expect(find.text('Mandarijnen'), findsOneWidget);
      expect(find.text('Fruit'), findsOneWidget);
      expect(find.text('€ 3,50'), findsWidgets);
    },
  );
}
