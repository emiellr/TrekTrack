const String defaultLocalPocketBaseUrl = 'http://127.0.0.1:8090';

/// Resolves the PocketBase base URL for the Flutter client.
///
/// Priority:
/// 1. Explicit `--dart-define=POCKETBASE_URL=...` (when non-empty).
/// 2. Current browser origin (`Uri.base.origin`) in web release builds so a
///    single binary served from PocketBase works on any host/port/domain.
/// 3. Local PocketBase dev default (`http://127.0.0.1:8090`).
String resolvePocketBaseUrl({
  required String configuredUrl,
  required bool isWeb,
  required bool isReleaseMode,
  required Uri baseUri,
}) {
  final trimmed = configuredUrl.trim();
  if (trimmed.isNotEmpty) {
    return trimmed;
  }

  if (isWeb &&
      isReleaseMode &&
      (baseUri.scheme == 'http' || baseUri.scheme == 'https')) {
    return baseUri.origin;
  }

  return defaultLocalPocketBaseUrl;
}
