import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trektrack/app.dart';
import 'package:trektrack/domain/member.dart';
import 'package:trektrack/state/providers.dart';
import 'package:trektrack/theme/app_theme.dart';
import 'package:trektrack/ui/widgets/editorial_illustrations.dart';
import 'package:trektrack/ui/widgets/trektrack_wordmark.dart';

import 'fakes/in_memory_trektrack_repository.dart';

void main() {
  final bram = Member(
    id: 'm2',
    name: 'Bram Bakker',
    email: 'bram@example.com',
    role: MemberRole.member,
    balanceCents: 0,
  );

  Future<SharedPreferences> createPrefs([
    Map<String, Object> values = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(values);
    return SharedPreferences.getInstance();
  }

  group('EditorialIllustration & EditorialEmptyState', () {
    testWidgets(
      'renders loginHero and all empty-state spot illustrations with theme-adaptive ink in light and dark modes',
      (tester) async {
        for (final entry in [
          (Brightness.light, AppTheme.light, const Color(0xFF080B13)),
          (Brightness.dark, AppTheme.dark, const Color(0xFFF7F4EC)),
        ]) {
          final (brightness, theme, expectedInk) = entry;

          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: const Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      EditorialIllustration.loginHero(
                        key: Key('hero-illustration'),
                      ),
                      EditorialIllustration.emptyMembers(
                        key: Key('empty-members-illustration'),
                      ),
                      EditorialIllustration.emptyReceipts(
                        key: Key('empty-receipts-illustration'),
                      ),
                      EditorialIllustration.emptyFruit(
                        key: Key('empty-fruit-illustration'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          for (final keyName in [
            'hero-illustration',
            'empty-members-illustration',
            'empty-receipts-illustration',
            'empty-fruit-illustration',
          ]) {
            final finder = find.byKey(Key(keyName));
            expect(finder, findsOneWidget, reason: '$keyName in $brightness');

            final paintFinder = find.descendant(
              of: finder,
              matching: find.byType(CustomPaint),
            );
            expect(
              paintFinder,
              findsAtLeastNWidgets(1),
              reason: '$keyName should render vector CustomPaint',
            );

            final customPaint = tester.widget<CustomPaint>(paintFinder.first);
            final painter = customPaint.painter;
            expect(painter, isA<EditorialIllustrationPainter>());
            expect(
              (painter! as EditorialIllustrationPainter).inkColor,
              expectedInk,
              reason: '$keyName ink color in $brightness',
            );
          }

          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'EditorialEmptyState renders spot illustration, title, subtitle, and optional action',
      (tester) async {
        var actionTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: EditorialEmptyState(
                illustration: EditorialIllustrationKind.emptyReceipts,
                title: 'Nog geen bonnetjes',
                subtitle: 'Voeg het eerste lunchbonnetje toe om te starten.',
                action: FilledButton(
                  onPressed: () => actionTapped = true,
                  child: const Text('Nieuw bonnetje'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(EditorialIllustration), findsOneWidget);
        expect(find.text('Nog geen bonnetjes'), findsOneWidget);
        expect(
          find.text('Voeg het eerste lunchbonnetje toe om te starten.'),
          findsOneWidget,
        );

        await tester.tap(find.text('Nieuw bonnetje'));
        await tester.pumpAndSettle();
        expect(actionTapped, isTrue);
      },
    );
  });

  group('Redesigned editorial LoginScreen', () {
    testWidgets(
      'renders two-band white-to-warm-cream layout with lowercase wordmark, hero illustration straddling boundary, and generic Dutch prompt in light and dark modes',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final entry in [
          (
            Brightness.light,
            const Color(0xFFFFFFFF),
            const Color(0xFFFDECCB),
            const Color(0xFF080B13),
          ),
          (
            Brightness.dark,
            const Color(0xFF080B13),
            const Color(0xFF191F30),
            const Color(0xFFF7F4EC),
          ),
        ]) {
          final (brightness, expectedUpper, expectedLower, expectedInk) = entry;
          tester.platformDispatcher.platformBrightnessTestValue = brightness;

          final prefs = await createPrefs();
          final repo = InMemoryTrekTrackRepository(members: [bram]);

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

          // Bold lowercase wordmark & generic Dutch prompt
          expect(find.byType(TrekTrackWordmark), findsOneWidget);
          expect(find.text('trektrack'), findsOneWidget);
          final wordmarkText = tester.widget<Text>(find.text('trektrack'));
          expect(wordmarkText.style?.fontFamily, AppTypography.fontFamily);
          expect(wordmarkText.style?.fontWeight, FontWeight.w700);
          expect(find.text('TrekTrack'), findsNothing);
          expect(find.text('Log in met je account'), findsOneWidget);
          expect(find.byKey(const Key('login-email')), findsOneWidget);
          expect(find.byKey(const Key('login-password')), findsOneWidget);
          expect(find.byKey(const Key('login-submit')), findsOneWidget);

          // Two-band surface colors
          final upperBox = tester.widget<ColoredBox>(
            find.byKey(const Key('login-upper-band')),
          );
          final lowerBox = tester.widget<ColoredBox>(
            find.byKey(const Key('login-lower-band')),
          );
          expect(upperBox.color, expectedUpper);
          expect(lowerBox.color, expectedLower);

          // Hero illustration present, adaptive ink, and straddling the boundary
          final heroFinder = find.byType(EditorialIllustration);
          expect(heroFinder, findsOneWidget);
          final heroWidget = tester.widget<EditorialIllustration>(heroFinder);
          expect(heroWidget.kind, EditorialIllustrationKind.loginHero);

          final paintFinder = find.descendant(
            of: heroFinder,
            matching: find.byType(CustomPaint),
          );
          final painter = tester.widget<CustomPaint>(paintFinder.first).painter!
              as EditorialIllustrationPainter;
          expect(painter.inkColor, expectedInk);

          final heroRect = tester.getRect(heroFinder);
          final lowerRect = tester.getRect(
            find.byKey(const Key('login-lower-band')),
          );
          expect(
            heroRect.top,
            lessThan(lowerRect.top),
            reason: 'Hero illustration should start in the upper band',
          );
          expect(
            heroRect.bottom,
            greaterThan(lowerRect.top),
            reason: 'Hero illustration should extend into the lower cream band',
          );

          expect(tester.takeException(), isNull);
        }

        tester.platformDispatcher.clearPlatformBrightnessTestValue();
      },
    );

    testWidgets(
      'unauthenticated visitor can toggle light/dark mode from LoginScreen and persist preference',
      (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

        final prefs = await createPrefs();
        final repo = InMemoryTrekTrackRepository(members: [bram]);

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

        final toggleFinder = find.byKey(const Key('theme-toggle'));
        expect(toggleFinder, findsOneWidget);
        expect(
          Theme.of(tester.element(toggleFinder)).brightness,
          Brightness.light,
        );

        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(
          Theme.of(tester.element(toggleFinder)).brightness,
          Brightness.dark,
        );
        expect(
          tester
              .widget<ColoredBox>(find.byKey(const Key('login-lower-band')))
              .color,
          const Color(0xFF191F30),
        );
        expect(prefs.getString('trektrack_theme_mode'), 'dark');
      },
    );

    testWidgets(
      'validates empty fields, rejects bad credentials, and signs in with valid credentials',
      (tester) async {
        final prefs = await createPrefs();
        final repo = InMemoryTrekTrackRepository(
          members: [bram],
          passwordsByEmail: {'bram@example.com': 'geheim123'},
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

        // Empty submit triggers Dutch validation errors
        await tester.tap(find.byKey(const Key('login-submit')));
        await tester.pumpAndSettle();
        expect(find.text('Vul je e-mailadres in.'), findsOneWidget);
        expect(find.text('Vul je wachtwoord in.'), findsOneWidget);

        // Wrong password shows Dutch rejection
        await tester.enterText(
          find.byKey(const Key('login-email')),
          'bram@example.com',
        );
        await tester.enterText(
          find.byKey(const Key('login-password')),
          'fout',
        );
        await tester.tap(find.byKey(const Key('login-submit')));
        await tester.pumpAndSettle();
        expect(
          find.text('Onjuist e-mailadres of wachtwoord.'),
          findsOneWidget,
        );

        // Valid credentials sign in to Dashboard
        await tester.enterText(
          find.byKey(const Key('login-password')),
          'geheim123',
        );
        await tester.tap(find.byKey(const Key('login-submit')));
        await tester.pumpAndSettle();
        expect(find.text('Lunchbalans'), findsOneWidget);
      },
    );

    testWidgets(
      'renders without overflow at 400x800 and 1200x800 in both light and dark modes',
      (tester) async {
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

        for (final size in const [Size(400, 800), Size(1200, 800)]) {
          for (final brightness in const [Brightness.light, Brightness.dark]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            tester.platformDispatcher.platformBrightnessTestValue = brightness;

            final prefs = await createPrefs();
            final repo = InMemoryTrekTrackRepository(members: [bram]);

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

            // Also verify no overflow when validation errors are visible
            await tester.ensureVisible(find.byKey(const Key('login-submit')));
            await tester.tap(find.byKey(const Key('login-submit')));
            await tester.pumpAndSettle();

            expect(
              tester.takeException(),
              isNull,
              reason: 'No overflow at $size in $brightness',
            );
          }
        }
      },
    );
  });
}
