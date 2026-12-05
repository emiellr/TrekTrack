# TrekTrack App (Flutter Web)

Dutch mobile-first PWA for Mett's shared lunch balances and office fruit reimbursements.

## Commands

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
flutter build web --release
```

In debug mode, `POCKETBASE_URL` defaults to `http://127.0.0.1:8090`. In release web builds, omitting `--dart-define=POCKETBASE_URL=...` automatically uses the current browser origin (`Uri.base.origin`) so the app works when embedded in the single-binary server. Pass `--dart-define=POCKETBASE_URL=https://...` to target a separate PocketBase host.
