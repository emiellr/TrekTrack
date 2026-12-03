import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../domain/receipt.dart';
import '../state/providers.dart';
import '../ui/screens/dashboard_screen.dart';
import '../ui/screens/history_screen.dart';
import '../ui/screens/login_screen.dart';
import '../ui/screens/new_receipt_screen.dart';
import '../ui/screens/placeholder_screen.dart';
import '../ui/screens/receipt_detail_screen.dart';
import '../ui/shell/app_shell.dart';

class _AuthRouterRefresh extends ChangeNotifier {
  _AuthRouterRefresh(Ref ref) {
    _sub = ref.listen<AuthState>(
      authStateProvider,
      (_, _) => notifyListeners(),
    );
  }

  late final ProviderSubscription<AuthState> _sub;

  @override
  void dispose() {
    _sub.close();
    super.dispose();
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshListenable = _AuthRouterRefresh(ref);
  ref.onDispose(refreshListenable.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);
      final location = state.matchedLocation;

      if (auth.status == AuthStatus.loading) {
        return location == '/laden' ? null : '/laden';
      }

      if (auth.status == AuthStatus.unauthenticated) {
        return location == '/login' ? null : '/login';
      }

      if (location == '/login' || location == '/laden') {
        return '/';
      }

      if (location == '/beheer' && !(auth.member?.isAdmin ?? false)) {
        return '/';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/laden',
        builder: (context, state) => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/bonnetje/nieuw',
        builder: (context, state) => NewReceiptScreen(
          prefill: state.extra is ReceiptPrefill
              ? state.extra! as ReceiptPrefill
              : null,
        ),
      ),
      GoRoute(
        path: '/geschiedenis/:id',
        builder: (context, state) => ReceiptDetailScreen(
          receiptId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/geschiedenis/:id/bewerken',
        builder: (context, state) => NewReceiptScreen(
          editingReceiptId: state.pathParameters['id']!,
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(
          location: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/geschiedenis',
            builder: (context, state) => const HistoryScreen(),
          ),
          GoRoute(
            path: '/fruit',
            builder: (context, state) => const PlaceholderScreen(
              title: 'Fruit',
              description:
                  'Hier verschijnt binnenkort het maandoverzicht voor kantoorfruit.',
            ),
          ),
          GoRoute(
            path: '/beheer',
            builder: (context, state) => const PlaceholderScreen(
              title: 'Beheer',
              description:
                  'Hier beheren beheerders binnenkort leden en verrekeningen.',
            ),
          ),
        ],
      ),
    ],
  );
});
