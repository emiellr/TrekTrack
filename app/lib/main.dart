import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'config/pocketbase_url.dart';
import 'data/pocketbase_trektrack_repository.dart';
import 'state/providers.dart';

const String _pbAuthStorageKey = 'trektrack_pb_auth';
const String _configuredPocketBaseUrl = String.fromEnvironment(
  'POCKETBASE_URL',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final pocketBaseUrl = resolvePocketBaseUrl(
    configuredUrl: _configuredPocketBaseUrl,
    isWeb: kIsWeb,
    isReleaseMode: kReleaseMode,
    baseUri: Uri.base,
  );

  final prefs = await SharedPreferences.getInstance();
  final authStore = AsyncAuthStore(
    save: (data) async => prefs.setString(_pbAuthStorageKey, data),
    initial: prefs.getString(_pbAuthStorageKey),
    clear: () async => prefs.remove(_pbAuthStorageKey),
  );
  final pb = PocketBase(pocketBaseUrl, authStore: authStore);
  final repository = PocketBaseTrekTrackRepository(pb);

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        trekTrackRepositoryProvider.overrideWithValue(repository),
      ],
      child: const TrekTrackApp(),
    ),
  );
}
