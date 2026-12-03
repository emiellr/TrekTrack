# 01: Walking Skeleton — Auth, Navigation Shell, and Member List

**What to build:** Bootstrap the TrekTrack monorepo with a Flutter Web frontend and a PocketBase backend so a `Member` can sign in with email and password, navigate a Dutch responsive Material 3 shell (mobile-first PWA + desktop rail, light/dark mode), and see the list of active `Member`s each showing a €0,00 `Lunch Balance`. Public self-registration is disabled so only `Admin`s can create accounts. Both the PocketBase HTTP API test harness and the Flutter repository-seam widget test harness run green.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Monorepo initialized with separate Flutter Web app and PocketBase backend with version-controlled `pb_migrations`
- [ ] `Member` accounts support `member` and `admin` roles; public self-registration is disabled at the API level
- [ ] Unauthenticated visitors are redirected to a Dutch email/password login screen; signed-in `Member`s can log out and stay logged in across page reloads
- [ ] Authenticated shell renders in Dutch with Material 3 light/dark mode, PWA manifest, bottom navigation on mobile, and navigation rail on desktop
- [ ] Dashboard loads and displays active `Member`s from PocketBase with €0,00 `Lunch Balance`
- [ ] PocketBase HTTP API test suite verifies auth, role enforcement, and disabled self-registration against an ephemeral PocketBase instance
- [ ] Flutter widget tests verify login, logout, and rendering the `Member` list against an in-memory repository fake
