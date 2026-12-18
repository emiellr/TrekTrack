import 'dart:ui' show Tristate;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trektrack/app.dart';
import 'package:trektrack/data/file_downloader.dart';
import 'package:trektrack/domain/fruit_reimbursement.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/domain/month_key.dart';
import 'package:trektrack/domain/receipt.dart';
import 'package:trektrack/state/providers.dart';
import 'package:trektrack/theme/app_theme.dart';
import 'package:trektrack/ui/widgets/editorial_illustrations.dart';

import 'fakes/in_memory_trektrack_repository.dart';

class _RecordingFileDownloader implements FileDownloader {
  final List<({String filename, String content, String mimeType})> textDownloads =
      [];
  final List<({String url, String filename})> urlDownloads = [];

  @override
  Future<void> downloadText({
    required String filename,
    required String content,
    String mimeType = 'text/csv;charset=utf-8',
  }) async {
    textDownloads.add((filename: filename, content: content, mimeType: mimeType));
  }

  @override
  Future<void> downloadUrl({
    required String url,
    required String filename,
  }) async {
    urlDownloads.add((url: url, filename: filename));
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
    name: 'Bram, "Bakker"',
    email: 'bram@example.com',
    role: MemberRole.member,
    balanceCents: 0,
  );
  final oud = Member(
    id: 'm3',
    name: 'Oud Collega',
    email: 'oud@example.com',
    role: MemberRole.member,
    archived: true,
    balanceCents: 0,
  );

  test(
    'buildFruitReimbursementsCsv produces RFC-4180 escaped accounting CSV for fruit receipts sorted by member and date',
    () {
      final receipts = [
        Receipt(
          id: 'r2',
          date: DateTime(2026, 12, 10),
          payerId: bram.id,
          totalCents: 450,
          fruitCents: 450,
          fruitStatus: ReceiptFruitStatus.reimbursed,
          note: 'Appels, "bio"\nAH XL',
          source: ReceiptSource.manual,
        ),
        Receipt(
          id: 'r1',
          date: DateTime(2026, 12, 2),
          payerId: anna.id,
          totalCents: 1525,
          fruitCents: 325,
          fruitStatus: ReceiptFruitStatus.open,
          note: 'Bananen en peren',
          source: ReceiptSource.manual,
        ),
        Receipt(
          id: 'r_lunch_only',
          date: DateTime(2026, 12, 3),
          payerId: anna.id,
          totalCents: 800,
          fruitCents: 0,
          fruitStatus: ReceiptFruitStatus.open,
          note: 'Alleen lunch',
          source: ReceiptSource.manual,
        ),
        Receipt(
          id: 'r3',
          date: DateTime(2026, 12, 5),
          payerId: oud.id,
          totalCents: 600,
          fruitCents: 600,
          fruitStatus: ReceiptFruitStatus.open,
          note: '',
          source: ReceiptSource.manual,
        ),
      ];

      final csv = buildFruitReimbursementsCsv(
        month: MonthKey(2026, 12),
        receipts: receipts,
        membersById: {
          anna.id: anna,
          bram.id: bram,
          oud.id: oud,
        },
      );

      expect(
        fruitReimbursementsCsvFilename(MonthKey(2026, 12)),
        'trektrack-fruit-2026-12.csv',
      );
      expect(
        csv,
        'Maand,Lid,E-mail,Datum,Fruitbedrag,Status,Referentie,Notitie\r\n'
        '2026-12,Anna Admin,anna@example.com,2026-12-02,3.25,Open,r1,Bananen en peren\r\n'
        '2026-12,"Bram, ""Bakker""",bram@example.com,2026-12-10,4.50,Uitbetaald,r2,"Appels, ""bio""\nAH XL"\r\n'
        '2026-12,Oud Collega,oud@example.com,2026-12-05,6.00,Open,r3,\r\n',
      );
    },
  );

  testWidgets(
    'fruit screen switches months, renders per-member totals including archived members, and exposes receipt photo preview & download',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram, oud],
        initialSession: bram,
        initialReceipts: [
          Receipt(
            id: 'r_dec_bram_1',
            date: DateTime(2026, 12, 2),
            payerId: bram.id,
            totalCents: 1350,
            fruitCents: 350,
            fruitStatus: ReceiptFruitStatus.open,
            photo: 'ah-fruit.jpg',
            photoUrl: '/api/files/receipts/r_dec_bram_1/ah-fruit.jpg',
            note: 'Appels december',
            source: ReceiptSource.manual,
            participants: [
              ReceiptParticipant(
                id: 'p1',
                receiptId: 'r_dec_bram_1',
                memberId: anna.id,
                personalExtraCents: 0,
                shareCents: 500,
              ),
              ReceiptParticipant(
                id: 'p2',
                receiptId: 'r_dec_bram_1',
                memberId: bram.id,
                personalExtraCents: 0,
                shareCents: 500,
              ),
            ],
          ),
          Receipt(
            id: 'r_dec_bram_lunch_only',
            date: DateTime(2026, 12, 3),
            payerId: bram.id,
            totalCents: 600,
            fruitCents: 0,
            fruitStatus: ReceiptFruitStatus.open,
            note: 'Alleen lunch december',
            source: ReceiptSource.manual,
            participants: [
              ReceiptParticipant(
                id: 'p3',
                receiptId: 'r_dec_bram_lunch_only',
                memberId: bram.id,
                personalExtraCents: 0,
                shareCents: 600,
              ),
            ],
          ),
          Receipt(
            id: 'r_dec_oud',
            date: DateTime(2026, 12, 1),
            payerId: oud.id,
            totalCents: 200,
            fruitCents: 200,
            fruitStatus: ReceiptFruitStatus.reimbursed,
            note: 'Oud fruit',
            source: ReceiptSource.manual,
          ),
          Receipt(
            id: 'r_nov_anna',
            date: DateTime(2026, 11, 14),
            payerId: anna.id,
            totalCents: 750,
            fruitCents: 750,
            fruitStatus: ReceiptFruitStatus.open,
            note: 'Bananen november',
            source: ReceiptSource.manual,
          ),
        ],
      );
      final downloader = _RecordingFileDownloader();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trekTrackRepositoryProvider.overrideWithValue(repo),
            fileDownloaderProvider.overrideWithValue(downloader),
            nowProvider.overrideWithValue(() => DateTime(2026, 12, 3)),
          ],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Navigate to Fruit tab
      await tester.tap(find.text('Fruit'));
      await tester.pumpAndSettle();

      // Default month is december 2026
      expect(find.text('december 2026'), findsOneWidget);
      // Totals for december 2026: Open € 3,50, Uitbetaald € 2,00, Totaal € 5,50
      expect(find.byKey(const Key('fruit-total-open')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('fruit-total-open')),
          matching: find.text('€ 3,50'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('fruit-total-reimbursed')),
          matching: find.text('€ 2,00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('fruit-total-all')),
          matching: find.text('€ 5,50'),
        ),
        findsOneWidget,
      );

      // Both Bram and Archived Member appear; Anna does not (no Dec fruit)
      expect(find.byKey(Key('fruit-member-card-${bram.id}')), findsOneWidget);
      expect(find.byKey(Key('fruit-member-card-${oud.id}')), findsOneWidget);
      expect(find.byKey(Key('fruit-member-card-${anna.id}')), findsNothing);
      expect(find.textContaining('gearchiveerd'), findsOneWidget);

      // Expand Bram's card to see underlying fruit receipts (lunch-only excluded)
      await tester.tap(find.byKey(Key('fruit-member-card-${bram.id}')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fruit-receipt-row-r_dec_bram_1')), findsOneWidget);
      expect(find.byKey(const Key('fruit-receipt-row-r_dec_bram_lunch_only')), findsNothing);
      expect(find.text('Appels december'), findsOneWidget);

      // Regular Member sees no Admin bulk/single status buttons
      expect(find.byKey(Key('fruit-bulk-reimburse-${bram.id}')), findsNothing);
      expect(find.byKey(const Key('fruit-toggle-receipt-r_dec_bram_1')), findsNothing);

      // Tap photo download -> triggers FileDownloader.downloadUrl
      await tester.tap(find.byKey(const Key('fruit-photo-download-r_dec_bram_1')));
      await tester.pumpAndSettle();
      expect(downloader.urlDownloads, hasLength(1));
      expect(
        downloader.urlDownloads.first.url,
        '/api/files/receipts/r_dec_bram_1/ah-fruit.jpg',
      );
      expect(downloader.urlDownloads.first.filename, 'ah-fruit.jpg');

      // Tap photo view -> opens photo preview dialog
      await tester.tap(find.byKey(const Key('fruit-photo-view-r_dec_bram_1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('fruit-photo-preview-dialog')), findsOneWidget);
      await tester.tap(find.text('Sluiten'));
      await tester.pumpAndSettle();

      // Switch to previous month (november 2026)
      await tester.tap(find.byKey(const Key('fruit-prev-month')));
      await tester.pumpAndSettle();

      expect(find.text('november 2026'), findsOneWidget);
      expect(find.byKey(Key('fruit-member-card-${anna.id}')), findsOneWidget);
      expect(find.byKey(Key('fruit-member-card-${bram.id}')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('fruit-total-open')),
          matching: find.text('€ 7,50'),
        ),
        findsOneWidget,
      );

      // Switch to oktober 2026 (empty month)
      await tester.tap(find.byKey(const Key('fruit-prev-month')));
      await tester.pumpAndSettle();
      expect(find.text('oktober 2026'), findsOneWidget);
      expect(find.text('Geen fruitvergoedingen in oktober 2026.'), findsOneWidget);

      // Switch forward back to november 2026
      await tester.tap(find.byKey(const Key('fruit-next-month')));
      await tester.pumpAndSettle();
      expect(find.text('november 2026'), findsOneWidget);
      expect(find.byKey(Key('fruit-member-card-${anna.id}')), findsOneWidget);
    },
  );

  testWidgets(
    'admin can mark single and bulk fruit reimbursements as reimbursed and revert to open, updating totals immediately',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        initialSession: anna,
        initialReceipts: [
          Receipt(
            id: 'r1',
            date: DateTime(2026, 12, 1),
            payerId: bram.id,
            totalCents: 300,
            fruitCents: 300,
            fruitStatus: ReceiptFruitStatus.open,
            note: 'Appels',
            source: ReceiptSource.manual,
          ),
          Receipt(
            id: 'r2',
            date: DateTime(2026, 12, 4),
            payerId: bram.id,
            totalCents: 450,
            fruitCents: 450,
            fruitStatus: ReceiptFruitStatus.open,
            note: 'Bananen',
            source: ReceiptSource.manual,
          ),
          Receipt(
            id: 'r3',
            date: DateTime(2026, 12, 8),
            payerId: bram.id,
            totalCents: 250,
            fruitCents: 250,
            fruitStatus: ReceiptFruitStatus.open,
            note: 'Peren',
            source: ReceiptSource.manual,
          ),
          Receipt(
            id: 'r_nov',
            date: DateTime(2026, 11, 20),
            payerId: bram.id,
            totalCents: 500,
            fruitCents: 500,
            fruitStatus: ReceiptFruitStatus.open,
            note: 'November fruit',
            source: ReceiptSource.manual,
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trekTrackRepositoryProvider.overrideWithValue(repo),
            fileDownloaderProvider.overrideWithValue(_RecordingFileDownloader()),
            nowProvider.overrideWithValue(() => DateTime(2026, 12, 3)),
          ],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Fruit'));
      await tester.pumpAndSettle();

      // Initially € 10,00 open, € 0,00 uitbetaald
      expect(
        find.descendant(
          of: find.byKey(const Key('fruit-total-open')),
          matching: find.text('€ 10,00'),
        ),
        findsOneWidget,
      );

      // Expand Bram's card
      await tester.tap(find.byKey(Key('fruit-member-card-${bram.id}')));
      await tester.pumpAndSettle();

      // Mark single receipt r1 as Uitbetaald
      await tester.ensureVisible(find.byKey(const Key('fruit-toggle-receipt-r1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('fruit-toggle-receipt-r1')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('fruit-total-open')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('fruit-total-open')),
          matching: find.text('€ 7,00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('fruit-total-reimbursed')),
          matching: find.text('€ 3,00'),
        ),
        findsOneWidget,
      );

      // Bulk mark remaining open December receipts for Bram as Uitbetaald
      await tester.ensureVisible(
        find.byKey(Key('fruit-bulk-reimburse-${bram.id}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('fruit-bulk-reimburse-${bram.id}')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('fruit-total-open')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('fruit-total-open')),
          matching: find.text('€ 0,00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('fruit-total-reimbursed')),
          matching: find.text('€ 10,00'),
        ),
        findsOneWidget,
      );

      // November receipt must remain open!
      final novReceipt = await repo.getReceipt('r_nov');
      expect(novReceipt?.fruitStatus, ReceiptFruitStatus.open);

      // Revert single receipt r2 back to Open
      await tester.ensureVisible(find.byKey(const Key('fruit-toggle-receipt-r2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('fruit-toggle-receipt-r2')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('fruit-total-open')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('fruit-total-open')),
          matching: find.text('€ 4,50'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('fruit-total-reimbursed')),
          matching: find.text('€ 5,50'),
        ),
        findsOneWidget,
      );

      // Bulk revert remaining reimbursed receipts back to Open
      await tester.ensureVisible(
        find.byKey(Key('fruit-bulk-reopen-${bram.id}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('fruit-bulk-reopen-${bram.id}')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('fruit-total-open')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('fruit-total-open')),
          matching: find.text('€ 10,00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('fruit-total-reimbursed')),
          matching: find.text('€ 0,00'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'export CSV downloads clean accounting CSV for the selected month and disables when month is empty',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        initialSession: anna,
        initialReceipts: [
          Receipt(
            id: 'r_dec_1',
            date: DateTime(2026, 12, 2),
            payerId: anna.id,
            totalCents: 425,
            fruitCents: 425,
            fruitStatus: ReceiptFruitStatus.open,
            note: 'Appels, bio',
            source: ReceiptSource.manual,
          ),
          Receipt(
            id: 'r_dec_2',
            date: DateTime(2026, 12, 5),
            payerId: bram.id,
            totalCents: 1300,
            fruitCents: 300,
            fruitStatus: ReceiptFruitStatus.reimbursed,
            note: 'Bananen',
            source: ReceiptSource.manual,
          ),
        ],
      );
      final downloader = _RecordingFileDownloader();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trekTrackRepositoryProvider.overrideWithValue(repo),
            fileDownloaderProvider.overrideWithValue(downloader),
            nowProvider.overrideWithValue(() => DateTime(2026, 12, 3)),
          ],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Fruit'));
      await tester.pumpAndSettle();

      // Tap Exporteer CSV for december 2026
      await tester.tap(find.byKey(const Key('fruit-export-csv')));
      await tester.pumpAndSettle();

      expect(downloader.textDownloads, hasLength(1));
      expect(downloader.textDownloads.first.filename, 'trektrack-fruit-2026-12.csv');
      expect(
        downloader.textDownloads.first.content,
        'Maand,Lid,E-mail,Datum,Fruitbedrag,Status,Referentie,Notitie\r\n'
        '2026-12,Anna Admin,anna@example.com,2026-12-02,4.25,Open,r_dec_1,"Appels, bio"\r\n'
        '2026-12,"Bram, ""Bakker""",bram@example.com,2026-12-05,3.00,Uitbetaald,r_dec_2,Bananen\r\n',
      );
      expect(
        find.text('CSV geëxporteerd: trektrack-fruit-2026-12.csv'),
        findsOneWidget,
      );

      // Switch to november 2026 (empty) -> export is disabled and does nothing
      await tester.tap(find.byKey(const Key('fruit-prev-month')));
      await tester.pumpAndSettle();

      final semanticsHandle = tester.ensureSemantics();
      await tester.pumpAndSettle();
      final exportButtonSemantics = tester.getSemantics(
        find.byKey(const Key('fruit-export-csv')),
      );
      expect(exportButtonSemantics.flagsCollection.isEnabled, Tristate.isFalse);
      semanticsHandle.dispose();

      await tester.tap(find.byKey(const Key('fruit-export-csv')));
      await tester.pumpAndSettle();

      expect(downloader.textDownloads, hasLength(1));
      expect(downloader.textDownloads.first.filename, 'trektrack-fruit-2026-12.csv');
    },
  );

  testWidgets(
    'fruit screen renders warm cream month stepper, tabular semantic summary metrics, hover-inverting outlined CSV CTA, and editorial empty state in light and dark modes',
    (tester) async {
      for (final entry in [
        (Brightness.light, EditorialPalette.light),
        (Brightness.dark, EditorialPalette.dark),
      ]) {
        final (brightness, expectedPalette) = entry;
        tester.platformDispatcher.platformBrightnessTestValue = brightness;

        final repo = InMemoryTrekTrackRepository(
          members: [anna, bram],
          initialSession: anna,
          initialReceipts: [
            Receipt(
              id: 'r_open',
              date: DateTime(2026, 12, 2),
              payerId: bram.id,
              totalCents: 350,
              fruitCents: 350,
              fruitStatus: ReceiptFruitStatus.open,
              note: 'Appels',
              source: ReceiptSource.manual,
            ),
            Receipt(
              id: 'r_paid',
              date: DateTime(2026, 12, 5),
              payerId: anna.id,
              totalCents: 200,
              fruitCents: 200,
              fruitStatus: ReceiptFruitStatus.reimbursed,
              note: 'Peren',
              source: ReceiptSource.manual,
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              trekTrackRepositoryProvider.overrideWithValue(repo),
              fileDownloaderProvider.overrideWithValue(
                _RecordingFileDownloader(),
              ),
              nowProvider.overrideWithValue(() => DateTime(2026, 12, 10)),
            ],
            child: const TrekTrackApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Fruit'));
        await tester.pumpAndSettle();

        // Month stepper card uses warm softCream surface (#FFF4DF in light, warm charcoal in dark)
        final monthStepperCard = tester.widget<Card>(
          find.ancestor(
            of: find.byKey(const Key('fruit-month-selector')),
            matching: find.byType(Card),
          ).first,
        );
        expect(monthStepperCard.color, expectedPalette.softCream);
        expect(monthStepperCard.elevation ?? 0, 0);

        // Summary metrics use tabular numerals and semantic amber / mint / primary ink colors
        Text metricValueText(String key, String amount) {
          return tester.widget<Text>(
            find.descendant(
              of: find.byKey(Key(key)),
              matching: find.text(amount),
            ),
          );
        }

        final openText = metricValueText('fruit-total-open', '€ 3,50');
        final reimbursedText = metricValueText('fruit-total-reimbursed', '€ 2,00');
        final totalText = metricValueText('fruit-total-all', '€ 5,50');

        expect(openText.style?.color, expectedPalette.amber.ink);
        expect(
          openText.style?.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );
        expect(reimbursedText.style?.color, expectedPalette.positive.ink);
        expect(
          reimbursedText.style?.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );
        expect(totalText.style?.color, expectedPalette.ink);
        expect(
          totalText.style?.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );

        // Exporteer CSV is a 2px outlined pill button that inverts fill on hover
        final exportFinder = find.byKey(const Key('fruit-export-csv'));
        expect(tester.widget(exportFinder), isA<OutlinedButton>());
        final exportContext = tester.element(exportFinder);
        final exportStyle = Theme.of(exportContext).outlinedButtonTheme.style!;
        expect(
          exportStyle.shape?.resolve(<WidgetState>{}),
          isA<StadiumBorder>(),
        );
        expect(
          exportStyle.side?.resolve(<WidgetState>{})?.width,
          2,
        );
        expect(
          exportStyle.backgroundColor?.resolve(<WidgetState>{WidgetState.hovered}),
          expectedPalette.structuralCta,
        );
        expect(
          exportStyle.foregroundColor?.resolve(<WidgetState>{WidgetState.hovered}),
          expectedPalette.onStructuralCta,
        );

        // Switch to empty month -> displays editorial emptyFruit spot illustration
        await tester.tap(find.byKey(const Key('fruit-prev-month')));
        await tester.pumpAndSettle();

        expect(find.byType(EditorialEmptyState), findsOneWidget);
        final emptyState = tester.widget<EditorialEmptyState>(
          find.byType(EditorialEmptyState),
        );
        expect(emptyState.illustration, EditorialIllustrationKind.emptyFruit);
        expect(
          find.text('Geen fruitvergoedingen in november 2026.'),
          findsOneWidget,
        );

        final illustrationPaint = tester.widget<CustomPaint>(
          find.descendant(
            of: find.byType(EditorialIllustration),
            matching: find.byType(CustomPaint),
          ).first,
        );
        expect(
          (illustrationPaint.painter! as EditorialIllustrationPainter).inkColor,
          expectedPalette.ink,
        );
      }
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
    },
  );

  testWidgets(
    'expandable member fruit cards render amber/mint medallions and status pills, editorial admin action pills, and flat photo preview dialog in light and dark modes',
    (tester) async {
      for (final entry in [
        (Brightness.light, EditorialPalette.light),
        (Brightness.dark, EditorialPalette.dark),
      ]) {
        final (brightness, expectedPalette) = entry;
        tester.platformDispatcher.platformBrightnessTestValue = brightness;

        final repo = InMemoryTrekTrackRepository(
          members: [anna, bram],
          initialSession: anna,
          initialReceipts: [
            Receipt(
              id: 'r_bram_open',
              date: DateTime(2026, 12, 2),
              payerId: bram.id,
              totalCents: 350,
              fruitCents: 350,
              fruitStatus: ReceiptFruitStatus.open,
              photo: 'fruit.jpg',
              photoUrl: '/api/files/receipts/r_bram_open/fruit.jpg',
              note: 'Appels',
              source: ReceiptSource.manual,
            ),
            Receipt(
              id: 'r_bram_paid',
              date: DateTime(2026, 12, 4),
              payerId: bram.id,
              totalCents: 200,
              fruitCents: 200,
              fruitStatus: ReceiptFruitStatus.reimbursed,
              note: 'Bananen',
              source: ReceiptSource.manual,
            ),
            Receipt(
              id: 'r_anna_paid',
              date: DateTime(2026, 12, 5),
              payerId: anna.id,
              totalCents: 400,
              fruitCents: 400,
              fruitStatus: ReceiptFruitStatus.reimbursed,
              note: 'Peren',
              source: ReceiptSource.manual,
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              trekTrackRepositoryProvider.overrideWithValue(repo),
              fileDownloaderProvider.overrideWithValue(
                _RecordingFileDownloader(),
              ),
              nowProvider.overrideWithValue(() => DateTime(2026, 12, 10)),
            ],
            child: const TrekTrackApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Fruit'));
        await tester.pumpAndSettle();

        // Bram (has open fruit) shows amber medallion; Anna (all reimbursed) shows mint medallion
        final bramCardFinder = find.ancestor(
          of: find.byKey(Key('fruit-member-card-${bram.id}')),
          matching: find.byType(Card),
        ).first;
        final annaCardFinder = find.ancestor(
          of: find.byKey(Key('fruit-member-card-${anna.id}')),
          matching: find.byType(Card),
        ).first;

        final bramIcon = tester.widget<Icon>(
          find.descendant(
            of: bramCardFinder,
            matching: find.byIcon(Icons.apple_outlined),
          ),
        );
        expect(bramIcon.color, expectedPalette.amber.ink);

        final annaIcon = tester.widget<Icon>(
          find.descendant(
            of: annaCardFinder,
            matching: find.byIcon(Icons.check_circle_outline),
          ),
        );
        expect(annaIcon.color, expectedPalette.positive.ink);

        // Expand Bram's card to verify status pills & Admin bulk action pills
        await tester.tap(find.byKey(Key('fruit-member-card-${bram.id}')));
        await tester.pumpAndSettle();

        // Bulk reimburse is a primary structural FilledButton pill (not tonal)
        final bulkReimburseFinder = find.byKey(
          Key('fruit-bulk-reimburse-${bram.id}'),
        );
        expect(tester.widget(bulkReimburseFinder), isA<FilledButton>());
        final bulkReimburseBtn = tester.widget<FilledButton>(bulkReimburseFinder);
        // FilledButton.tonal sets a non-null style or uses _FilledButtonWithIcon; verify via style or primary fill
        expect(bulkReimburseBtn.style, isNull);

        // Bulk reopen is a 2px OutlinedButton pill
        final bulkReopenFinder = find.byKey(Key('fruit-bulk-reopen-${bram.id}'));
        expect(tester.widget(bulkReopenFinder), isA<OutlinedButton>());

        // Per-receipt status pills use warm amber for Open and mint green for Uitbetaald
        final openRowFinder = find.byKey(const Key('fruit-receipt-row-r_bram_open'));
        final paidRowFinder = find.byKey(const Key('fruit-receipt-row-r_bram_paid'));

        final openBadgeText = tester.widget<Text>(
          find.descendant(of: openRowFinder, matching: find.text('Open')),
        );
        expect(openBadgeText.style?.color, expectedPalette.amber.ink);

        final paidBadgeText = tester.widget<Text>(
          find.descendant(of: paidRowFinder, matching: find.text('Uitbetaald')),
        );
        expect(paidBadgeText.style?.color, expectedPalette.positive.ink);

        // Open photo preview dialog and verify flat Dialog + OutlinedButton Downloaden + FilledButton Sluiten
        await tester.ensureVisible(
          find.byKey(const Key('fruit-photo-view-r_bram_open')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('fruit-photo-view-r_bram_open')));
        await tester.pumpAndSettle();

        final dialogFinder = find.byKey(const Key('fruit-photo-preview-dialog'));
        expect(dialogFinder, findsOneWidget);
        final dialog = tester.widget<Dialog>(dialogFinder);
        expect(dialog.elevation ?? 0, 0);

        expect(
          tester.widget(find.byKey(const Key('fruit-photo-dialog-download'))),
          isA<OutlinedButton>(),
        );
        expect(
          find.descendant(
            of: dialogFinder,
            matching: find.widgetWithText(FilledButton, 'Sluiten'),
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.descendant(
            of: dialogFinder,
            matching: find.widgetWithText(FilledButton, 'Sluiten'),
          ),
        );
        await tester.pumpAndSettle();
      }
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
    },
  );
}
