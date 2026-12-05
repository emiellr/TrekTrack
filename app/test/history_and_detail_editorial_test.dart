import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trektrack/app.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/domain/receipt.dart';
import 'package:trektrack/domain/settlement.dart';
import 'package:trektrack/state/providers.dart';
import 'package:trektrack/theme/app_theme.dart';
import 'package:trektrack/ui/shell/editorial_layout.dart';
import 'package:trektrack/ui/widgets/editorial_illustrations.dart';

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

  Future<void> pumpApp(
    WidgetTester tester, {
    required InMemoryTrekTrackRepository repo,
    Brightness brightness = Brightness.light,
    Size viewport = const Size(1200, 900),
  }) async {
    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
        child: const TrekTrackApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('History empty states & filter controls', () {
    for (final brightness in Brightness.values) {
      testWidgets(
        'renders EditorialEmptyState with emptyReceipts illustration when history is empty (${brightness.name})',
        (tester) async {
          final repo = InMemoryTrekTrackRepository(
            members: [anna, bram],
            initialSession: bram,
          );

          await pumpApp(tester, repo: repo, brightness: brightness);

          await tester.tap(find.text('Geschiedenis'));
          await tester.pumpAndSettle();

          expect(find.byType(EditorialEmptyState), findsOneWidget);
          final emptyState = tester.widget<EditorialEmptyState>(
            find.byType(EditorialEmptyState),
          );
          expect(
            emptyState.illustration,
            EditorialIllustrationKind.emptyReceipts,
          );
          expect(find.text('Nog geen bonnetjes vastgelegd.'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'renders flat bordered filter dropdowns, EditorialEmptyState on zero filter matches, and pill-hover clear action',
      (tester) async {
        final repo = InMemoryTrekTrackRepository(
          members: [anna, bram],
          initialSession: bram,
          initialReceipts: [
            Receipt(
              id: 'r1',
              date: DateTime(2026, 12, 5),
              payerId: anna.id,
              totalCents: 1200,
              fruitCents: 0,
              fruitStatus: ReceiptFruitStatus.open,
              note: 'Lunch',
              source: ReceiptSource.manual,
              createdBy: anna.id,
              updatedBy: anna.id,
              participants: [
                ReceiptParticipant(
                  id: 'r1_p0',
                  receiptId: 'r1',
                  memberId: anna.id,
                  personalExtraCents: 0,
                  shareCents: 600,
                ),
                ReceiptParticipant(
                  id: 'r1_p1',
                  receiptId: 'r1',
                  memberId: bram.id,
                  personalExtraCents: 0,
                  shareCents: 600,
                ),
              ],
            ),
          ],
        );

        await pumpApp(tester, repo: repo);

        await tester.tap(find.text('Geschiedenis'));
        await tester.pumpAndSettle();

        // Filter dropdown InputDecorators should not override the theme's rounded 1px border
        final monthDecorator = tester.widget<InputDecorator>(
          find.ancestor(
            of: find.byKey(const Key('history-month-filter')),
            matching: find.byType(InputDecorator),
          ),
        );
        expect(monthDecorator.decoration.border, isNull);

        // Filter by Bram Bakker (who has 0 receipts) -> zero-match EditorialEmptyState
        await tester.tap(find.byKey(const Key('history-payer-filter')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bram Bakker').last);
        await tester.pumpAndSettle();

        expect(find.byType(EditorialEmptyState), findsOneWidget);
        final emptyState = tester.widget<EditorialEmptyState>(
          find.byType(EditorialEmptyState),
        );
        expect(
          emptyState.illustration,
          EditorialIllustrationKind.emptyReceipts,
        );
        expect(
          find.text('Geen bonnetjes gevonden voor deze filters.'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('history-clear-filters')), findsOneWidget);

        // Clear filters restores the receipt list
        await tester.tap(find.byKey(const Key('history-clear-filters')));
        await tester.pumpAndSettle();

        expect(find.byType(EditorialEmptyState), findsNothing);
        expect(find.byKey(const Key('receipt-tile-r1')), findsOneWidget);
      },
    );
  });

  group('History receipt cards', () {
    for (final brightness in Brightness.values) {
      testWidgets(
        'renders flat 1px-bordered cards, mint pastel Vergoed pill badge, tabular lunch total, and warm amber fruit cue (${brightness.name})',
        (tester) async {
          final palette = brightness == Brightness.dark
              ? EditorialPalette.dark
              : EditorialPalette.light;

          final reimbursed = Receipt(
            id: 'r_reimb',
            date: DateTime(2026, 12, 4),
            payerId: anna.id,
            totalCents: 1650,
            fruitCents: 450,
            fruitStatus: ReceiptFruitStatus.reimbursed,
            note: 'Appels en broodjes',
            source: ReceiptSource.manual,
            createdBy: anna.id,
            updatedBy: anna.id,
            participants: [
              ReceiptParticipant(
                id: 'r_reimb_p0',
                receiptId: 'r_reimb',
                memberId: anna.id,
                personalExtraCents: 0,
                shareCents: 600,
              ),
              ReceiptParticipant(
                id: 'r_reimb_p1',
                receiptId: 'r_reimb',
                memberId: bram.id,
                personalExtraCents: 0,
                shareCents: 600,
              ),
            ],
          );

          final repo = InMemoryTrekTrackRepository(
            members: [anna, bram],
            initialSession: bram,
            initialReceipts: [reimbursed],
          );

          await pumpApp(tester, repo: repo, brightness: brightness);

          await tester.tap(find.text('Geschiedenis'));
          await tester.pumpAndSettle();

          final tileFinder = find.byKey(const Key('receipt-tile-r_reimb'));
          expect(tileFinder, findsOneWidget);

          // Mint pastel Vergoed pill badge
          final vergoedTextFinder = find.descendant(
            of: tileFinder,
            matching: find.text('Vergoed'),
          );
          expect(vergoedTextFinder, findsOneWidget);
          final vergoedText = tester.widget<Text>(vergoedTextFinder);
          expect(vergoedText.style?.color, palette.positive.ink);

          final badgeContainer = tester.widget<Container>(
            find
                .ancestor(
                  of: vergoedTextFinder,
                  matching: find.byType(Container),
                )
                .first,
          );
          final badgeDecoration = badgeContainer.decoration! as BoxDecoration;
          expect(badgeDecoration.color, palette.positive.surface);

          // Tabular Lunch Total
          final lunchText = tester.widget<Text>(
            find.descendant(
              of: tileFinder,
              matching: find.text('Lunch € 12,00'),
            ),
          );
          expect(
            lunchText.style?.fontFeatures,
            contains(const FontFeature.tabularFigures()),
          );

          // Warm amber Fruit Total cue with tabular numerals
          final fruitText = tester.widget<Text>(
            find.descendant(
              of: tileFinder,
              matching: find.text('Fruit € 4,50'),
            ),
          );
          expect(fruitText.style?.color, palette.amber.ink);
          expect(
            fruitText.style?.fontFeatures,
            contains(const FontFeature.tabularFigures()),
          );
        },
      );
    }
  });

  group('Shared SettlementsListSection across History and Admin', () {
    for (final brightness in Brightness.values) {
      testWidgets(
        'renders flat bordered cards with semantic positive/negative tabular amounts and Verrekening badge in History and Admin (${brightness.name})',
        (tester) async {
          final palette = brightness == Brightness.dark
              ? EditorialPalette.dark
              : EditorialPalette.light;

          final repo = InMemoryTrekTrackRepository(
            members: [anna, bram],
            initialSession: anna,
          );
          final sPos = await repo.createSettlement(
            CreateSettlementInput(
              memberId: bram.id,
              amountCents: 1000,
              date: DateTime(2026, 12, 3),
              note: 'Beginsaldo',
            ),
          );
          final sNeg = await repo.createSettlement(
            CreateSettlementInput(
              memberId: anna.id,
              amountCents: -650,
              date: DateTime(2026, 12, 2),
              note: 'Correctie',
            ),
          );

          await pumpApp(tester, repo: repo, brightness: brightness);

          void assertSettlementStyling() {
            final posTile = find.byKey(Key('settlement-tile-${sPos.id}'));
            final negTile = find.byKey(Key('settlement-tile-${sNeg.id}'));
            expect(posTile, findsOneWidget);
            expect(negTile, findsOneWidget);

            final posAmount = tester.widget<Text>(
              find.descendant(of: posTile, matching: find.text('+€ 10,00')),
            );
            expect(posAmount.style?.color, palette.positive.ink);
            expect(
              posAmount.style?.fontFeatures,
              contains(const FontFeature.tabularFigures()),
            );

            final negAmount = tester.widget<Text>(
              find.descendant(of: negTile, matching: find.text('-€ 6,50')),
            );
            expect(negAmount.style?.color, palette.negative.ink);
            expect(
              negAmount.style?.fontFeatures,
              contains(const FontFeature.tabularFigures()),
            );

            final badgeTextFinder = find.descendant(
              of: posTile,
              matching: find.text('Verrekening'),
            );
            expect(badgeTextFinder, findsOneWidget);
            final badgeText = tester.widget<Text>(badgeTextFinder);
            expect(badgeText.style?.color, palette.sky.ink);
          }

          // Check History view
          await tester.tap(find.text('Geschiedenis'));
          await tester.pumpAndSettle();
          assertSettlementStyling();

          // Check Admin -> Verrekeningen view
          await tester.tap(find.text('Beheer'));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('admin-tab-settlements')));
          await tester.pumpAndSettle();
          assertSettlementStyling();
        },
      );
    }
  });

  group('Receipt detail screen & locked banner', () {
    for (final brightness in Brightness.values) {
      testWidgets(
        'renders flat back header, EditorialContentColumn, lavender locked banner, and tabular amounts for reimbursed receipt (${brightness.name})',
        (tester) async {
          final palette = brightness == Brightness.dark
              ? EditorialPalette.dark
              : EditorialPalette.light;

          final reimbursed = Receipt(
            id: 'r_locked',
            date: DateTime(2026, 12, 4),
            payerId: bram.id,
            totalCents: 1650,
            fruitCents: 450,
            fruitStatus: ReceiptFruitStatus.reimbursed,
            note: 'Vergoede bon',
            source: ReceiptSource.manual,
            createdBy: bram.id,
            updatedBy: anna.id,
            participants: [
              ReceiptParticipant(
                id: 'r_locked_p0',
                receiptId: 'r_locked',
                memberId: anna.id,
                personalExtraCents: 0,
                shareCents: 600,
              ),
              ReceiptParticipant(
                id: 'r_locked_p1',
                receiptId: 'r_locked',
                memberId: bram.id,
                personalExtraCents: 0,
                shareCents: 600,
              ),
            ],
          );

          final repo = InMemoryTrekTrackRepository(
            members: [anna, bram],
            initialSession: bram,
            initialReceipts: [reimbursed],
          );

          await pumpApp(tester, repo: repo, brightness: brightness);

          await tester.tap(find.text('Geschiedenis'));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('receipt-tile-r_locked')));
          await tester.pumpAndSettle();

          // Flat zero-elevation back header with hairline divider
          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(appBar.elevation, 0);
          expect(appBar.bottom, isNotNull);

          // Centered editorial column on desktop
          expect(find.byType(EditorialContentColumn), findsOneWidget);

          // Soft lavender locked banner
          final lockedBanner = find.byKey(const Key('receipt-locked-banner'));
          expect(lockedBanner, findsOneWidget);
          final bannerCard = tester.widget<Card>(
            find.descendant(of: lockedBanner, matching: find.byType(Card)),
          );
          expect(bannerCard.color, palette.lavender.surface);
          final bannerShape = bannerCard.shape! as RoundedRectangleBorder;
          expect(bannerShape.side.color, palette.lavender.mid);

          // Tabular currency on summary total
          final totalText = tester.widget<Text>(
            find.descendant(
              of: find.byKey(const Key('receipt-detail-total')),
              matching: find.text('€ 16,50'),
            ),
          );
          expect(
            totalText.style?.fontFeatures,
            contains(const FontFeature.tabularFigures()),
          );

          // Mint Vergoed pill badge in summary
          final vergoedText = tester.widget<Text>(find.text('Vergoed'));
          expect(vergoedText.style?.color, palette.positive.ink);
        },
      );

      testWidgets(
        'renders flat delete confirmation dialog with pill action buttons (${brightness.name})',
        (tester) async {
          final palette = brightness == Brightness.dark
              ? EditorialPalette.dark
              : EditorialPalette.light;

          final openReceipt = Receipt(
            id: 'r_open',
            date: DateTime(2026, 12, 5),
            payerId: anna.id,
            totalCents: 1000,
            fruitCents: 0,
            fruitStatus: ReceiptFruitStatus.open,
            note: 'Open bon',
            source: ReceiptSource.manual,
            createdBy: anna.id,
            updatedBy: anna.id,
            participants: [
              ReceiptParticipant(
                id: 'r_open_p0',
                receiptId: 'r_open',
                memberId: anna.id,
                personalExtraCents: 0,
                shareCents: 500,
              ),
              ReceiptParticipant(
                id: 'r_open_p1',
                receiptId: 'r_open',
                memberId: bram.id,
                personalExtraCents: 0,
                shareCents: 500,
              ),
            ],
          );

          final repo = InMemoryTrekTrackRepository(
            members: [anna, bram],
            initialSession: bram,
            initialReceipts: [openReceipt],
          );

          await pumpApp(tester, repo: repo, brightness: brightness);

          await tester.tap(find.text('Geschiedenis'));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('receipt-tile-r_open')));
          await tester.pumpAndSettle();

          await tester.ensureVisible(
            find.byKey(const Key('receipt-delete-button')),
          );
          await tester.tap(find.byKey(const Key('receipt-delete-button')));
          await tester.pumpAndSettle();

          expect(find.byType(AlertDialog), findsOneWidget);
          final confirmButton = tester.widget<FilledButton>(
            find.byKey(const Key('confirm-delete-receipt')),
          );
          final shape = confirmButton.style?.shape?.resolve(<WidgetState>{});
          expect(shape, isA<StadiumBorder>());
          final bgColor = confirmButton.style?.backgroundColor?.resolve(
            <WidgetState>{},
          );
          expect(bgColor, palette.negative.ink);
        },
      );
    }
  });
}
