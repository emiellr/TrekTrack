import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trektrack/app.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/domain/receipt.dart';
import 'package:trektrack/state/providers.dart';
import 'package:trektrack/theme/app_theme.dart';

import 'fakes/in_memory_trektrack_repository.dart';

void main() {
  final anna = Member(
    id: 'm1',
    name: 'Anna Admin',
    email: 'anna@example.com',
    role: MemberRole.admin,
    balanceCents: 1250,
  );
  final bram = Member(
    id: 'm2',
    name: 'Bram Bakker',
    email: 'bram@example.com',
    role: MemberRole.member,
    balanceCents: -1250,
  );

  Future<SharedPreferences> createPrefs([Map<String, Object> values = const {}]) async {
    SharedPreferences.setMockInitialValues(values);
    return SharedPreferences.getInstance();
  }

  testWidgets(
    'light theme applies editorial palette tokens, Plus Jakarta Sans typography, and tabular euro figures',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final prefs = await createPrefs();
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        initialSession: anna,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            trekTrackRepositoryProvider.overrideWithValue(repo),
          ],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      final headingFinder = find.text('Lunchbalans');
      expect(headingFinder, findsOneWidget);

      final context = tester.element(headingFinder);
      final theme = Theme.of(context);
      final palette = theme.extension<EditorialPalette>();

      expect(theme.brightness, Brightness.light);
      expect(theme.scaffoldBackgroundColor, const Color(0xFFFFFFFF));
      expect(palette, isNotNull);

      // Core warm editorial surfaces & ink
      expect(palette!.canvas, const Color(0xFFFFFFFF));
      expect(palette.warmCream, const Color(0xFFFDECCB));
      expect(palette.warmCreamMid, const Color(0xFFFCD996));
      expect(palette.softCream, const Color(0xFFFFF4DF));
      expect(palette.surfaceSubtle, const Color(0xFFF8FAFC));
      expect(palette.ink, const Color(0xFF080B13));
      expect(palette.inkMuted, const Color(0xFF333F52));
      expect(palette.spotlight, const Color(0xFFFAB50A));
      expect(palette.onSpotlight, const Color(0xFF080B13));

      // Semantic pastel-to-vivid families
      expect(palette.positive.surface, const Color(0xFFE7F2F3));
      expect(palette.positive.mid, const Color(0xFF97D9D4));
      expect(palette.positive.vivid, const Color(0xFF05AC9E));
      expect(palette.positive.ink, const Color(0xFF008847));

      expect(palette.negative.surface, const Color(0xFFFBEEF4));
      expect(palette.negative.mid, const Color(0xFFF5B0BE));
      expect(palette.negative.vivid, const Color(0xFFEA5D7C));
      expect(palette.negative.ink, const Color(0xFFE32844));

      expect(palette.amber.surface, const Color(0xFFFDECCB));
      expect(palette.amber.mid, const Color(0xFFFCD996));
      expect(palette.amber.vivid, const Color(0xFFFAB50A));
      expect(palette.amber.ink, const Color(0xFFAC5106));

      expect(palette.sky.surface, const Color(0xFFE7F5FE));
      expect(palette.sky.mid, const Color(0xFF9CD4F0));
      expect(palette.sky.vivid, const Color(0xFF25A7E1));

      expect(palette.lavender.surface, const Color(0xFFF2F2FC));
      expect(palette.lavender.mid, const Color(0xFFC4C4F3));
      expect(palette.lavender.vivid, const Color(0xFF5258DD));

      // Typography uses bundled Plus Jakarta Sans
      final headingText = tester.widget<Text>(headingFinder);
      final resolvedHeadingStyle = DefaultTextStyle.of(context).style.merge(
            headingText.style,
          );
      expect(resolvedHeadingStyle.fontFamily, 'Plus Jakarta Sans');

      // Euro balance text uses tabular figures
      final balanceFinder = find.text('€ 12,50');
      expect(balanceFinder, findsOneWidget);
      final balanceContext = tester.element(balanceFinder);
      final balanceText = tester.widget<Text>(balanceFinder);
      final resolvedBalanceStyle = DefaultTextStyle.of(balanceContext)
          .style
          .merge(balanceText.style);
      expect(resolvedBalanceStyle.fontFamily, 'Plus Jakarta Sans');
      expect(
        resolvedBalanceStyle.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    },
  );

  double contrastRatio(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    final lighter = math.max(l1, l2);
    final darker = math.min(l1, l2);
    return (lighter + 0.05) / (darker + 0.05);
  }

  testWidgets(
    'dark theme follows OS dark brightness by default, exposes warm-ink WCAG AA+ tokens, and persists manual toggle',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final prefs = await createPrefs();
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        initialSession: anna,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            trekTrackRepositoryProvider.overrideWithValue(repo),
          ],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      final context = tester.element(find.text('Lunchbalans'));
      final theme = Theme.of(context);
      final palette = theme.extension<EditorialPalette>();

      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, const Color(0xFF080B13));
      expect(palette, isNotNull);

      // Dark midnight-ink canvas, layered warm charcoal surfaces, warm cream ink
      expect(palette!.canvas, const Color(0xFF080B13));
      expect(palette.surface, const Color(0xFF111624));
      expect(palette.warmCream, const Color(0xFF191F30));
      expect(palette.warmCreamMid, const Color(0xFF232A3E));
      expect(palette.border, const Color(0xFF2B3347));
      expect(palette.ink, const Color(0xFFF7F4EC));
      expect(palette.structuralCta, const Color(0xFFFFF4DF));
      expect(palette.onStructuralCta, const Color(0xFF080B13));
      expect(palette.spotlight, const Color(0xFFFAB50A));
      expect(palette.onSpotlight, const Color(0xFF080B13));

      // WCAG AA+ (>= 4.5:1) contrast on all dark semantic containers and primary surfaces
      for (final tone in [
        palette.positive,
        palette.negative,
        palette.amber,
        palette.sky,
        palette.lavender,
      ]) {
        expect(
          contrastRatio(tone.ink, tone.surface),
          greaterThanOrEqualTo(4.5),
        );
      }
      expect(contrastRatio(palette.ink, palette.canvas), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(palette.ink, palette.surface), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(palette.onSpotlight, palette.spotlight), greaterThanOrEqualTo(4.5));

      // Manual toggle switches to light mode and persists across app restart
      await tester.tap(find.byKey(const Key('theme-toggle')));
      await tester.pumpAndSettle();

      expect(
        Theme.of(tester.element(find.text('Lunchbalans'))).brightness,
        Brightness.light,
      );

      // Restart app with same SharedPreferences while OS is still dark
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            trekTrackRepositoryProvider.overrideWithValue(repo),
          ],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        Theme.of(tester.element(find.text('Lunchbalans'))).brightness,
        Brightness.light,
      );
    },
  );

  testWidgets(
    'flat Material overrides strip shadows and surface tints and apply hairline borders and focus rings in light and dark modes',
    (tester) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        final prefs = await createPrefs();
        final repo = InMemoryTrekTrackRepository(
          members: [anna, bram],
          initialSession: anna,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              trekTrackRepositoryProvider.overrideWithValue(repo),
            ],
            child: const TrekTrackApp(),
          ),
        );
        await tester.pumpAndSettle();

        final theme = Theme.of(tester.element(find.text('Lunchbalans')));
        final palette = theme.editorialPalette;

        // Global no-shadow, no-splash flat chrome
        expect(theme.shadowColor, Colors.transparent);
        expect(theme.splashFactory, NoSplash.splashFactory);

        // AppBar
        expect(theme.appBarTheme.elevation, 0);
        expect(theme.appBarTheme.scrolledUnderElevation, 0);
        expect(theme.appBarTheme.shadowColor, Colors.transparent);
        expect(theme.appBarTheme.surfaceTintColor, Colors.transparent);

        // Cards: 0 elevation, transparent shadow/tint, 1px hairline border, 12-16px radius
        expect(theme.cardTheme.elevation, 0);
        expect(theme.cardTheme.shadowColor, Colors.transparent);
        expect(theme.cardTheme.surfaceTintColor, Colors.transparent);
        final cardShape = theme.cardTheme.shape as RoundedRectangleBorder;
        expect(cardShape.side.width, 1);
        expect(cardShape.side.color, palette.border);
        final cardRadius = (cardShape.borderRadius as BorderRadius).topLeft.x;
        expect(cardRadius, inInclusiveRange(12, 16));

        // Dialogs, NavigationBar, FAB: zero elevation
        expect(theme.dialogTheme.elevation, 0);
        expect(theme.dialogTheme.shadowColor, Colors.transparent);
        expect(theme.dialogTheme.surfaceTintColor, Colors.transparent);
        expect(theme.navigationBarTheme.elevation, 0);
        expect(theme.navigationBarTheme.shadowColor, Colors.transparent);
        expect(theme.navigationBarTheme.surfaceTintColor, Colors.transparent);
        expect(theme.floatingActionButtonTheme.elevation, 0);
        expect(theme.floatingActionButtonTheme.hoverElevation, 0);
        expect(theme.floatingActionButtonTheme.focusElevation, 0);

        // Inputs: 10-12px rounded border, 1px resting hairline, 2px high-contrast focused border
        final enabledBorder =
            theme.inputDecorationTheme.enabledBorder as OutlineInputBorder;
        expect(enabledBorder.borderSide.width, 1);
        expect(enabledBorder.borderSide.color, palette.border);
        expect(
          enabledBorder.borderRadius.topLeft.x,
          inInclusiveRange(10, 12),
        );

        final focusedBorder =
            theme.inputDecorationTheme.focusedBorder as OutlineInputBorder;
        expect(focusedBorder.borderSide.width, 2);
        expect(focusedBorder.borderSide.color, palette.focusRing);
      }
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
    },
  );

  testWidgets(
    'two-tier full-pill button system configures structural primary, spotlight amber, hover-inverting outlined, and pill-hover text buttons',
    (tester) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        final prefs = await createPrefs();
        final repo = InMemoryTrekTrackRepository(
          members: [anna, bram],
          initialSession: anna,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              trekTrackRepositoryProvider.overrideWithValue(repo),
            ],
            child: const TrekTrackApp(),
          ),
        );
        await tester.pumpAndSettle();

        final context = tester.element(find.text('Lunchbalans'));
        final theme = Theme.of(context);
        final isDark = brightness == Brightness.dark;
        final expectedPrimaryBg =
            isDark ? const Color(0xFFFFF4DF) : const Color(0xFF080B13);
        final expectedPrimaryFg =
            isDark ? const Color(0xFF080B13) : const Color(0xFFFFFFFF);

        // 1. Structural primary FilledButton
        final filledStyle = theme.filledButtonTheme.style!;
        expect(filledStyle.shape?.resolve({}), isA<StadiumBorder>());
        expect(filledStyle.elevation?.resolve({}), 0);
        expect(filledStyle.backgroundColor?.resolve({}), expectedPrimaryBg);
        expect(filledStyle.foregroundColor?.resolve({}), expectedPrimaryFg);
        final filledFocusedSide =
            filledStyle.side?.resolve({WidgetState.focused});
        expect(filledFocusedSide?.width, 2);

        // 2. Spotlight amber pill button
        final spotlightStyle = AppButtonStyles.spotlight(context);
        expect(spotlightStyle.shape?.resolve({}), isA<StadiumBorder>());
        expect(spotlightStyle.elevation?.resolve({}), 0);
        expect(
          spotlightStyle.backgroundColor?.resolve({}),
          const Color(0xFFFAB50A),
        );
        expect(
          spotlightStyle.foregroundColor?.resolve({}),
          const Color(0xFF080B13),
        );

        // 3. Secondary 2px outlined pill inverting fill and foreground on hover
        final outlinedStyle = theme.outlinedButtonTheme.style!;
        expect(outlinedStyle.shape?.resolve({}), isA<StadiumBorder>());
        expect(outlinedStyle.elevation?.resolve({}), 0);
        final restingSide = outlinedStyle.side?.resolve({});
        expect(restingSide?.width, 2);
        expect(restingSide?.color, expectedPrimaryBg);
        expect(
          outlinedStyle.backgroundColor?.resolve({}),
          Colors.transparent,
        );
        expect(
          outlinedStyle.foregroundColor?.resolve({}),
          expectedPrimaryBg,
        );
        expect(
          outlinedStyle.backgroundColor?.resolve({WidgetState.hovered}),
          expectedPrimaryBg,
        );
        expect(
          outlinedStyle.foregroundColor?.resolve({WidgetState.hovered}),
          expectedPrimaryFg,
        );
        final focusedSide = outlinedStyle.side?.resolve({WidgetState.focused});
        final focusedBg =
            outlinedStyle.backgroundColor?.resolve({WidgetState.focused});
        final focusedFg =
            outlinedStyle.foregroundColor?.resolve({WidgetState.focused});
        expect(focusedSide?.color, theme.editorialPalette.focusRing);
        expect(focusedSide?.width, greaterThan(restingSide!.width));
        expect(focusedBg, isNotNull);
        expect(focusedBg, isNot(Colors.transparent));
        expect(focusedFg, isNotNull);
        expect(
          contrastRatio(focusedFg!, focusedBg!),
          greaterThanOrEqualTo(4.5),
        );

        // 4. Pill-hover TextButton
        final textStyle = theme.textButtonTheme.style!;
        expect(textStyle.shape?.resolve({}), isA<StadiumBorder>());
        expect(
          textStyle.backgroundColor?.resolve({WidgetState.hovered}),
          isNot(Colors.transparent),
        );
        final textFocusedSide = textStyle.side?.resolve({WidgetState.focused});
        expect(textFocusedSide?.width, 2);
      }
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
    },
  );

  testWidgets(
    'interactive cards on Dashboard, History, and Fruit show crisp 2px focusRing border when focused in light and dark modes',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      void focusDescendantOf(Finder finder) {
        final textElement = tester.element(
          find.descendant(of: finder, matching: find.byType(Text)).first,
        );
        final focusNode = Focus.of(textElement);
        expect(focusNode.canRequestFocus, isTrue);
        focusNode.requestFocus();
      }

      for (final brightness in [Brightness.light, Brightness.dark]) {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        final expectedPalette = brightness == Brightness.dark
            ? EditorialPalette.dark
            : EditorialPalette.light;
        final prefs = await createPrefs();
        final now = DateTime(2026, 12, 5);
        final repo = InMemoryTrekTrackRepository(
          members: [anna, bram],
          initialSession: anna,
          initialReceipts: [
            Receipt(
              id: 'r_focus',
              date: now,
              payerId: anna.id,
              totalCents: 1500,
              fruitCents: 500,
              fruitStatus: ReceiptFruitStatus.open,
              note: 'Lunch en fruit',
              source: ReceiptSource.manual,
              createdBy: anna.id,
              updatedBy: anna.id,
              participants: [
                ReceiptParticipant(
                  id: 'r_focus_p0',
                  receiptId: 'r_focus',
                  memberId: anna.id,
                  personalExtraCents: 0,
                  shareCents: 500,
                ),
                ReceiptParticipant(
                  id: 'r_focus_p1',
                  receiptId: 'r_focus',
                  memberId: bram.id,
                  personalExtraCents: 0,
                  shareCents: 500,
                ),
              ],
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              trekTrackRepositoryProvider.overrideWithValue(repo),
              nowProvider.overrideWithValue(() => now),
            ],
            child: const TrekTrackApp(),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Dashboard member tile card
        final memberTileFinder = find.byKey(const Key('member-tile-m1'));
        expect(memberTileFinder, findsOneWidget);
        focusDescendantOf(memberTileFinder);
        await tester.pumpAndSettle();
        final focusedMemberCard = tester.widget<Card>(memberTileFinder);
        final memberShape = focusedMemberCard.shape as RoundedRectangleBorder?;
        expect(
          memberShape?.side.color,
          expectedPalette.focusRing,
          reason: 'Dashboard member card focus ring color ($brightness)',
        );
        expect(
          memberShape?.side.width,
          2,
          reason: 'Dashboard member card focus ring width ($brightness)',
        );

        // 2. History receipt card
        await tester.tap(find.text('Geschiedenis'));
        await tester.pumpAndSettle();
        final receiptTileFinder = find.byKey(const Key('receipt-tile-r_focus'));
        expect(receiptTileFinder, findsOneWidget);
        focusDescendantOf(receiptTileFinder);
        await tester.pumpAndSettle();
        final focusedReceiptCard = tester.widget<Card>(receiptTileFinder);
        final receiptShape =
            focusedReceiptCard.shape as RoundedRectangleBorder?;
        expect(
          receiptShape?.side.color,
          expectedPalette.focusRing,
          reason: 'History receipt card focus ring color ($brightness)',
        );
        expect(
          receiptShape?.side.width,
          2,
          reason: 'History receipt card focus ring width ($brightness)',
        );

        // 3. Fruit member card
        await tester.tap(find.text('Fruit'));
        await tester.pumpAndSettle();
        final fruitHeaderFinder = find.byKey(const Key('fruit-member-card-m1'));
        expect(fruitHeaderFinder, findsOneWidget);
        focusDescendantOf(fruitHeaderFinder);
        await tester.pumpAndSettle();
        final focusedFruitCard = tester.widget<Card>(
          find
              .ancestor(
                of: fruitHeaderFinder,
                matching: find.byType(Card),
              )
              .first,
        );
        final fruitShape = focusedFruitCard.shape as RoundedRectangleBorder?;
        expect(
          fruitShape?.side.color,
          expectedPalette.focusRing,
          reason: 'Fruit member card focus ring color ($brightness)',
        );
        expect(
          fruitShape?.side.width,
          2,
          reason: 'Fruit member card focus ring width ($brightness)',
        );
      }
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
    },
  );
}
