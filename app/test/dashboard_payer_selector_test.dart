import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trektrack/app.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/domain/payer_selection.dart';
import 'package:trektrack/domain/receipt.dart';
import 'package:trektrack/state/providers.dart';

import 'fakes/in_memory_trektrack_repository.dart';

void main() {
  final anna = Member(
    id: 'm1',
    name: 'Anna Admin',
    email: 'anna@example.com',
    role: MemberRole.admin,
    balanceCents: 450,
  );
  final bram = Member(
    id: 'm2',
    name: 'Bram Bakker',
    email: 'bram@example.com',
    role: MemberRole.member,
    balanceCents: -600,
  );
  final clara = Member(
    id: 'm3',
    name: 'Clara Copier',
    email: 'clara@example.com',
    role: MemberRole.member,
    balanceCents: 150,
  );

  Future<void> pumpApp(
    WidgetTester tester,
    InMemoryTrekTrackRepository repo,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
        child: const TrekTrackApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'toggling participants in "Wie gaat er mee?" updates the highlighted suggested payer',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara],
        initialSession: anna,
      );

      await pumpApp(tester, repo);

      // Section header is visible and no payer is suggested while none are selected
      expect(find.text('Wie gaat er mee?'), findsOneWidget);
      expect(find.byKey(const Key('suggested-payer-card')), findsNothing);

      // Select Anna (+€ 4,50) -> Anna is highlighted as suggested payer
      await tester.tap(find.byKey(const Key('member-tile-m1')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('suggested-payer-card')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('suggested-payer-card')),
          matching: find.text('Anna Admin'),
        ),
        findsOneWidget,
      );

      // Also select Clara (+€ 1,50) -> Clara has lower balance and becomes suggested payer
      await tester.tap(find.byKey(const Key('member-tile-m3')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('suggested-payer-card')),
          matching: find.text('Clara Copier'),
        ),
        findsOneWidget,
      );

      // Also select Bram (-€ 6,00) -> Bram has lowest balance and becomes suggested payer
      await tester.tap(find.byKey(const Key('member-tile-m2')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('suggested-payer-card')),
          matching: find.text('Bram Bakker'),
        ),
        findsOneWidget,
      );

      // Deselect Bram -> Clara becomes suggested payer again
      await tester.tap(find.byKey(const Key('member-tile-m2')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('suggested-payer-card')),
          matching: find.text('Clara Copier'),
        ),
        findsOneWidget,
      );

      // Deselect Clara -> Anna becomes suggested payer again
      await tester.ensureVisible(find.byKey(const Key('member-tile-m3')));
      await tester.tap(find.byKey(const Key('member-tile-m3')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('suggested-payer-card')),
          matching: find.text('Anna Admin'),
        ),
        findsOneWidget,
      );

      // Deselect Anna -> suggested payer card disappears while remaining on Dashboard
      await tester.ensureVisible(find.byKey(const Key('member-tile-m1')));
      await tester.tap(find.byKey(const Key('member-tile-m1')));
      await tester.pumpAndSettle();

      expect(find.text('Lunchbalans'), findsOneWidget);
      expect(find.byKey(const Key('suggested-payer-card')), findsNothing);
    },
  );

  testWidgets(
    'quick select-all and clear controls toggle all active members and update suggested payer',
    (tester) async {
      final archivedMember = Member(
        id: 'm4',
        name: 'Oud Collega',
        email: 'oud@example.com',
        role: MemberRole.member,
        archived: true,
        balanceCents: -9999,
      );
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara, archivedMember],
        initialSession: anna,
      );

      await pumpApp(tester, repo);

      // Tap "Iedereen" to select all active members
      await tester.tap(find.byKey(const Key('select-all-members')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('suggested-payer-card')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('suggested-payer-card')),
          matching: find.text('Bram Bakker'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('suggested-payer-card')),
          matching: find.textContaining('3 deelnemers'),
        ),
        findsOneWidget,
      );

      // Tap "Niemand" to clear selection
      await tester.tap(find.byKey(const Key('clear-selected-members')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('suggested-payer-card')), findsNothing);
    },
  );

  testWidgets(
    'tie-breaking deterministically picks by lowest balanceCents, then name, then id, and reacts to realtime updates',
    (tester) async {
      final zoe = Member(
        id: 'id-a',
        name: 'Zoe',
        email: 'zoe@example.com',
        role: MemberRole.member,
        balanceCents: -200,
      );
      final daan = Member(
        id: 'id-z',
        name: 'Daan',
        email: 'daan@example.com',
        role: MemberRole.member,
        balanceCents: -200,
      );
      final repo = InMemoryTrekTrackRepository(
        members: [zoe, daan],
        initialSession: zoe,
      );

      await pumpApp(tester, repo);

      // Select both tied members -> "Daan" beats "Zoe" alphabetically even though Zoe has smaller id
      await tester.tap(find.byKey(const Key('select-all-members')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('suggested-payer-card')),
          matching: find.text('Daan'),
        ),
        findsOneWidget,
      );

      // Realtime receipt arrives where Daan pays €10,00 for Daan + Zoe -> Daan (+€ 3,00), Zoe (-€ 7,00)
      await repo.createReceipt(
        CreateReceiptInput(
          date: DateTime(2026, 12, 3),
          payerId: daan.id,
          participantIds: [daan.id, zoe.id],
          totalCents: 1000,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('suggested-payer-card')),
          matching: find.text('Zoe'),
        ),
        findsOneWidget,
      );
    },
  );

  test(
    'selectSuggestedPayer breaks exact balance and name ties deterministically by id',
    () {
      final duplicateLaterId = Member(
        id: 'member-2',
        name: 'Jan de Vries',
        email: 'jan2@example.com',
        role: MemberRole.member,
        balanceCents: -300,
      );
      final duplicateEarlierId = Member(
        id: 'member-1',
        name: 'Jan de Vries',
        email: 'jan1@example.com',
        role: MemberRole.member,
        balanceCents: -300,
      );

      final picked = selectSuggestedPayer(
        [duplicateLaterId, duplicateEarlierId],
        {'member-2', 'member-1'},
      );

      expect(picked?.id, 'member-1');
    },
  );

  testWidgets(
    'clicking "Bonnetje invullen" pre-fills the receipt form with selected participants and suggested payer',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara],
        initialSession: anna,
      );

      await pumpApp(tester, repo);

      // Select Anna (+€ 4,50) and Clara (+€ 1,50); leave Bram unselected
      await tester.tap(find.byKey(const Key('member-tile-m1')));
      await tester.tap(find.byKey(const Key('member-tile-m3')));
      await tester.pumpAndSettle();

      // Clara has lower balance than Anna, so Clara is suggested payer
      expect(
        find.descendant(
          of: find.byKey(const Key('suggested-payer-card')),
          matching: find.text('Clara Copier'),
        ),
        findsOneWidget,
      );

      // Tap "Bonnetje invullen"
      await tester.tap(find.text('Bonnetje invullen'));
      await tester.pumpAndSettle();

      // Navigated to Nieuw bonnetje with Anna+Clara selected as Participants.
      // Clara's pre-filled Payer value is verified by the saved Receipt below.
      expect(find.text('Nieuw bonnetje'), findsOneWidget);
      expect(find.text('Deelnemers (2)'), findsOneWidget);
      expect(find.byKey(const Key('participant-share-m1')), findsOneWidget);
      expect(find.byKey(const Key('participant-share-m2')), findsNothing);
      expect(find.byKey(const Key('participant-share-m3')), findsOneWidget);

      // Submit € 10,00 directly with the pre-filled payer and participants
      await tester.enterText(
        find.byKey(const Key('receipt-total-input')),
        '10,00',
      );
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(repo.receipts, hasLength(1));
      expect(repo.receipts.first.payerId, clara.id);
      expect(
        repo.receipts.first.participants.map((p) => p.memberId).toSet(),
        {anna.id, clara.id},
      );

      // Back on Dashboard with selection cleared after saving
      expect(find.text('Lunchbalans'), findsOneWidget);
      expect(find.byKey(const Key('suggested-payer-card')), findsNothing);
    },
  );

  testWidgets(
    'pre-filled receipt form still allows manual override of payer and participants before saving',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara],
        initialSession: anna,
      );

      await pumpApp(tester, repo);

      // Select Bram (-€ 6,00) and Clara (+€ 1,50) -> Bram is suggested payer
      await tester.tap(find.byKey(const Key('member-tile-m2')));
      await tester.tap(find.byKey(const Key('member-tile-m3')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bonnetje invullen'));
      await tester.pumpAndSettle();

      // Manually override Payer from Bram to Anna
      await tester.tap(find.byKey(const Key('receipt-payer-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anna Admin').last);
      await tester.pumpAndSettle();

      // Manually adjust Participants: add Anna, remove Clara
      await tester.tap(find.byKey(const Key('participant-chip-m1')));
      await tester.tap(find.byKey(const Key('participant-chip-m3')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('receipt-total-input')),
        '12,00',
      );
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(repo.receipts, hasLength(1));
      expect(repo.receipts.first.payerId, anna.id);
      expect(
        repo.receipts.first.participants.map((p) => p.memberId).toSet(),
        {anna.id, bram.id},
      );
    },
  );
}
