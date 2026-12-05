# TrekTrack

[![Latest Release](https://img.shields.io/github/v/release/emiellr/TrekTrack?color=FAB50A&labelColor=080B13)](https://github.com/emiellr/TrekTrack/releases)
[![Release Workflow](https://github.com/emiellr/TrekTrack/actions/workflows/release.yml/badge.svg)](https://github.com/emiellr/TrekTrack/actions/workflows/release.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-008847.svg)](LICENSE)

A self-hosted, Dutch mobile-first web app (PWA) for teams that share daily grocery lunch runs — keeping fair rotating **Lunch Balances**, splitting receipts with optional **Personal Extras**, and tracking claimable office **Fruit Reimbursements** separately.

TrekTrack pairs a **Flutter Web** frontend with a **PocketBase** backend and ships as a **single self-contained static binary** with the web app, SQLite database engine, migrations, and server-side hooks embedded.

> [!NOTE]
> **AI Disclosure:** This software was built with AI assistance using **Google Gemini 4 Neon** via **AGY CLI**, alongside **Matt Pocock's skills suite**. All code was reviewed, audited, and verified against the full Flutter, PocketBase, and Go test suites.

---

## Features

- **Fair rotating Lunch Balances** — Zero-sum net balances (integer-cent math) mean new Members, part-timers, and colleagues returning from vacation always start fair. Tap today's **Participants** on the Dashboard to see who is next to pay (*Aan de beurt*) and jump straight into a prefilled Receipt.
- **Fast checkout Receipt entry** — Enter a **Receipt Total** and optional **Fruit Total**, split the remaining **Shared Pool** equally across Participants, assign optional **Personal Extras** or **Receipt Items**, and attach a receipt photo right from your phone.
- **Separated office Fruit Reimbursements** — Fruit Totals are excluded from Lunch Balances and grouped monthly per Member, with one-click CSV export, photo preview/download, and Admin reimbursement tracking that automatically locks reimbursed Receipts against accidental edits.
- **Team administration & Settlements** — Admins can add or archive Members (preserving historical Receipts), manage roles, and record manual **Settlements** for opening balances or offboarding.
- **Realtime updates & editorial UI** — Live balance updates via PocketBase SSE, responsive mobile checkout + desktop horizontal header layout, automatic light & dark mode following OS preference (with persisted toggle), and locally bundled offline fonts.
- **Single-binary self-hosting** — One static Go binary (`CGO_ENABLED=0`, pure-Go SQLite) with zero external runtime dependencies.

---

## Quick Start

Download the latest archive for your platform (`linux/amd64`, `linux/arm64`, `darwin/amd64`, `darwin/arm64`, or `windows/amd64`) from [GitHub Releases](https://github.com/emiellr/TrekTrack/releases), extract it, and run:

```bash
./trektrack serve --http=0.0.0.0:8090
```

- **App**: `http://localhost:8090` (release builds automatically connect to the same origin they are served from)
- **PocketBase Admin UI**: `http://localhost:8090/_/`
- **Data directory**: SQLite database and uploaded receipt photos live in `pb_data/` (override with `--dir=/path/to/pb_data`)

To create the initial PocketBase superuser before starting:

```bash
./trektrack superuser upsert admin@example.com 'StrongPassword123!'
```

---

## Architecture & Repository Layout

| Path | Description |
| --- | --- |
| [`app/`](app/) | Dutch mobile-first **Flutter Web** PWA (`material_ui`, Riverpod, GoRouter, locally bundled Plus Jakarta Sans) |
| [`backend/`](backend/) | **PocketBase** JS migrations (`pb_migrations/`), server-side hooks enforcing zero-sum splits & locks (`pb_hooks/`), and Bun integration tests |
| [`cmd/trektrack/`](cmd/trektrack/) | Go wrapper embedding the compiled Flutter Web bundle, migrations, and hooks into one binary |
| [`docs/adr/`](docs/adr/) | Architecture Decision Records |
| [`GLOSSARY.md`](GLOSSARY.md) | Ubiquitous domain vocabulary |

---

## Local Development

Prerequisites: **Flutter** (stable, Dart `^3.14.0`), **Go** (`1.27+`), and **Bun** (for backend integration tests).

- **Backend**: Run PocketBase against `backend/pb_migrations` and `backend/pb_hooks`, and run the integration suite:
  ```bash
  cd backend && bun test
  ```
- **Frontend**: See [`app/README.md`](app/README.md) (`POCKETBASE_URL` defaults to `http://127.0.0.1:8090` in debug mode):
  ```bash
  cd app && flutter run -d chrome
  cd app && flutter analyze && flutter test
  ```
- **Go single-binary wrapper tests**:
  ```bash
  go test ./...
  ```

---

## Building & Releasing

### Build a single binary locally

```bash
./scripts/build-release.sh
```

This builds `app/` for web release, stages the assets into `webdist/`, and compiles a static single binary to `dist/trektrack`.

Optional environment variables:

| Variable | Description |
| --- | --- |
| `VERSION` | Version string reported by `./trektrack --version` (defaults to `git describe`) |
| `GOOS` / `GOARCH` | Cross-compile target (uses pure-Go SQLite with `CGO_ENABLED=0`) |
| `POCKETBASE_URL` | Override the API origin baked into the Flutter bundle (omit for automatic same-origin detection) |
| `SKIP_FLUTTER_BUILD=1` | Reuse an existing `app/build/web/` build |

### Cut a multi-platform GitHub Release

Push a `v*` tag to trigger [`.github/workflows/release.yml`](.github/workflows/release.yml):

```bash
git tag -s v1.1.0 -m "Release v1.1.0"
git push origin v1.1.0
```

The workflow runs `flutter analyze` and `flutter test`, builds the web bundle, verifies the compiled single binary with `go test ./...` and the backend `bun test` suite, cross-compiles all 5 platform archives, and publishes them alongside `checksums.txt` to [GitHub Releases](https://github.com/emiellr/TrekTrack/releases). Dry-run artifact builds can also be triggered manually via **Actions → Release → Run workflow**.

---

## License

MIT — see [LICENSE](LICENSE).
