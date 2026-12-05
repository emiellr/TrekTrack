import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trektrack/app.dart';
import 'package:trektrack/domain/member.dart';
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
  final oud = Member(
    id: 'm3',
    name: 'Oud Collega',
    email: 'oud@example.com',
    role: MemberRole.member,
    archived: true,
    balanceCents: 0,
  );

  testWidgets(
    'unauthenticated visitor sees Dutch login screen, rejects bad password, and can sign in',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        passwordsByEmail: {'bram@example.com': 'geheim123'},
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Redirected to Dutch login screen (no self-registration)
      expect(find.text('Log in met je account'), findsOneWidget);
      expect(find.text('Inloggen'), findsWidgets);
      expect(find.text('Registreren'), findsNothing);

      // Invalid credentials show Dutch error
      await tester.enterText(find.byKey(const Key('login-email')), 'bram@example.com');
      await tester.enterText(find.byKey(const Key('login-password')), 'fout');
      await tester.tap(find.byKey(const Key('login-submit')));
      await tester.pumpAndSettle();

      expect(find.text('Onjuist e-mailadres of wachtwoord.'), findsOneWidget);

      // Valid credentials navigate to Dashboard
      await tester.enterText(find.byKey(const Key('login-password')), 'geheim123');
      await tester.tap(find.byKey(const Key('login-submit')));
      await tester.pumpAndSettle();

      expect(find.text('Dashboard'), findsWidgets);
    },
  );

  testWidgets(
    'dashboard displays active members with € 0,00 balance and excludes archived members',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [bram, anna, oud],
        initialSession: bram,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Lunchbalans'), findsOneWidget);
      expect(find.text('Anna Admin'), findsOneWidget);
      expect(find.text('Bram Bakker'), findsOneWidget);
      expect(find.text('Oud Collega'), findsNothing);
      expect(find.text('€ 0,00'), findsNWidgets(2));
    },
  );

  testWidgets(
    'signed-in member restores session and can log out back to login screen',
    (tester) async {
      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        initialSession: anna,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Session restored straight to Dashboard
      expect(find.text('Lunchbalans'), findsOneWidget);

      // Tap logout button
      await tester.tap(find.byKey(const Key('logout-button')));
      await tester.pumpAndSettle();

      expect(find.text('Inloggen'), findsWidgets);
      expect(repo.currentMember, isNull);
    },
  );

  testWidgets(
    'mobile shell renders flat top bar with wordmark, hairline-bordered bottom navigation, amber pill CTAs on Dashboard and History, hides Beheer for regular member, and toggles dark mode',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final memberRepo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        initialSession: bram,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(memberRepo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Flat top bar with lowercase trektrack wordmark & utility buttons
      expect(find.text('trektrack'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Beheer'), findsNothing);

      // Zero-elevation hairline-bordered bottom NavigationBar
      final navBarBorder = tester.widget<DecoratedBox>(
        find.byKey(const Key('mobile-bottom-nav-border')),
      );
      final navDecoration = navBarBorder.decoration as BoxDecoration;
      expect(navDecoration.border, isA<Border>());
      expect((navDecoration.border! as Border).top.width, 1);

      // Dashboard mobile golden-amber pill CTA
      final dashboardFab = tester.widget<FloatingActionButton>(
        find.byKey(const Key('new-receipt-button')),
      );
      expect(dashboardFab.backgroundColor, const Color(0xFFFAB50A));
      expect(dashboardFab.foregroundColor, const Color(0xFF080B13));
      expect(dashboardFab.elevation, 0);
      expect(dashboardFab.shape, isA<StadiumBorder>());

      // Navigate to History via bottom NavigationBar -> History amber pill CTA
      await tester.tap(find.text('Geschiedenis'));
      await tester.pumpAndSettle();
      final historyFab = tester.widget<FloatingActionButton>(
        find.byKey(const Key('history-new-receipt-button')),
      );
      expect(historyFab.backgroundColor, const Color(0xFFFAB50A));
      expect(historyFab.foregroundColor, const Color(0xFF080B13));
      expect(historyFab.elevation, 0);
      expect(historyFab.shape, isA<StadiumBorder>());

      // Tapping mobile wordmark returns to Dashboard
      await tester.tap(find.text('trektrack'));
      await tester.pumpAndSettle();
      expect(find.text('Lunchbalans'), findsOneWidget);

      // Toggle dark mode
      await tester.tap(find.byKey(const Key('theme-toggle')));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Lichte modus'), findsOneWidget);
      expect(find.byTooltip('Donkere modus'), findsNothing);
      expect(
        Theme.of(tester.element(find.byKey(const Key('theme-toggle'))))
            .brightness,
        Brightness.dark,
      );
    },
  );

  testWidgets(
    'desktop shell renders flat editorial horizontal header with wordmark, inline nav links, Admin-only Beheer, and header Nieuw bonnetje CTA',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final adminRepo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        initialSession: anna,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(adminRepo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Neither NavigationRail nor bottom NavigationBar is rendered on desktop
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);

      // Bold lowercase trektrack wordmark & inline nav links (including Admin-only Beheer)
      expect(find.text('trektrack'), findsOneWidget);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Geschiedenis'), findsOneWidget);
      expect(find.text('Fruit'), findsOneWidget);
      expect(find.text('Beheer'), findsOneWidget);
      expect(find.byKey(const Key('theme-toggle')), findsOneWidget);
      expect(find.byKey(const Key('logout-button')), findsOneWidget);

      // Header Nieuw bonnetje CTA is a FilledButton and navigates from any top-level screen
      await tester.tap(find.text('Fruit'));
      await tester.pumpAndSettle();

      final headerCta = find.byKey(const Key('new-receipt-button'));
      expect(headerCta, findsOneWidget);
      expect(tester.widget(headerCta), isA<FilledButton>());

      // Clicking the trektrack wordmark navigates back to Dashboard
      await tester.tap(find.text('trektrack'));
      await tester.pumpAndSettle();
      expect(find.text('Lunchbalans'), findsOneWidget);

      // Tapping header Nieuw bonnetje opens the new receipt screen
      await tester.tap(headerCta);
      await tester.pumpAndSettle();
      expect(find.text('Nieuw bonnetje'), findsOneWidget);
    },
  );

  testWidgets(
    'desktop shell hides Beheer for regular member and fits cleanly at 840px breakpoint',
    (tester) async {
      tester.view.physicalSize = const Size(840, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final memberRepo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        initialSession: bram,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(memberRepo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('trektrack'), findsOneWidget);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Geschiedenis'), findsOneWidget);
      expect(find.text('Fruit'), findsOneWidget);
      expect(find.text('Beheer'), findsNothing);
      expect(find.byKey(const Key('new-receipt-button')), findsOneWidget);
    },
  );

  testWidgets(
    'desktop shell centers content inside ~920px editorial column and suppresses duplicate floating Nieuw bonnetje buttons on Dashboard and History',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        initialSession: anna,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(repo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Dashboard: no FloatingActionButton, only header Nieuw bonnetje CTA
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('Nieuw bonnetje'), findsOneWidget);

      // Content column is constrained to ~920px and horizontally centered in 1200px
      final dashboardColumnRect =
          tester.getRect(find.byKey(const Key('desktop-content-column')));
      final innerDashboardScaffold = find.descendant(
        of: find.byKey(const Key('desktop-content-column')),
        matching: find.byType(Scaffold),
      );
      final innerRect = tester.getRect(innerDashboardScaffold);
      expect(innerRect.width, lessThanOrEqualTo(920));
      expect(innerRect.width, greaterThanOrEqualTo(880));
      expect(
        innerRect.center.dx,
        moreOrLessEquals(dashboardColumnRect.center.dx, epsilon: 1.0),
      );

      // Navigate to History: no FloatingActionButton, only header Nieuw bonnetje CTA
      await tester.tap(find.text('Geschiedenis'));
      await tester.pumpAndSettle();

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byKey(const Key('history-new-receipt-button')), findsNothing);
      expect(find.text('Nieuw bonnetje'), findsOneWidget);

      // Header Nieuw bonnetje still works from History
      await tester.tap(find.byKey(const Key('new-receipt-button')));
      await tester.pumpAndSettle();
      expect(find.text('Nieuw bonnetje'), findsOneWidget);
    },
  );

  testWidgets(
    'desktop shell supports light and dark theme switching and fits all admin nav links at 840px',
    (tester) async {
      tester.view.physicalSize = const Size(840, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final adminRepo = InMemoryTrekTrackRepository(
        members: [anna, bram],
        initialSession: anna,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [trekTrackRepositoryProvider.overrideWithValue(adminRepo)],
          child: const TrekTrackApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Beheer'), findsOneWidget);

      // Light mode: structural primary pill is midnight ink (#080B13)
      final lightCta = tester.widget<FilledButton>(
        find.byKey(const Key('new-receipt-button')),
      );
      expect(
        lightCta.style?.backgroundColor?.resolve({}),
        const Color(0xFF080B13),
      );

      // Switch to dark mode via desktop header toggle
      await tester.tap(find.byKey(const Key('theme-toggle')));
      await tester.pumpAndSettle();

      expect(
        Theme.of(tester.element(find.byKey(const Key('theme-toggle'))))
            .brightness,
        Brightness.dark,
      );
      final darkCta = tester.widget<FilledButton>(
        find.byKey(const Key('new-receipt-button')),
      );
      expect(
        darkCta.style?.backgroundColor?.resolve({}),
        const Color(0xFFFFF4DF),
      );
    },
  );
}
