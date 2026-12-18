import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trektrack/app.dart';
import 'package:trektrack/domain/currency.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/routing/app_router.dart';
import 'package:trektrack/state/providers.dart';
import 'package:trektrack/theme/app_theme.dart';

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
    balanceCents: -400,
  );
  final oud = Member(
    id: 'm3',
    name: 'Oud Collega',
    email: 'oud@example.com',
    role: MemberRole.member,
    archived: true,
    balanceCents: 650,
  );

  test(
    'parseSignedEuroToCents parses positive, negative, and unsigned euro strings accurately',
    () {
      expect(parseSignedEuroToCents('12,50'), 1250);
      expect(parseSignedEuroToCents('+12,50'), 1250);
      expect(parseSignedEuroToCents('-12,50'), -1250);
      expect(parseSignedEuroToCents('-€ 4,20'), -420);
      expect(parseSignedEuroToCents('€ -4.20'), -420);
      expect(parseSignedEuroToCents('+€ 10'), 1000);
      expect(parseSignedEuroToCents('0'), 0);
      expect(parseSignedEuroToCents(''), isNull);
      expect(parseSignedEuroToCents('-'), isNull);
      expect(parseSignedEuroToCents('12,345'), isNull);
      expect(parseSignedEuroToCents('abc'), isNull);
    },
  );

  testWidgets(
    'regular member attempting to navigate directly to /beheer is redirected to dashboard',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        initialSession: bram,
      );

      final container = ProviderContainer(
        overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      container.read(appRouterProvider).go('/beheer');
      await tester.pumpAndSettle();

      expect(find.text('Lunchbalans'), findsOneWidget);
      expect(find.byKey(const Key('admin-add-member-button')), findsNothing);
    },
  );

  testWidgets(
    'admin creates a new member, toggles roles, and archives/unarchives a member affecting dashboard and new receipt pickers',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, oud],
        initialSession: anna,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Navigate to Beheer
      await tester.tap(find.text('Beheer'));
      await tester.pumpAndSettle();

      // Active and archived members are both visible in Admin screen
      expect(find.text('Anna Admin'), findsOneWidget);
      expect(find.text('Bram Bakker'), findsOneWidget);
      expect(find.text('Oud Collega'), findsOneWidget);

      // Create a new member via dialog
      await tester.tap(find.byKey(const Key('admin-add-member-button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('admin-member-name-input')),
        'Daan de Vries',
      );
      await tester.enterText(
        find.byKey(const Key('admin-member-email-input')),
        'daan@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('admin-member-password-input')),
        'Welkom123!',
      );
      await tester.tap(find.byKey(const Key('admin-member-submit')));
      await tester.pumpAndSettle();

      expect(find.text('Daan de Vries'), findsOneWidget);

      // Toggle Bram's role from Lid to Beheerder
      await tester.tap(find.byKey(const Key('admin-toggle-role-m2')));
      await tester.pumpAndSettle();

      final bramTileAfterPromote = find.byKey(const Key('admin-member-tile-m2'));
      expect(
        find.descendant(
          of: bramTileAfterPromote,
          matching: find.text('Beheerder'),
        ),
        findsOneWidget,
      );

      // Archive Bram Bakker
      await tester.tap(find.byKey(const Key('admin-toggle-archive-m2')));
      await tester.pumpAndSettle();

      // Go to Dashboard: Bram should no longer appear, Daan should appear
      await tester.tap(find.text('Dashboard'));
      await tester.pumpAndSettle();

      expect(find.text('Bram Bakker'), findsNothing);
      expect(find.text('Oud Collega'), findsNothing);
      expect(find.text('Daan de Vries'), findsOneWidget);

      // Open New Receipt form: archived Bram & Oud Collega must NOT appear as participant chips
      await tester.tap(find.byKey(const Key('new-receipt-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('participant-chip-m2')), findsNothing);
      expect(find.byKey(const Key('participant-chip-m3')), findsNothing);
      expect(find.text('Daan de Vries'), findsWidgets);

      // Return to Dashboard -> Beheer and unarchive Bram
      await tester.tap(find.byTooltip('Terug'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Beheer'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('admin-toggle-archive-m2')));
      await tester.pumpAndSettle();

      // Back on Dashboard: Bram is visible again
      await tester.tap(find.text('Dashboard'));
      await tester.pumpAndSettle();

      expect(find.text('Bram Bakker'), findsOneWidget);
    },
  );

  testWidgets(
    'admin records positive and negative settlements, sees updated Lunch Balance and History, and can delete a settlement',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, oud],
        initialSession: anna,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Initially Bram is at -€ 4,00 on Dashboard
      expect(find.text('-€ 4,00'), findsOneWidget);

      // Navigate to Beheer -> Verrekeningen tab
      await tester.tap(find.text('Beheer'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('admin-tab-settlements')));
      await tester.pumpAndSettle();

      // Zero amount is rejected with an error
      await tester.enterText(
        find.byKey(const Key('settlement-amount-input')),
        '0,00',
      );
      await tester.tap(find.byKey(const Key('settlement-submit')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settlement-error')), findsOneWidget);
      expect(repo.settlements, isEmpty);

      // Record +€ 10,00 settlement for Bram Bakker
      await tester.tap(find.byKey(const Key('settlement-member-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bram Bakker').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('settlement-amount-input')),
        '+10,00',
      );
      await tester.enterText(
        find.byKey(const Key('settlement-note-input')),
        'Beginsaldo',
      );
      await tester.tap(find.byKey(const Key('settlement-submit')));
      await tester.pumpAndSettle();

      expect(repo.settlements, hasLength(1));
      expect(find.text('+€ 10,00'), findsOneWidget);
      expect(find.text('Beginsaldo'), findsOneWidget);

      // Record -€ 6,50 offboarding settlement for archived Oud Collega
      await tester.tap(find.byKey(const Key('settlement-member-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Oud Collega (gearchiveerd)').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('settlement-amount-input')),
        '-6,50',
      );
      await tester.enterText(
        find.byKey(const Key('settlement-note-input')),
        'Uitdiensttreding vereffend',
      );
      await tester.tap(find.byKey(const Key('settlement-submit')));
      await tester.pumpAndSettle();

      expect(repo.settlements, hasLength(2));
      expect(find.text('-€ 6,50'), findsOneWidget);
      expect(find.text('Uitdiensttreding vereffend'), findsOneWidget);

      // Dashboard now shows Bram at € 6,00 (-400 + 1000 = +600), Oud Collega still hidden
      await tester.tap(find.text('Dashboard'));
      await tester.pumpAndSettle();

      expect(find.text('€ 6,00'), findsOneWidget);
      expect(find.text('Oud Collega'), findsNothing);

      // History (/geschiedenis) shows both settlements with member names (including archived member)
      await tester.tap(find.text('Geschiedenis'));
      await tester.pumpAndSettle();

      expect(find.text('Beginsaldo'), findsOneWidget);
      expect(find.text('+€ 10,00'), findsOneWidget);
      expect(find.text('Uitdiensttreding vereffend'), findsOneWidget);
      expect(find.text('-€ 6,50'), findsOneWidget);
      expect(find.textContaining('Bram Bakker'), findsWidgets);
      expect(find.textContaining('Oud Collega'), findsWidgets);

      // Go back to Beheer -> Verrekeningen and delete Bram's settlement
      await tester.tap(find.text('Beheer'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('admin-tab-settlements')));
      await tester.pumpAndSettle();

      final bramSettlementId =
          repo.settlements.firstWhere((s) => s.memberId == bram.id).id;
      await tester.tap(
        find.byKey(Key('delete-settlement-$bramSettlementId')),
      );
      await tester.pumpAndSettle();

      expect(repo.settlements, hasLength(1));
      expect(find.text('Beginsaldo'), findsNothing);

      // Dashboard reverts Bram's Lunch Balance back to -€ 4,00
      await tester.tap(find.text('Dashboard'));
      await tester.pumpAndSettle();

      expect(find.text('-€ 4,00'), findsOneWidget);
    },
  );

  testWidgets(
    'admin screen renders flat editorial tabs, hairline-bordered member rows with Admin/Archived pills and tabular balances, flat member dialog, and clean settlement form card in light and dark modes',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final entry in [
        (Brightness.light, EditorialPalette.light),
        (Brightness.dark, EditorialPalette.dark),
      ]) {
        final (brightness, expectedPalette) = entry;
        tester.platformDispatcher.platformBrightnessTestValue = brightness;

        final repo = InMemoryTrekTrackRepository(
          members: [anna, bram, oud],
          initialSession: anna,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
            child: const TrekTrackApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Beheer'));
        await tester.pumpAndSettle();

        // Flat editorial TabBar (no Material splash, ink label, hairline divider)
        final tabBar = tester.widget<TabBar>(find.byType(TabBar));
        expect(tabBar.labelColor, expectedPalette.ink);
        expect(tabBar.unselectedLabelColor, expectedPalette.inkMuted);
        expect(tabBar.dividerColor, expectedPalette.border);
        expect(tabBar.splashFactory, NoSplash.splashFactory);

        // Member rows render flat with hairline borders and editorial pills (no stock Material Chip)
        expect(find.byType(Chip), findsNothing);

        final annaCard = tester.widget<Card>(
          find.byKey(const Key('admin-member-tile-m1')),
        );
        expect(annaCard.elevation ?? 0, 0);

        final adminBadgeText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('admin-member-tile-m1')),
            matching: find.text('Beheerder'),
          ),
        );
        expect(adminBadgeText.style?.color, expectedPalette.lavender.ink);

        final archivedBadgeText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('admin-member-tile-m3')),
            matching: find.text('Gearchiveerd'),
          ),
        );
        expect(archivedBadgeText.style?.color, expectedPalette.amber.ink);

        // Tabular Lunch Balances use semantic positive/negative/neutral ink colors
        final negativeBalance = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('admin-member-tile-m2')),
            matching: find.text('-€ 4,00'),
          ),
        );
        expect(negativeBalance.style?.color, expectedPalette.negative.ink);
        expect(
          negativeBalance.style?.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );

        final positiveBalance = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('admin-member-tile-m3')),
            matching: find.text('€ 6,50'),
          ),
        );
        expect(positiveBalance.style?.color, expectedPalette.positive.ink);
        expect(
          positiveBalance.style?.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );

        // Flat Member creation dialog with pill buttons
        await tester.tap(find.byKey(const Key('admin-add-member-button')));
        await tester.pumpAndSettle();

        final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
        expect(dialog.elevation ?? 0, 0);
        expect(
          find.widgetWithText(FilledButton, 'Toevoegen'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(TextButton, 'Annuleren'),
          findsOneWidget,
        );

        await tester.tap(find.widgetWithText(TextButton, 'Annuleren'));
        await tester.pumpAndSettle();

        // Settlements tab renders flat form card with primary pill submit CTA
        await tester.tap(find.byKey(const Key('admin-tab-settlements')));
        await tester.pumpAndSettle();

        final formCard = tester.widget<Card>(
          find.ancestor(
            of: find.byKey(const Key('settlement-submit')),
            matching: find.byType(Card),
          ).first,
        );
        expect(formCard.elevation ?? 0, 0);
        expect(
          tester.widget(find.byKey(const Key('settlement-submit'))),
          isA<FilledButton>(),
        );
      }
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
    },
  );
}
