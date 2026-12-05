# TrekTrack

Mett's internal web app for tracking shared daily Albert Heijn lunch runs, maintaining fair rotating payment balances, and separating claimable office fruit expenses.

TrekTrack pairs a Dutch mobile-first **Flutter Web** frontend (`app/`) with a **PocketBase** backend (`backend/`) and can be shipped as a **single self-contained binary** (`cmd/trektrack/`) with the Flutter Web app, `pb_migrations`, and `pb_hooks` embedded.

## Running the single binary

Download the archive for your platform from [GitHub Releases](https://github.com/emiellr/TrekTrack/releases) (or build it locally), extract `trektrack`, and run:

```bash
./trektrack serve --http=0.0.0.0:8090
```

- Open `http://localhost:8090` for the TrekTrack app (in release builds, the frontend automatically connects to the same origin it is served from).
- Open `http://localhost:8090/_/` for the PocketBase Admin UI.
- Runtime state (SQLite database and uploaded receipt photos) is stored in `pb_data/` (override with `--dir=/path/to/pb_data`).
- Create the initial PocketBase superuser before starting if needed:

  ```bash
  ./trektrack superuser upsert admin@example.com 'StrongPassword123!'
  ```

## Building a single-binary release locally

Prerequisites: **Flutter** (stable, Dart `^3.14.0`) and **Go** (`1.27+`).

```bash
./scripts/build-release.sh
```

This builds `app/` for web release, stages the assets into `webdist/`, and compiles a static single binary to `dist/trektrack`.

Optional environment variables:
- `VERSION=v1.0.0` — version string reported by `./trektrack --version` (defaults to `git describe`)
- `GOOS=linux GOARCH=arm64` — cross-compile target (uses pure-Go SQLite with `CGO_ENABLED=0`)
- `POCKETBASE_URL=https://...` — override the API origin baked into the Flutter bundle (omit for automatic same-origin detection)
- `SKIP_FLUTTER_BUILD=1` — reuse an existing `app/build/web/` build

## Cutting a multi-platform GitHub Release

Push a `v*` tag to trigger [.github/workflows/release.yml](.github/workflows/release.yml):

```bash
git tag -s v1.0.0 -m "Release v1.0.0"
git push origin v1.0.0
```

The workflow tests Flutter, builds the web bundle, verifies the compiled single binary with both `go test ./...` and the backend `bun test` suite, cross-compiles binaries for `linux/amd64`, `linux/arm64`, `darwin/amd64`, `darwin/arm64`, and `windows/amd64`, and publishes the archives plus `checksums.txt` to GitHub Releases. You can also trigger dry-run artifact builds manually via **Actions → Release → Run workflow**.

## Local development

- **Backend**: run PocketBase against `backend/pb_migrations` and `backend/pb_hooks`, and test with `cd backend && bun test`.
- **Frontend**: see [app/README.md](app/README.md) (`cd app && flutter run -d chrome`). In debug mode, unset `POCKETBASE_URL` defaults to `http://127.0.0.1:8090`.
- **Go wrapper tests**: `go test ./...`
