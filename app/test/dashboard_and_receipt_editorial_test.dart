import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trektrack/app.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/domain/receipt.dart';
import 'package:trektrack/state/providers.dart';
import 'package:trektrack/theme/app_theme.dart';
import 'package:trektrack/ui/shell/editorial_layout.dart';
import 'package:trektrack/ui/widgets/editorial_illustrations.dart';
import 'package:trektrack/ui/widgets/receipt_split_preview_card.dart';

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
    balanceCents: 0,
  );

  Future<void> pumpApp(
    WidgetTester tester,
    InMemoryTrekTrackRepository repo, {
    ThemeMode themeMode = ThemeMode.light,
    Size viewport = const Size(400, 800),
  }) async {
    SharedPreferences.setMockInitialValues({
      'trektrack_theme_mode': themeMode == ThemeMode.dark ? 'dark' : 'light',
    });
    final prefs = await SharedPreferences.getInstance();

    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          trekTrackRepositoryProvider.overrideWithValue(repo),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const TrekTrackApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Dashboard editorial polish', () {
    testWidgets(
      'renders warm cream hero card, golden-amber spotlight CTA, semantic tabular balances, and tile highlights in light and dark modes',
      (tester) async {
        for (final entry in [
          (ThemeMode.light, EditorialPalette.light),
          (ThemeMode.dark, EditorialPalette.dark),
        ]) {
          final (mode, palette) = entry;
          final repo = InMemoryTrekTrackRepository(
            members: [anna, bram, clara],
            initialSession: anna,
          );

          await pumpApp(tester, repo, themeMode: mode);

          // Unselected tiles: flat 1px-bordered surface cards with semantic tabular balances
          final annaTileCard = tester.widget<Card>(
            find.byKey(const Key('member-tile-m1')),
          );
          expect(annaTileCard.elevation ?? 0, 0);
          expect(annaTileCard.color ?? palette.surface, palette.surface);

          final annaBalance = tester.widget<Text>(find.text('€ 4,50'));
          expect(annaBalance.style?.color, palette.positive.ink);
          expect(
            annaBalance.style?.fontFeatures,
            contains(const FontFeature.tabularFigures()),
          );

          final bramBalance = tester.widget<Text>(find.text('-€ 6,00'));
          expect(bramBalance.style?.color, palette.negative.ink);
          expect(
            bramBalance.style?.fontFeatures,
            contains(const FontFeature.tabularFigures()),
          );

          final claraBalance = tester.widget<Text>(find.text('€ 0,00'));
          expect(claraBalance.style?.color, palette.ink);
          expect(
            claraBalance.style?.fontFeatures,
            contains(const FontFeature.tabularFigures()),
          );

          // Select Anna (+4,50) and Bram (-6,00) -> Bram is suggested Payer, Anna is selected Participant
          await tester.tap(find.byKey(const Key('member-tile-m1')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('member-tile-m2')));
          await tester.pumpAndSettle();

          // Hero "Aan de beurt" card uses warmCream flat surface
          final heroCard = tester.widget<Card>(
            find.byKey(const Key('suggested-payer-card')),
          );
          expect(heroCard.elevation ?? 0, 0);
          expect(heroCard.color, palette.warmCream);

          // Suggested payer balance uses tabular numerals
          final heroBalance = tester.widget<Text>(
            find.byKey(const Key('suggested-payer-balance')),
          );
          expect(
            heroBalance.style?.fontFeatures,
            contains(const FontFeature.tabularFigures()),
          );

          // Spotlight "Bonnetje invullen" CTA uses #FAB50A fill + #080B13 ink + full pill shape
          final fillButton = tester.widget<ButtonStyleButton>(
            find.byKey(const Key('fill-receipt-button')),
          );
          expect(
            fillButton.style?.backgroundColor?.resolve(<WidgetState>{}),
            palette.spotlight,
          );
          expect(
            fillButton.style?.foregroundColor?.resolve(<WidgetState>{}),
            palette.onSpotlight,
          );
          expect(
            fillButton.style?.shape?.resolve(<WidgetState>{}),
            isA<StadiumBorder>(),
          );

          // Selected participant (Anna) transitions to softCream highlight
          final selectedAnnaCard = tester.widget<Card>(
            find.byKey(const Key('member-tile-m1')),
          );
          expect(selectedAnnaCard.color, palette.softCream);

          // Suggested payer (Bram) transitions to warmCream with bold 2px ink/amber border
          final suggestedBramCard = tester.widget<Card>(
            find.byKey(const Key('member-tile-m2')),
          );
          expect(suggestedBramCard.color, palette.warmCream);
          final bramShape = suggestedBramCard.shape as RoundedRectangleBorder;
          expect(bramShape.side.width, 2);
          expect(
            bramShape.side.color,
            mode == ThemeMode.dark ? palette.spotlight : palette.ink,
          );

          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'displays editorial empty-state illustration with Dutch copy when no active members exist in light and dark modes',
      (tester) async {
        for (final entry in [
          (ThemeMode.light, EditorialPalette.light),
          (ThemeMode.dark, EditorialPalette.dark),
        ]) {
          final (mode, palette) = entry;
          // Authenticated member is archived so activeMembersProvider returns empty list
          final archivedAdmin = Member(
            id: 'm1',
            name: 'Anna Admin',
            email: 'anna@example.com',
            role: MemberRole.admin,
            balanceCents: 0,
            archived: true,
          );
          final repo = InMemoryTrekTrackRepository(
            members: [archivedAdmin],
            initialSession: archivedAdmin,
          );

          await pumpApp(tester, repo, themeMode: mode);

          expect(find.byType(EditorialEmptyState), findsOneWidget);
          expect(find.text('Geen actieve leden gevonden.'), findsOneWidget);

          final paintFinder = find.descendant(
            of: find.byType(EditorialEmptyState),
            matching: find.byType(CustomPaint),
          );
          expect(paintFinder, findsAtLeastNWidgets(1));
          final painter =
              tester.widget<CustomPaint>(paintFinder.first).painter;
          expect(painter, isA<EditorialIllustrationPainter>());
          final illustrationPainter = painter! as EditorialIllustrationPainter;
          expect(
            illustrationPainter.kind,
            EditorialIllustrationKind.emptyMembers,
          );
          expect(illustrationPainter.inkColor, palette.ink);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'styles LunchStatisticsCard as a flat warm block with tabular average cost and pastel sky pill chips in light and dark modes',
      (tester) async {
        for (final entry in [
          (ThemeMode.light, EditorialPalette.light),
          (ThemeMode.dark, EditorialPalette.dark),
        ]) {
          final (mode, palette) = entry;
          final repo = InMemoryTrekTrackRepository(
            members: [anna, bram],
            initialSession: anna,
          );
          await repo.createReceipt(
            CreateReceiptInput(
              date: DateTime(2026, 3, 10),
              payerId: anna.id,
              participantIds: [anna.id, bram.id],
              totalCents: 1200,
            ),
          );

          await pumpApp(tester, repo, themeMode: mode);

          final statsCard = tester.widget<Card>(
            find.byKey(const Key('lunch-statistics-card')),
          );
          expect(statsCard.elevation ?? 0, 0);
          expect(statsCard.color, palette.softCream);

          final avgText = tester.widget<Text>(
            find.byKey(const Key('lunch-stats-avg-cost')),
          );
          expect(avgText.data, '€ 6,00 p.p.');
          expect(
            avgText.style?.fontFeatures,
            contains(const FontFeature.tabularFigures()),
          );

          final annaChip = tester.widget<Container>(
            find.byKey(const Key('lunch-stats-member-m1')),
          );
          final annaDecoration = annaChip.decoration! as BoxDecoration;
          expect(annaDecoration.color, palette.sky.surface);
          expect(annaDecoration.borderRadius, BorderRadius.circular(999));

          final annaChipText = tester.widget<Text>(
            find.descendant(
              of: find.byKey(const Key('lunch-stats-member-m1')),
              matching: find.byType(Text),
            ),
          );
          expect(annaChipText.style?.color, palette.sky.ink);

          final bramChip = tester.widget<Container>(
            find.byKey(const Key('lunch-stats-member-m2')),
          );
          final bramDecoration = bramChip.decoration! as BoxDecoration;
          expect(bramDecoration.color, palette.surface);
          expect(bramDecoration.borderRadius, BorderRadius.circular(999));

          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group('New & Edit Receipt editorial polish', () {
    testWidgets(
      'renders flat header, centered EditorialContentColumn on desktop, warm Split Preview with tabular shares, amber Fruit reminder, and structural pill submit CTA in light and dark modes',
      (tester) async {
        for (final entry in [
          (ThemeMode.light, EditorialPalette.light),
          (ThemeMode.dark, EditorialPalette.dark),
        ]) {
          final (mode, palette) = entry;
          final repo = InMemoryTrekTrackRepository(
            members: [anna, bram],
            initialSession: anna,
          );

          await pumpApp(
            tester,
            repo,
            themeMode: mode,
            viewport: const Size(1200, 800),
          );

          // Open New Receipt screen from desktop header CTA
          await tester.tap(find.byKey(const Key('new-receipt-button')));
          await tester.pumpAndSettle();

          // Flat zero-elevation back header
          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(appBar.elevation ?? 0, 0);
          expect(appBar.scrolledUnderElevation ?? 0, 0);
          expect(find.byTooltip('Terug'), findsOneWidget);

          // Centered EditorialContentColumn on desktop constrains form width
          expect(find.byType(EditorialContentColumn), findsOneWidget);
          final inputRect = tester.getRect(
            find.byKey(const Key('receipt-total-input')),
          );
          expect(
            inputRect.width,
            lessThanOrEqualTo(EditorialLayout.maxContentWidth),
          );
          expect(inputRect.center.dx, closeTo(600, 1));

          // Enter total & fruit amounts -> derived summary + fruit reminder appear
          await tester.enterText(
            find.byKey(const Key('receipt-total-input')),
            '20,00',
          );
          await tester.enterText(
            find.byKey(const Key('receipt-fruit-input')),
            '5,00',
          );
          await tester.pumpAndSettle();

          final summaryContainer = tester.widget<Container>(
            find.byKey(const Key('derived-lunch-summary')),
          );
          final summaryDecoration =
              summaryContainer.decoration! as BoxDecoration;
          expect(summaryDecoration.color, palette.sky.surface);

          final summaryText = tester.widget<Text>(
            find.descendant(
              of: find.byKey(const Key('derived-lunch-summary')),
              matching: find.byType(Text),
            ),
          );
          expect(
            summaryText.style?.fontFeatures,
            contains(const FontFeature.tabularFigures()),
          );

          // Select participants
          await tester.ensureVisible(
            find.byKey(const Key('participant-chip-m1')),
          );
          await tester.tap(find.byKey(const Key('participant-chip-m1')));
          await tester.tap(find.byKey(const Key('participant-chip-m2')));
          await tester.pumpAndSettle();

          // Warm #FFF4DF Split Preview card with tabular shares
          final splitCard = tester.widget<Card>(
            find.descendant(
              of: find.byType(ReceiptSplitPreviewCard),
              matching: find.byType(Card),
            ),
          );
          expect(splitCard.elevation ?? 0, 0);
          expect(splitCard.color, palette.softCream);

          final annaShareText = tester.widget<Text>(
            find.descendant(
              of: find.byKey(const Key('participant-share-m1')),
              matching: find.byType(Text),
            ),
          );
          expect(annaShareText.data, '€ 7,50');
          expect(
            annaShareText.style?.fontFeatures,
            contains(const FontFeature.tabularFigures()),
          );

          // Amber-tinted Fruit photo reminder banner
          final reminderCard = tester.widget<Card>(
            find.byKey(const Key('fruit-photo-reminder')),
          );
          expect(reminderCard.elevation ?? 0, 0);
          expect(reminderCard.color, palette.amber.surface);

          // Solid structural pill submit CTA
          final submitButtonFinder = find.byKey(const Key('receipt-submit'));
          await tester.ensureVisible(submitButtonFinder);
          await tester.pumpAndSettle();
          final submitButton =
              tester.widget<ButtonStyleButton>(submitButtonFinder);
          final theme = Theme.of(tester.element(submitButtonFinder));
          final effectiveStyle =
              submitButton.style ?? theme.filledButtonTheme.style;
          expect(
            effectiveStyle?.backgroundColor?.resolve(<WidgetState>{}),
            palette.structuralCta,
          );
          expect(
            effectiveStyle?.foregroundColor?.resolve(<WidgetState>{}),
            palette.onStructuralCta,
          );
          expect(
            effectiveStyle?.shape?.resolve(<WidgetState>{}),
            isA<StadiumBorder>(),
          );

          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'completes full Dashboard payer-selection to Receipt submission workflow with Personal Extra and Receipt Item on mobile in dark mode without overflow',
      (tester) async {
        final repo = InMemoryTrekTrackRepository(
          members: [anna, bram],
          initialSession: anna,
        );

        await pumpApp(
          tester,
          repo,
          themeMode: ThemeMode.dark,
          viewport: const Size(400, 800),
        );

        // Mobile shows amber spotlight FAB
        expect(find.byType(FloatingActionButton), findsOneWidget);
        expect(find.byKey(const Key('new-receipt-button')), findsOneWidget);

        // Select both participants -> Bram (-6,00) is suggested Payer
        await tester.tap(find.byKey(const Key('select-all-members')));
        await tester.pumpAndSettle();

        // Tap spotlight CTA "Bonnetje invullen"
        await tester.tap(find.byKey(const Key('fill-receipt-button')));
        await tester.pumpAndSettle();

        expect(find.text('Nieuw bonnetje'), findsOneWidget);

        // Enter total & personal extra
        await tester.enterText(
          find.byKey(const Key('receipt-total-input')),
          '15,00',
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('personal-extra-input-m1')),
        );
        await tester.enterText(
          find.byKey(const Key('personal-extra-input-m1')),
          '3,00',
        );
        await tester.pumpAndSettle();

        // Shared pool = 12,00 -> 6,00 each -> Anna 9,00, Bram 6,00
        expect(
          find.descendant(
            of: find.byKey(const Key('participant-share-m1')),
            matching: find.text('€ 9,00'),
          ),
          findsOneWidget,
        );

        // Expand Receipt Items section and add an item
        await tester.ensureVisible(
          find.byKey(const Key('receipt-items-toggle')),
        );
        await tester.tap(find.byKey(const Key('receipt-items-toggle')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('add-receipt-item-button')),
        );
        await tester.tap(find.byKey(const Key('add-receipt-item-button')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('receipt-item-name-0')),
        );
        await tester.enterText(
          find.byKey(const Key('receipt-item-name-0')),
          'Volkoren brood',
        );
        await tester.enterText(
          find.byKey(const Key('receipt-item-amount-0')),
          '2,50',
        );
        await tester.pumpAndSettle();

        // Submit receipt
        await tester.ensureVisible(find.byKey(const Key('receipt-submit')));
        await tester.tap(find.byKey(const Key('receipt-submit')));
        await tester.pumpAndSettle();

        // Returned to Dashboard with updated Lunch Statistics & saved receipt
        expect(find.text('Lunchbalans'), findsOneWidget);
        expect(find.text('1 lunch'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
