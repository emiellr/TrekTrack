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
    email: 'anna@mett.nl',
    role: MemberRole.admin,
    balanceCents: 0,
  );
  final bram = Member(
    id: 'm2',
    name: 'Bram Bakker',
    email: 'bram@mett.nl',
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

      await tester.enterText(find.byKey(const Key('receipt-lunch-input')), '10,00');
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
      expect(repo.receipts.first.fruitCents, 550);
      expect(repo.receipts.first.photo, isEmpty);
    },
  );

  testWidgets(
    'member can submit a fruit-only receipt with €0 lunch and zero participants without affecting Lunch Balances',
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

      // Enter €0,00 lunch and €8,50 fruit, zero participants selected
      await tester.enterText(find.byKey(const Key('receipt-lunch-input')), '0,00');
      await tester.enterText(find.byKey(const Key('receipt-fruit-input')), '8,50');
      await tester.pumpAndSettle();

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

      // Receipt persisted as fruit-only with zero participants and attached photo
      expect(repo.receipts, hasLength(1));
      expect(repo.receipts.first.lunchCents, 0);
      expect(repo.receipts.first.fruitCents, 850);
      expect(repo.receipts.first.participants, isEmpty);
      expect(repo.receipts.first.photo, 'kantoorfruit.png');
    },
  );
}
