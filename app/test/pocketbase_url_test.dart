import 'package:flutter_test/flutter_test.dart';
import 'package:trektrack/config/pocketbase_url.dart';

void main() {
  group('resolvePocketBaseUrl', () {
    test('uses explicit configured URL in both debug and release modes', () {
      expect(
        resolvePocketBaseUrl(
          configuredUrl: '  https://api.trektrack.example  ',
          isWeb: true,
          isReleaseMode: true,
          baseUri: Uri.parse('https://trektrack.example/#/dashboard'),
        ),
        'https://api.trektrack.example',
      );
      expect(
        resolvePocketBaseUrl(
          configuredUrl: 'http://10.0.0.5:8090',
          isWeb: true,
          isReleaseMode: false,
          baseUri: Uri.parse('http://localhost:54321/'),
        ),
        'http://10.0.0.5:8090',
      );
    });

    test('uses browser origin in web release mode when unset', () {
      expect(
        resolvePocketBaseUrl(
          configuredUrl: '',
          isWeb: true,
          isReleaseMode: true,
          baseUri: Uri.parse('https://trektrack.example.com:8443/sub/#/bonnetje'),
        ),
        'https://trektrack.example.com:8443',
      );
      expect(
        resolvePocketBaseUrl(
          configuredUrl: '   ',
          isWeb: true,
          isReleaseMode: true,
          baseUri: Uri.parse('http://192.168.1.20:8090/'),
        ),
        'http://192.168.1.20:8090',
      );
    });

    test('falls back to local PocketBase URL in web debug mode when unset', () {
      expect(
        resolvePocketBaseUrl(
          configuredUrl: '',
          isWeb: true,
          isReleaseMode: false,
          baseUri: Uri.parse('http://localhost:54321/'),
        ),
        defaultLocalPocketBaseUrl,
      );
    });

    test('falls back to local PocketBase URL for non-web or non-HTTP URIs', () {
      expect(
        resolvePocketBaseUrl(
          configuredUrl: '',
          isWeb: false,
          isReleaseMode: true,
          baseUri: Uri.parse('https://trektrack.example.com/'),
        ),
        defaultLocalPocketBaseUrl,
      );
      expect(
        resolvePocketBaseUrl(
          configuredUrl: '',
          isWeb: true,
          isReleaseMode: true,
          baseUri: Uri.parse('file:///home/user/index.html'),
        ),
        defaultLocalPocketBaseUrl,
      );
    });
  });
}
