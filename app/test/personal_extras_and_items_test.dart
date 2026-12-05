import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
    'shows live Shared Pool and deterministic per-Participant split preview with Personal Extras and saves zero-sum balances',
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

      await tester.tap(find.byKey(const Key('new-receipt-button')));
      await tester.pumpAndSettle();

      // Select all three participants and enter €15,00 total (no fruit)
      await tester.tap(find.byKey(const Key('participant-chip-m1')));
      await tester.tap(find.byKey(const Key('participant-chip-m2')));
      await tester.tap(find.byKey(const Key('participant-chip-m3')));
      await tester.enterText(find.byKey(const Key('receipt-total-input')), '15,00');
      await tester.pumpAndSettle();

      // Equal split live preview: Shared Pool € 15,00 -> € 5,00 each
      expect(
        find.descendant(
          of: find.byKey(const Key('shared-pool-summary')),
          matching: find.textContaining('€ 15,00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('participant-share-m1')),
          matching: find.text('€ 5,00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('participant-share-m2')),
          matching: find.text('€ 5,00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('participant-share-m3')),
          matching: find.text('€ 5,00'),
        ),
        findsOneWidget,
      );

      // Add Personal Extras: Bram € 3,00, Clara € 1,00
      // Shared Pool = 1500 - 400 = 1100 -> m1: 367, m2: 367 + 300 = 667, m3: 366 + 100 = 466
      await tester.ensureVisible(find.byKey(const Key('personal-extra-input-m2')));
      await tester.enterText(find.byKey(const Key('personal-extra-input-m2')), '3,00');
      await tester.ensureVisible(find.byKey(const Key('personal-extra-input-m3')));
      await tester.enterText(find.byKey(const Key('personal-extra-input-m3')), '1,00');
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('shared-pool-summary')),
          matching: find.textContaining('€ 11,00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('participant-share-m1')),
          matching: find.text('€ 3,67'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('participant-share-m2')),
          matching: find.text('€ 6,67'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('participant-share-m3')),
          matching: find.text('€ 4,66'),
        ),
        findsOneWidget,
      );

      // Submit receipt
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      // Back on Dashboard with updated zero-sum Lunch Balances:
      // Anna (Payer): +1500 - 367 = +1133 (€ 11,33)
      // Bram: -667 (-€ 6,67)
      // Clara: -466 (-€ 4,66)
      expect(find.text('Lunchbalans'), findsOneWidget);
      expect(find.text('-€ 6,67'), findsOneWidget);
      expect(find.text('-€ 4,66'), findsOneWidget);
      expect(find.text('€ 11,33'), findsOneWidget);

      expect(repo.receipts, hasLength(1));
      final participantsById = {
        for (final p in repo.receipts.first.participants) p.memberId: p,
      };
      expect(participantsById['m1']?.personalExtraCents, 0);
      expect(participantsById['m1']?.shareCents, 367);
      expect(participantsById['m2']?.personalExtraCents, 300);
      expect(participantsById['m2']?.shareCents, 667);
      expect(participantsById['m3']?.personalExtraCents, 100);
      expect(participantsById['m3']?.shareCents, 466);
    },
  );

  testWidgets(
    'rejects Personal Extras exceeding Lunch Total and ignores extras for deselected Participants',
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

      await tester.tap(find.byKey(const Key('new-receipt-button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('participant-chip-m1')));
      await tester.tap(find.byKey(const Key('participant-chip-m2')));
      await tester.enterText(find.byKey(const Key('receipt-total-input')), '10,00');
      await tester.pumpAndSettle();

      // Enter Personal Extras totaling € 11,00 (> € 10,00)
      await tester.ensureVisible(find.byKey(const Key('personal-extra-input-m1')));
      await tester.enterText(find.byKey(const Key('personal-extra-input-m1')), '6,00');
      await tester.ensureVisible(find.byKey(const Key('personal-extra-input-m2')));
      await tester.enterText(find.byKey(const Key('personal-extra-input-m2')), '5,00');
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('receipt-error')), findsOneWidget);
      expect(repo.receipts, isEmpty);

      // Deselect Bram -> his € 5,00 extra is cleared/excluded; Anna's € 6,00 extra <= € 10,00 now succeeds!
      await tester.ensureVisible(find.byKey(const Key('participant-chip-m2')));
      await tester.tap(find.byKey(const Key('participant-chip-m2')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(repo.receipts, hasLength(1));
      expect(repo.receipts.first.participants, hasLength(1));
      expect(repo.receipts.first.participants.first.memberId, 'm1');
      expect(repo.receipts.first.participants.first.personalExtraCents, 600);
      expect(repo.receipts.first.participants.first.shareCents, 1000);
    },
  );

  testWidgets(
    'validates Personal Extras against derived Lunch Total (rejects €9 extra on €10 total − €2 fruit; accepts €3 extra with €5 Shared Pool)',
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

      await tester.tap(find.byKey(const Key('new-receipt-button')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('receipt-total-input')), '10,00');
      await tester.enterText(find.byKey(const Key('receipt-fruit-input')), '2,00');
      await tester.tap(find.byKey(const Key('participant-chip-m1')));
      await tester.tap(find.byKey(const Key('participant-chip-m2')));
      await tester.pumpAndSettle();

      // Split preview displays fruit deduction breakdown
      expect(
        find.byKey(const Key('split-preview-lunch-breakdown')),
        findsOneWidget,
      );

      // Enter €9,00 Personal Extra for Anna (<= €10,00 Receipt Total, but > €8,00 derived Lunch Total)
      await tester.ensureVisible(find.byKey(const Key('personal-extra-input-m1')));
      await tester.enterText(find.byKey(const Key('personal-extra-input-m1')), '9,00');
      await tester.pumpAndSettle();

      // Live preview warns against derived €8,00 Lunch Total
      expect(
        find.descendant(
          of: find.byKey(const Key('shared-pool-summary')),
          matching: find.textContaining('€ 8,00'),
        ),
        findsOneWidget,
      );

      // Submission is blocked
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('receipt-error')), findsOneWidget);
      expect(repo.receipts, isEmpty);

      // Lower Personal Extra to €3,00 -> Shared Pool = €8,00 - €3,00 = €5,00 (€2,50 each)
      // Anna share = €5,50, Bram share = €2,50
      await tester.ensureVisible(find.byKey(const Key('personal-extra-input-m1')));
      await tester.enterText(find.byKey(const Key('personal-extra-input-m1')), '3,00');
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('shared-pool-summary')),
          matching: find.textContaining('€ 5,00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('participant-share-m1')),
          matching: find.text('€ 5,50'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('participant-share-m2')),
          matching: find.text('€ 2,50'),
        ),
        findsOneWidget,
      );

      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      // Dashboard balances: Anna paid €8,00 lunch - €5,50 share = +€2,50; Bram = -€2,50
      expect(find.text('Lunchbalans'), findsOneWidget);
      expect(find.text('€ 2,50'), findsOneWidget);
      expect(find.text('-€ 2,50'), findsOneWidget);

      expect(repo.receipts, hasLength(1));
      expect(repo.receipts.first.totalCents, 1000);
      expect(repo.receipts.first.fruitCents, 200);
      expect(repo.receipts.first.lunchCents, 800);
    },
  );

  testWidgets(
    'optional Receipt Items section starts collapsed and persists added lunch, fruit, and other items',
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

      await tester.tap(find.byKey(const Key('new-receipt-button')));
      await tester.pumpAndSettle();

      // Collapsed by default so quick total-only entry is unobstructed
      expect(find.byKey(const Key('add-receipt-item-button')), findsNothing);

      // Fill totals and participants (€17,00 total - €4,50 fruit = €12,50 lunch)
      await tester.tap(find.byKey(const Key('participant-chip-m1')));
      await tester.tap(find.byKey(const Key('participant-chip-m2')));
      await tester.enterText(find.byKey(const Key('receipt-total-input')), '17,00');
      await tester.enterText(find.byKey(const Key('receipt-fruit-input')), '4,50');
      await tester.pumpAndSettle();

      // Expand optional Receipt Items section
      await tester.ensureVisible(find.byKey(const Key('receipt-items-toggle')));
      await tester.tap(find.byKey(const Key('receipt-items-toggle')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('add-receipt-item-button')), findsOneWidget);

      // Add item 0: Sushi, € 3,50, qty 1 (default), lunch, assigned to Anna Admin
      await tester.ensureVisible(find.byKey(const Key('add-receipt-item-button')));
      await tester.tap(find.byKey(const Key('add-receipt-item-button')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('receipt-item-name-0')));
      await tester.enterText(find.byKey(const Key('receipt-item-name-0')), 'Sushi bakje');
      await tester.enterText(find.byKey(const Key('receipt-item-amount-0')), '3,50');
      await tester.ensureVisible(find.byKey(const Key('receipt-item-assigned-0')));
      await tester.tap(find.byKey(const Key('receipt-item-assigned-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anna Admin').last);
      await tester.pumpAndSettle();

      // Add item 1: Bananen, € 4,50, qty 2, fruit, unassigned
      await tester.ensureVisible(find.byKey(const Key('add-receipt-item-button')));
      await tester.tap(find.byKey(const Key('add-receipt-item-button')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('receipt-item-name-1')));
      await tester.enterText(find.byKey(const Key('receipt-item-name-1')), 'Bananen');
      await tester.enterText(find.byKey(const Key('receipt-item-amount-1')), '4,50');
      await tester.enterText(find.byKey(const Key('receipt-item-quantity-1')), '2');
      await tester.ensureVisible(find.byKey(const Key('receipt-item-category-1')));
      await tester.tap(find.byKey(const Key('receipt-item-category-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fruit').last);
      await tester.pumpAndSettle();

      // Add item 2: Statiegeld, € 0,15, qty 1, other
      await tester.ensureVisible(find.byKey(const Key('add-receipt-item-button')));
      await tester.tap(find.byKey(const Key('add-receipt-item-button')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('receipt-item-name-2')));
      await tester.enterText(find.byKey(const Key('receipt-item-name-2')), 'Statiegeld');
      await tester.enterText(find.byKey(const Key('receipt-item-amount-2')), '0,15');
      await tester.ensureVisible(find.byKey(const Key('receipt-item-category-2')));
      await tester.tap(find.byKey(const Key('receipt-item-category-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Overig').last);
      await tester.pumpAndSettle();

      // Add a 4th item and remove it to verify deletion
      await tester.ensureVisible(find.byKey(const Key('add-receipt-item-button')));
      await tester.tap(find.byKey(const Key('add-receipt-item-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('remove-receipt-item-3')));
      await tester.tap(find.byKey(const Key('remove-receipt-item-3')));
      await tester.pumpAndSettle();

      // Submit
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(repo.receipts, hasLength(1));
      final items = repo.receipts.first.items;
      expect(items, hasLength(3));

      expect(items[0].name, 'Sushi bakje');
      expect(items[0].amountCents, 350);
      expect(items[0].quantity, 1);
      expect(items[0].category, ReceiptItemCategory.lunch);
      expect(items[0].assignedToId, 'm1');

      expect(items[1].name, 'Bananen');
      expect(items[1].amountCents, 450);
      expect(items[1].quantity, 2);
      expect(items[1].category, ReceiptItemCategory.fruit);
      expect(items[1].assignedToId, isNull);

      expect(items[2].name, 'Statiegeld');
      expect(items[2].amountCents, 15);
      expect(items[2].quantity, 1);
      expect(items[2].category, ReceiptItemCategory.other);
      expect(items[2].assignedToId, isNull);
    },
  );

  testWidgets(
    'validates incomplete Receipt Item rows before submitting',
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

      await tester.tap(find.byKey(const Key('new-receipt-button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('participant-chip-m1')));
      await tester.enterText(find.byKey(const Key('receipt-total-input')), '5,00');

      await tester.ensureVisible(find.byKey(const Key('receipt-items-toggle')));
      await tester.tap(find.byKey(const Key('receipt-items-toggle')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('add-receipt-item-button')));
      await tester.tap(find.byKey(const Key('add-receipt-item-button')));
      await tester.pumpAndSettle();

      // Leave name empty and attempt submit
      await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
      await tester.tap(find.byKey(const Key('receipt-submit')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('receipt-error')), findsOneWidget);
      expect(repo.receipts, isEmpty);
    },
  );
}
