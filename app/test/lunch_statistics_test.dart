import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trektrack/app.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/domain/receipt.dart';
import 'package:trektrack/domain/settlement.dart';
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
  final oud = Member(
    id: 'm4',
    name: 'Oud Collega',
    email: 'oud@example.com',
    role: MemberRole.member,
    archived: true,
    balanceCents: 0,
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
    'dashboard renders compact lunch statistics empty state for active members and hides archived members',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, oud],
        initialSession: anna,
      );

      await pumpApp(tester, repo);

      final card = find.byKey(const Key('lunch-statistics-card'));
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('Lunchstatistieken')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('—')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('Nog geen lunches')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('lunch-stats-member-m1')),
          matching: find.text('Anna Admin · 0×'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('lunch-stats-member-m2')),
          matching: find.text('Bram Bakker · 0×'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('lunch-stats-member-m4')), findsNothing);
    },
  );

  testWidgets(
    'compact lunch statistics update when new lunch receipts are added and exclude fruit-only receipts and settlements',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara],
        initialSession: anna,
      );

      await pumpApp(tester, repo);

      // Add lunch Receipt 1 via the UI: Anna pays €21,00 total incl. €6,00 fruit (= €15,00 derived lunch) for Anna, Bram, Clara
      await tester.tap(find.byKey(const Key('new-receipt-button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('participant-chip-m1')));
      await tester.tap(find.byKey(const Key('participant-chip-m2')));
      await tester.tap(find.byKey(const Key('participant-chip-m3')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('receipt-total-input')),
        '21,00',
      );
      await tester.enterText(
        find.byKey(const Key('receipt-fruit-input')),
        '6,00',
      );
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      // Back on Dashboard: 1 lunch, avg = 1500 / 3 = € 5,00 p.p. (fruit excluded), Anna paid 1×
      final card = find.byKey(const Key('lunch-statistics-card'));
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('€ 5,00 p.p.')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('1 lunch')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('lunch-stats-member-m1')),
          matching: find.text('Anna Admin · 1×'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('lunch-stats-member-m2')),
          matching: find.text('Bram Bakker · 0×'),
        ),
        findsOneWidget,
      );

      // Add a fruit-only Receipt (Bram pays €14,50 total, €14,50 fruit -> €0 lunch) -> must NOT change stats
      await repo.createReceipt(
        CreateReceiptInput(
          date: DateTime(2026, 12, 2),
          payerId: bram.id,
          participantIds: const [],
          totalCents: 1450,
          fruitCents: 1450,
        ),
      );
      // Add a Settlement (+€25,00 for Bram) -> must NOT change stats
      await repo.createSettlement(
        CreateSettlementInput(
          memberId: bram.id,
          amountCents: 2500,
          date: DateTime(2026, 12, 2),
          note: 'Startsaldo',
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: card, matching: find.text('€ 5,00 p.p.')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('1 lunch')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('lunch-stats-member-m2')),
          matching: find.text('Bram Bakker · 0×'),
        ),
        findsOneWidget,
      );

      // Add Lunch Receipt 2: Clara pays €12,00 for Bram (€2,00 extra) & Clara ->
      // Total lunch: 1500 + 1200 = 2700, participations: 3 + 2 = 5 -> € 5,40 p.p.
      await repo.createReceipt(
        CreateReceiptInput(
          date: DateTime(2026, 12, 3),
          payerId: clara.id,
          participantIds: [bram.id, clara.id],
          personalExtrasByMemberId: {bram.id: 200},
          totalCents: 1200,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: card, matching: find.text('€ 5,40 p.p.')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('2 lunches')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('lunch-stats-member-m1')),
          matching: find.text('Anna Admin · 1×'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('lunch-stats-member-m3')),
          matching: find.text('Clara Copier · 1×'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('lunch-stats-member-m2')),
          matching: find.text('Bram Bakker · 0×'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'archiving a member hides them from active member stats while preserving overall average lunch cost',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara],
        initialSession: anna,
      );

      // Clara pays €10,00 for Anna and Clara (€5,00 p.p.)
      await repo.createReceipt(
        CreateReceiptInput(
          date: DateTime(2026, 12, 3),
          payerId: clara.id,
          participantIds: [anna.id, clara.id],
          totalCents: 1000,
        ),
      );
      // Archive Clara
      await repo.updateMember(clara.id, archived: true);

      await pumpApp(tester, repo);

      final card = find.byKey(const Key('lunch-statistics-card'));
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('€ 5,00 p.p.')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('1 lunch')),
        findsOneWidget,
      );
      // Archived Clara is hidden from active member stats chips, while Anna & Bram remain visible
      expect(find.byKey(const Key('lunch-stats-member-m3')), findsNothing);
      expect(find.byKey(const Key('lunch-stats-member-m1')), findsOneWidget);
      expect(find.byKey(const Key('lunch-stats-member-m2')), findsOneWidget);
    },
  );
}
