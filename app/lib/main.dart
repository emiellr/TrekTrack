import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/pocketbase_trektrack_repository.dart';
import 'state/providers.dart';

const String _pbAuthStorageKey = 'trektrack_pb_auth';
const String _defaultPocketBaseUrl = String.fromEnvironment(
  'POCKETBASE_URL',
  defaultValue: 'http://127.0.0.1:8090',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final authStore = AsyncAuthStore(
    save: (data) async => prefs.setString(_pbAuthStorageKey, data),
    initial: prefs.getString(_pbAuthStorageKey),
    clear: () async => prefs.remove(_pbAuthStorageKey),
  );
  final pb = PocketBase(_defaultPocketBaseUrl, authStore: authStore);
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
