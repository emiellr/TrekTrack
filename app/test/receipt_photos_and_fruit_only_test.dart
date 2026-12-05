import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trektrack/app.dart';
import 'package:trektrack/data/receipt_photo_picker.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/domain/receipt.dart';
import 'package:trektrack/state/providers.dart';

import 'fakes/in_memory_trektrack_repository.dart';

// Minimal valid 1x1 transparent PNG.
final Uint8List _validPngBytes = Uint8List.fromList([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89, 0x00, 0x00, 0x00,
  0x0a, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0d, 0x0a, 0x2d, 0xb4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82,
]);

class _FakeReceiptPhotoPicker implements ReceiptPhotoPicker {
  _FakeReceiptPhotoPicker(this._queue);

  final List<ReceiptPhoto?> _queue;
  int calls = 0;

  @override
  Future<ReceiptPhoto?> pickPhoto({bool preferCamera = false}) async {
    calls++;
    if (_queue.isEmpty) return null;
    return _queue.removeAt(0);
  }
}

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

  testWidgets(
    'member can attach, preview, replace, remove, and submit a receipt photo',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        initialSession: bram,
      );
      final picker = _FakeReceiptPhotoPicker([
        ReceiptPhoto(
          filename: 'bon-eerste.png',
          bytes: _validPngBytes,
          mimeType: 'image/png',
        ),
        ReceiptPhoto(
          filename: 'bon-tweede.png',
          bytes: _validPngBytes,
          mimeType: 'image/png',
        ),
        ReceiptPhoto(
          filename: 'bon-definitief.png',
          bytes: _validPngBytes,
          mimeType: 'image/png',
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trekTrackRepositoryProvider.overrideWithValue(repo),
            receiptPhotoPickerProvider.overrideWithValue(picker),
          ],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('new-receipt-button')));
      await tester.pumpAndSettle();

      // Initially no photo preview
      expect(find.byKey(const Key('receipt-photo-preview')), findsNothing);

      // Attach first photo
      await tester.ensureVisible(find.byKey(const Key('receipt-photo-pick')));
      await tester.tap(find.byKey(const Key('receipt-photo-pick')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('receipt-photo-preview')), findsOneWidget);
      expect(find.text('bon-eerste.png'), findsOneWidget);

      // Replace photo
      await tester.ensureVisible(find.byKey(const Key('receipt-photo-replace')));
      await tester.tap(find.byKey(const Key('receipt-photo-replace')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('receipt-photo-preview')), findsOneWidget);
      expect(find.text('bon-tweede.png'), findsOneWidget);

      // Remove photo
      await tester.ensureVisible(find.byKey(const Key('receipt-photo-remove')));
      await tester.tap(find.byKey(const Key('receipt-photo-remove')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('receipt-photo-preview')), findsNothing);
      expect(find.text('bon-tweede.png'), findsNothing);

      // Attach final photo and submit receipt
      await tester.ensureVisible(find.byKey(const Key('receipt-photo-pick')));
      await tester.tap(find.byKey(const Key('receipt-photo-pick')));
      await tester.pumpAndSettle();
      expect(find.text('bon-definitief.png'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('receipt-total-input')), '14,50');
      await tester.enterText(find.byKey(const Key('receipt-fruit-input')), '4,50');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('participant-chip-m1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('participant-chip-m1')));
      await tester.tap(find.byKey(const Key('participant-chip-m2')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(repo.receipts, hasLength(1));
      expect(repo.receipts.first.totalCents, 1450);
      expect(repo.receipts.first.fruitCents, 450);
      expect(repo.receipts.first.lunchCents, 1000);
      expect(repo.receipts.first.participants, hasLength(2));
      expect(repo.receipts.first.photo, 'bon-definitief.png');
      expect(repo.receipts.first.photoUrl, isNotEmpty);
      expect(repo.photoFor(repo.receipts.first.id)?.bytes, _validPngBytes);
    },
  );

  testWidgets(
    'shows non-blocking Dutch reminder when Fruit Total > €0 without a photo and still allows submission',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        initialSession: bram,
      );
      final picker = _FakeReceiptPhotoPicker([
        ReceiptPhoto(
          filename: 'fruit-bon.png',
          bytes: _validPngBytes,
          mimeType: 'image/png',
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trekTrackRepositoryProvider.overrideWithValue(repo),
            receiptPhotoPickerProvider.overrideWithValue(picker),
          ],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('new-receipt-button')));
      await tester.pumpAndSettle();

      // No reminder before entering a Fruit Total
      expect(find.byKey(const Key('fruit-photo-reminder')), findsNothing);

      // Entering Fruit Total > €0 without a photo shows non-blocking Dutch reminder
      await tester.enterText(find.byKey(const Key('receipt-fruit-input')), '5,50');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fruit-photo-reminder')), findsOneWidget);
      expect(find.textContaining('foto'), findsWidgets);

      // Tapping the reminder's quick action attaches a photo and hides the reminder
      await tester.ensureVisible(find.byKey(const Key('reminder-add-photo-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reminder-add-photo-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fruit-photo-reminder')), findsNothing);
      expect(find.text('fruit-bon.png'), findsOneWidget);

      // Removing the photo brings the reminder back
      await tester.ensureVisible(find.byKey(const Key('receipt-photo-remove')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-photo-remove')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fruit-photo-reminder')), findsOneWidget);

      // Submitting without a photo is NOT blocked
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(find.text('Lunchbalans'), findsOneWidget);
      expect(repo.receipts, hasLength(1));
      expect(repo.receipts.first.totalCents, 550);
      expect(repo.receipts.first.fruitCents, 550);
      expect(repo.receipts.first.lunchCents, 0);
      expect(repo.receipts.first.participants, isEmpty);
      expect(repo.receipts.first.photo, isEmpty);
    },
  );

  testWidgets(
    'fruit-only receipt rejects explicit €0,00 total with positive fruit, and succeeds with equal Totaalbedrag & Fruitbedrag without affecting Lunch Balances',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [
          anna.copyWith(balanceCents: 250),
          bram.copyWith(balanceCents: -250),
        ],
        initialSession: anna,
      );
      final picker = _FakeReceiptPhotoPicker([
        ReceiptPhoto(
          filename: 'kantoorfruit.png',
          bytes: _validPngBytes,
          mimeType: 'image/png',
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trekTrackRepositoryProvider.overrideWithValue(repo),
            receiptPhotoPickerProvider.overrideWithValue(picker),
          ],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('new-receipt-button')));
      await tester.pumpAndSettle();

      // Explicit €0,00 Totaalbedrag with €8,50 Fruitbedrag must be rejected (Fruit > Total)
      await tester.enterText(find.byKey(const Key('receipt-total-input')), '0,00');
      await tester.enterText(find.byKey(const Key('receipt-fruit-input')), '8,50');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fruit-only-participants-hint')), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('receipt-error')), findsOneWidget);
      expect(repo.receipts, isEmpty);

      // Mode 1: Enter €8,50 Totaalbedrag and €8,50 Fruitbedrag -> derived €0,00 lunch, zero participants needed
      await tester.ensureVisible(find.byKey(const Key('receipt-total-input')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('receipt-total-input')), '8,50');
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('derived-lunch-summary')),
          matching: find.text('Lunchbedrag: € 0,00 (totaal € 8,50 − fruit € 8,50)'),
        ),
        findsOneWidget,
      );

      // Clear hint that participants are optional for fruit-only receipts
      expect(find.byKey(const Key('fruit-only-participants-hint')), findsOneWidget);

      // Attach a photo and submit with 0 participants
      await tester.ensureVisible(find.byKey(const Key('receipt-photo-pick')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-photo-pick')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      // Back on Dashboard with unchanged Lunch Balances (€ 2,50 and -€ 2,50)
      expect(find.text('Lunchbalans'), findsOneWidget);
      expect(find.text('€ 2,50'), findsOneWidget);
      expect(find.text('-€ 2,50'), findsOneWidget);

      // Receipt persisted as fruit-only with totalCents == fruitCents == 850, zero participants and attached photo
      expect(repo.receipts, hasLength(1));
      expect(repo.receipts.first.totalCents, 850);
      expect(repo.receipts.first.lunchCents, 0);
      expect(repo.receipts.first.fruitCents, 850);
      expect(repo.receipts.first.participants, isEmpty);
      expect(repo.receipts.first.photo, 'kantoorfruit.png');
    },
  );

  testWidgets(
    'member can submit a fruit-only receipt by leaving Totaalbedrag blank and entering only Fruitbedrag',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [
          anna.copyWith(balanceCents: 250),
          bram.copyWith(balanceCents: -250),
        ],
        initialSession: anna,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trekTrackRepositoryProvider.overrideWithValue(repo),
          ],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('new-receipt-button')));
      await tester.pumpAndSettle();

      // Leave Totaalbedrag blank and enter €8,50 in Fruitbedrag
      await tester.enterText(find.byKey(const Key('receipt-fruit-input')), '8,50');
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('derived-lunch-summary')),
          matching: find.text('Lunchbedrag: € 0,00 (totaal € 8,50 − fruit € 8,50)'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('fruit-only-participants-hint')), findsOneWidget);
      expect(find.byKey(const Key('shared-pool-summary')), findsNothing);

      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      // Back on Dashboard with unchanged Lunch Balances
      expect(find.text('Lunchbalans'), findsOneWidget);
      expect(find.text('€ 2,50'), findsOneWidget);
      expect(find.text('-€ 2,50'), findsOneWidget);

      // Normalized to totalCents = 850, fruitCents = 850, derived lunchCents = 0
      expect(repo.receipts, hasLength(1));
      expect(repo.receipts.first.totalCents, 850);
      expect(repo.receipts.first.fruitCents, 850);
      expect(repo.receipts.first.lunchCents, 0);
      expect(repo.receipts.first.participants, isEmpty);
    },
  );

  testWidgets(
    'editing a photo-bearing receipt previews the existing photo and supports removing it',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        initialSession: anna,
        initialReceipts: [
          Receipt(
            id: 'r_photo_edit',
            date: DateTime(2026, 12, 4),
            payerId: anna.id,
            totalCents: 450,
            fruitCents: 450,
            fruitStatus: ReceiptFruitStatus.open,
            photo: 'existing-bon.png',
            photoUrl: '/api/files/receipts/r_photo_edit/existing-bon.png',
            note: 'Appels',
            source: ReceiptSource.manual,
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trekTrackRepositoryProvider.overrideWithValue(repo),
          ],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Navigate to Geschiedenis -> open receipt -> open edit screen
      await tester.tap(find.text('Geschiedenis'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-tile-r_photo_edit')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('receipt-edit-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-edit-button')));
      await tester.pumpAndSettle();

      // Fruit-only edit mode pre-fills both Totaalbedrag and Fruitbedrag with 4,50
      final totalField = tester.widget<TextField>(
        find.byKey(const Key('receipt-total-input')),
      );
      final fruitField = tester.widget<TextField>(
        find.byKey(const Key('receipt-fruit-input')),
      );
      expect(totalField.controller?.text, '4,50');
      expect(fruitField.controller?.text, '4,50');
      expect(find.byKey(const Key('fruit-only-participants-hint')), findsOneWidget);
      expect(find.textContaining('Deelnemers'), findsNothing);
      expect(find.text('Iedereen'), findsNothing);
      expect(find.text('Niemand'), findsNothing);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.byKey(const Key('shared-pool-summary')), findsNothing);

      // Existing photo preview and filename are displayed; fruit reminder is hidden
      expect(find.byKey(const Key('receipt-photo-preview')), findsOneWidget);
      expect(find.text('existing-bon.png'), findsOneWidget);
      expect(find.byKey(const Key('fruit-photo-reminder')), findsNothing);

      // Remove existing photo
      await tester.ensureVisible(find.byKey(const Key('receipt-photo-remove')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-photo-remove')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('receipt-photo-preview')), findsNothing);
      expect(find.byKey(const Key('receipt-photo-pick')), findsOneWidget);
      expect(find.byKey(const Key('fruit-photo-reminder')), findsOneWidget);

      // Save changes and verify deleteReceiptPhoto cleared the stored photo
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(repo.receipts.first.hasPhoto, isFalse);
      expect(repo.receipts.first.photo, isEmpty);
      expect(repo.receipts.first.photoUrl, isEmpty);
    },
  );

  testWidgets(
    'hides participant header, bulk buttons, chips, and split preview when fruit-only (including Dashboard pre-fill) and restores them when derived lunch > 0',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [
          anna.copyWith(balanceCents: 250),
          bram.copyWith(balanceCents: -250),
        ],
        initialSession: anna,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trekTrackRepositoryProvider.overrideWithValue(repo),
          ],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Pre-select Anna and Bram on Dashboard and navigate via "Bonnetje invullen"
      await tester.tap(find.byKey(const Key('member-tile-m1')));
      await tester.tap(find.byKey(const Key('member-tile-m2')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bonnetje invullen'));
      await tester.pumpAndSettle();

      // Initially pre-filled participants and split preview are visible
      expect(find.text('Deelnemers (2)'), findsOneWidget);
      expect(find.text('Iedereen'), findsOneWidget);
      expect(find.text('Niemand'), findsOneWidget);
      expect(find.byKey(const Key('participant-chip-m1')), findsOneWidget);
      expect(find.byKey(const Key('participant-chip-m2')), findsOneWidget);
      expect(find.byKey(const Key('shared-pool-summary')), findsOneWidget);
      expect(find.byKey(const Key('fruit-only-participants-hint')), findsNothing);

      // Mode 2 fruit-only (blank Totaalbedrag + €8,50 Fruitbedrag) hides all participant controls
      await tester.enterText(find.byKey(const Key('receipt-fruit-input')), '8,50');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fruit-only-participants-hint')), findsOneWidget);
      expect(find.textContaining('Deelnemers'), findsNothing);
      expect(find.text('Iedereen'), findsNothing);
      expect(find.text('Niemand'), findsNothing);
      expect(find.byKey(const Key('participant-chip-m1')), findsNothing);
      expect(find.byKey(const Key('participant-chip-m2')), findsNothing);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.byKey(const Key('shared-pool-summary')), findsNothing);

      // Mode 1 fruit-only (€8,50 Totaalbedrag + €8,50 Fruitbedrag) keeps participant controls hidden
      await tester.enterText(find.byKey(const Key('receipt-total-input')), '8,50');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fruit-only-participants-hint')), findsOneWidget);
      expect(find.textContaining('Deelnemers'), findsNothing);
      expect(find.text('Iedereen'), findsNothing);
      expect(find.text('Niemand'), findsNothing);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.byKey(const Key('shared-pool-summary')), findsNothing);

      // Raising Totaalbedrag to €12,50 (derived lunch €4,00 > 0) restores participant controls & split preview
      await tester.enterText(find.byKey(const Key('receipt-total-input')), '12,50');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fruit-only-participants-hint')), findsNothing);
      expect(find.text('Deelnemers (2)'), findsOneWidget);
      expect(find.text('Iedereen'), findsOneWidget);
      expect(find.text('Niemand'), findsOneWidget);
      expect(find.byKey(const Key('participant-chip-m1')), findsOneWidget);
      expect(find.byKey(const Key('participant-chip-m2')), findsOneWidget);
      expect(find.byKey(const Key('shared-pool-summary')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('participant-share-m1')),
          matching: find.text('€ 2,00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('participant-share-m2')),
          matching: find.text('€ 2,00'),
        ),
        findsOneWidget,
      );

      // Switching back to fruit-only (€8,50 total / €8,50 fruit) hides them again and saves 0 participants
      await tester.enterText(find.byKey(const Key('receipt-total-input')), '8,50');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fruit-only-participants-hint')), findsOneWidget);
      expect(find.textContaining('Deelnemers'), findsNothing);
      expect(find.byType(FilterChip), findsNothing);

      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(repo.receipts, hasLength(1));
      expect(repo.receipts.first.totalCents, 850);
      expect(repo.receipts.first.fruitCents, 850);
      expect(repo.receipts.first.lunchCents, 0);
      expect(repo.receipts.first.participants, isEmpty);
    },
  );
}
