import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trektrack/app.dart';
import 'package:trektrack/domain/currency.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/domain/receipt.dart';
import 'package:trektrack/state/providers.dart';

import 'fakes/in_memory_trektrack_repository.dart';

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
  final clara = Member(
    id: 'm3',
    name: 'Clara Copier',
    email: 'clara@mett.nl',
    role: MemberRole.member,
    balanceCents: 0,
  );

  testWidgets(
    'member submits an equal-split receipt on behalf of another payer and observes updated sorted Lunch Balances',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara],
        initialSession: bram,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open the new receipt screen from Dashboard
      await tester.tap(find.byKey(const Key('new-receipt-button')));
      await tester.pumpAndSettle();

      expect(find.text('Nieuw bonnetje'), findsOneWidget);

      // Select Anna as Payer (on behalf of another Member while logged in as Bram)
      await tester.tap(find.byKey(const Key('receipt-payer-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anna Admin').last);
      await tester.pumpAndSettle();

      // Select all three active members as Participants
      await tester.tap(find.byKey(const Key('participant-chip-m1')));
      await tester.tap(find.byKey(const Key('participant-chip-m2')));
      await tester.tap(find.byKey(const Key('participant-chip-m3')));
      await tester.pumpAndSettle();

      // Enter €10,00 lunch (comma decimal) and €5.50 fruit (dot decimal) + note
      await tester.enterText(find.byKey(const Key('receipt-lunch-input')), '10,00');
      await tester.enterText(find.byKey(const Key('receipt-fruit-input')), '5.50');
      await tester.enterText(
        find.byKey(const Key('receipt-note-input')),
        'Albert Heijn lunch + fruit',
      );

      // Submit receipt
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      // Back on Dashboard with updated zero-sum Lunch Balances (fruit excluded):
      // m1 (Anna): +1000 - 334 = +666 (€ 6,66)
      // m2 (Bram):    0  - 333 = -333 (-€ 3,33)
      // m3 (Clara):   0  - 333 = -333 (-€ 3,33)
      expect(find.text('Lunchbalans'), findsOneWidget);
      expect(find.text('-€ 3,33'), findsNWidgets(2));
      expect(find.text('€ 6,66'), findsOneWidget);

      // Verify visual vertical ordering: Bram & Clara (most negative) appear above Anna
      final bramY = tester.getTopLeft(find.byKey(const Key('member-tile-m2'))).dy;
      final claraY = tester.getTopLeft(find.byKey(const Key('member-tile-m3'))).dy;
      final annaY = tester.getTopLeft(find.byKey(const Key('member-tile-m1'))).dy;
      expect(bramY, lessThan(claraY));
      expect(claraY, lessThan(annaY));

      // Verify recorded receipt details (including excluded fruit cents & note)
      expect(repo.receipts, hasLength(1));
      expect(repo.receipts.first.payerId, anna.id);
      expect(repo.receipts.first.lunchCents, 1000);
      expect(repo.receipts.first.fruitCents, 550);
      expect(repo.receipts.first.note, 'Albert Heijn lunch + fruit');
    },
  );

  testWidgets(
    'receipt form validates missing participants and invalid euro amounts without submitting',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara],
        initialSession: bram,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('new-receipt-button')));
      await tester.pumpAndSettle();

      // 1. Both totals blank / zero -> rejected
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('receipt-error')), findsOneWidget);
      expect(repo.receipts, isEmpty);

      // 2. Lunch Total > 0 with zero Participants -> rejected
      await tester.enterText(find.byKey(const Key('receipt-lunch-input')), '12,50');
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(
        find.text('Selecteer minimaal één deelnemer voor het lunchbedrag.'),
        findsOneWidget,
      );
      expect(repo.receipts, isEmpty);

      // 3. More than 2 decimal places -> rejected
      await tester.enterText(find.byKey(const Key('receipt-lunch-input')), '12,345');
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('receipt-error')), findsOneWidget);
      expect(repo.receipts, isEmpty);
    },
  );

  testWidgets(
    'dashboard updates and re-sorts automatically on consecutive realtime balance change events',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, clara],
        initialSession: anna,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Initially everyone is at € 0,00
      expect(find.text('€ 0,00'), findsNWidgets(3));

      // First external receipt arrives (Clara pays €15,00 for Anna, Bram, Clara -> -500, -500, +1000)
      await repo.createReceipt(
        CreateReceiptInput(
          date: DateTime(2026, 12, 3),
          payerId: clara.id,
          participantIds: [anna.id, bram.id, clara.id],
          lunchCents: 1500,
          fruitCents: 400,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('-€ 5,00'), findsNWidgets(2));
      expect(find.text('€ 10,00'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const Key('member-tile-m1'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('member-tile-m3'))).dy),
      );

      // Second external receipt arrives (Anna pays €12,00 for Anna and Bram -> Anna +100, Bram -1100, Clara +1000)
      await repo.createReceipt(
        CreateReceiptInput(
          date: DateTime(2026, 12, 4),
          payerId: anna.id,
          participantIds: [anna.id, bram.id],
          lunchCents: 1200,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('-€ 11,00'), findsOneWidget);
      expect(find.text('€ 1,00'), findsOneWidget);
      expect(find.text('€ 10,00'), findsOneWidget);

      // Order must now be Bram (-€ 11,00) < Anna (€ 1,00) < Clara (€ 10,00)
      final bramY = tester.getTopLeft(find.byKey(const Key('member-tile-m2'))).dy;
      final annaY = tester.getTopLeft(find.byKey(const Key('member-tile-m1'))).dy;
      final claraY = tester.getTopLeft(find.byKey(const Key('member-tile-m3'))).dy;
      expect(bramY, lessThan(annaY));
      expect(annaY, lessThan(claraY));
    },
  );

  test('parseEuroToCents parses comma and dot euro amounts accurately to integer cents', () {
    expect(parseEuroToCents('0'), 0);
    expect(parseEuroToCents('10'), 1000);
    expect(parseEuroToCents('10,5'), 1050);
    expect(parseEuroToCents('12,50'), 1250);
    expect(parseEuroToCents('19.99'), 1999);
    expect(parseEuroToCents('€ 4,20'), 420);
    expect(parseEuroToCents(''), isNull);
    expect(parseEuroToCents('-5,00'), isNull);
    expect(parseEuroToCents('1,234'), isNull);
    expect(parseEuroToCents('abc'), isNull);
  });
}
