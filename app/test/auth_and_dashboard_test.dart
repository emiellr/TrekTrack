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
    'mobile shell renders bottom navigation, hides Beheer for regular member, and toggles dark mode',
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

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Beheer'), findsNothing);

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
    'desktop shell renders navigation rail and shows Beheer for admin',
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

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Beheer'), findsOneWidget);
    },
  );
}
