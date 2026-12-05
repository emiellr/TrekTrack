import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/file_downloader.dart';
import '../data/receipt_photo_picker.dart';
import '../data/trektrack_repository.dart';
import '../domain/fruit_reimbursement.dart';
import '../domain/lunch_statistics.dart';
import '../domain/member.dart';
import '../domain/month_key.dart';
import '../domain/payer_selection.dart';
import '../domain/receipt.dart';
import '../domain/settlement.dart';

const String _themeModeStorageKey = 'trektrack_theme_mode';

final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

final nowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final fileDownloaderProvider = Provider<FileDownloader>((ref) {
  return createPlatformFileDownloader();
});

final receiptPhotoPickerProvider = Provider<ReceiptPhotoPicker>((ref) {
  return createPlatformReceiptPhotoPicker();
});

final trekTrackRepositoryProvider = Provider<TrekTrackRepository>((ref) {
  throw UnimplementedError('trekTrackRepositoryProvider must be overridden');
});

enum AuthStatus { loading, unauthenticated, authenticated }

class AuthState {
  const AuthState({
    required this.status,
    this.member,
    this.error,
    this.isSubmitting = false,
  });

  const AuthState.loading() : this(status: AuthStatus.loading);

  const AuthState.unauthenticated({String? error, bool isSubmitting = false})
      : this(
          status: AuthStatus.unauthenticated,
          error: error,
          isSubmitting: isSubmitting,
        );

  const AuthState.authenticated(Member member)
      : this(status: AuthStatus.authenticated, member: member);

  final AuthStatus status;
  final Member? member;
  final String? error;
  final bool isSubmitting;
}

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._repository) : super(const AuthState.loading()) {
    restoreSession();
  }

  final TrekTrackRepository _repository;

  Future<void> restoreSession() async {
    try {
      final member = await _repository.restoreSession();
      if (!mounted) return;
      if (member != null) {
        state = AuthState.authenticated(member);
      } else {
        state = const AuthState.unauthenticated();
      }
    } catch (_) {
      if (!mounted) return;
      state = const AuthState.unauthenticated();
    }
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    state = const AuthState.unauthenticated(isSubmitting: true);
    try {
      final member = await _repository.signIn(
        email: email.trim(),
        password: password,
      );
      if (!mounted) return;
      state = AuthState.authenticated(member);
    } on AuthException catch (e) {
      if (!mounted) return;
      state = AuthState.unauthenticated(error: e.message);
    } catch (_) {
      if (!mounted) return;
      state = const AuthState.unauthenticated(
        error: 'Inloggen mislukt. Probeer het opnieuw.',
      );
    }
  }

  Future<void> signOut() async {
    await _repository.signOut();
    if (!mounted) return;
    state = const AuthState.unauthenticated();
  }
}

final authStateProvider =
    StateNotifierProvider<AuthController, AuthState>((ref) {
  final repository = ref.watch(trekTrackRepositoryProvider);
  return AuthController(repository);
});

/// Emits a strictly increasing tick whenever backend realtime notifications
/// arrive (PocketBase SSE on `receipts`) while authenticated; empty when signed out.
final StreamProvider<int> balanceChangesProvider = StreamProvider<int>((ref) {
  final auth = ref.watch(authStateProvider);
  if (auth.status != AuthStatus.authenticated) {
    return const Stream<int>.empty();
  }
  final repository = ref.watch(trekTrackRepositoryProvider);
  var tick = 0;
  return repository.watchBalanceChanges().map((_) => ++tick);
});

Future<T> _authenticatedLiveQuery<T>(
  Ref ref, {
  required T unauthenticatedValue,
  required Future<T> Function(TrekTrackRepository repository) fetch,
}) async {
  final auth = ref.watch(authStateProvider);
  if (auth.status != AuthStatus.authenticated) {
    return unauthenticatedValue;
  }
  ref.listen<AsyncValue<int>>(balanceChangesProvider, (_, next) {
    if (next is AsyncData<int>) {
      ref.invalidateSelf();
    }
  });
  final repository = ref.watch(trekTrackRepositoryProvider);
  return fetch(repository);
}

final FutureProvider<List<Member>> activeMembersProvider =
    FutureProvider<List<Member>>((ref) {
  return _authenticatedLiveQuery(
    ref,
    unauthenticatedValue: const [],
    fetch: (repository) async {
      final members = await repository.listActiveMembers();
      return List<Member>.from(members)..sort(compareMembersForPayerTurn);
    },
  );
});

final FutureProvider<List<Member>> allMembersProvider =
    FutureProvider<List<Member>>((ref) {
  return _authenticatedLiveQuery(
    ref,
    unauthenticatedValue: const [],
    fetch: (repository) async {
      final members = await repository.listAllMembers();
      return List<Member>.from(members)
        ..sort((a, b) {
          if (a.archived != b.archived) return a.archived ? 1 : -1;
          final nameCmp = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          return nameCmp != 0 ? nameCmp : a.id.compareTo(b.id);
        });
    },
  );
});

final FutureProvider<List<Receipt>> receiptsProvider =
    FutureProvider<List<Receipt>>((ref) {
  return _authenticatedLiveQuery(
    ref,
    unauthenticatedValue: const [],
    fetch: (repository) => repository.listReceipts(),
  );
});

final receiptDetailProvider =
    FutureProvider.family<Receipt?, String>((ref, receiptId) {
  return _authenticatedLiveQuery(
    ref,
    unauthenticatedValue: null,
    fetch: (repository) => repository.getReceipt(receiptId),
  );
});

final FutureProvider<List<Settlement>> settlementsProvider =
    FutureProvider<List<Settlement>>((ref) {
  return _authenticatedLiveQuery(
    ref,
    unauthenticatedValue: const [],
    fetch: (repository) => repository.listSettlements(),
  );
});

final monthlyFruitSummariesProvider =
    FutureProvider.family<List<MonthlyFruitSummary>, MonthKey>((ref, month) {
  return _authenticatedLiveQuery(
    ref,
    unauthenticatedValue: const [],
    fetch: (repository) => repository.listMonthlyFruitSummaries(month),
  );
});

final monthlyFruitReceiptsProvider =
    FutureProvider.family<List<Receipt>, MonthKey>((ref, month) {
  return _authenticatedLiveQuery(
    ref,
    unauthenticatedValue: const [],
    fetch: (repository) async {
      final receipts = await repository.listReceipts(month: month);
      return receipts.where((r) => r.fruitCents > 0).toList();
    },
  );
});

final FutureProvider<LunchStatistics> lunchStatisticsProvider =
    FutureProvider<LunchStatistics>((ref) {
  return _authenticatedLiveQuery(
    ref,
    unauthenticatedValue: const LunchStatistics.empty(),
    fetch: (repository) => repository.getLunchStatistics(),
  );
});

class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController(this._prefs) : super(_loadInitial(_prefs));

  final SharedPreferences? _prefs;

  static ThemeMode _loadInitial(SharedPreferences? prefs) {
    final saved = prefs?.getString(_themeModeStorageKey);
    return switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> toggle(Brightness currentBrightness) async {
    final next =
        currentBrightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    state = next;
    await _prefs?.setString(_themeModeStorageKey, next.name);
  }
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeController, ThemeMode>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return ThemeModeController(prefs);
});
