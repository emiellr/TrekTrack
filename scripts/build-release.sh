#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="${VERSION:-$(git describe --tags --always --dirty 2>/dev/null || echo dev)}"
TARGET_GOOS="${GOOS:-$(go env GOOS)}"
TARGET_GOARCH="${GOARCH:-$(go env GOARCH)}"
OUT_DIR="${OUT_DIR:-dist}"
SKIP_FLUTTER_BUILD="${SKIP_FLUTTER_BUILD:-0}"

if [[ "$SKIP_FLUTTER_BUILD" != "1" ]]; then
  echo "==> Building Flutter Web frontend..."
  (
    cd app
    flutter pub get
    if [[ -n "${POCKETBASE_URL:-}" ]]; then
      flutter build web --release --dart-define="POCKETBASE_URL=${POCKETBASE_URL}"
    else
      flutter build web --release
    fi
  )
fi

if [[ ! -f "app/build/web/index.html" ]]; then
  echo "Error: app/build/web/index.html not found. Run without SKIP_FLUTTER_BUILD=1." >&2
  exit 1
fi

echo "==> Staging Flutter Web assets into webdist/..."
mkdir -p webdist
touch webdist/.gitkeep
find webdist -mindepth 1 ! -name '.gitkeep' -delete
cp -R app/build/web/. webdist/
rm -f webdist/.last_build_id

if [[ ! -f "webdist/index.html" ]]; then
  echo "Error: webdist/index.html missing after staging." >&2
  exit 1
fi

BIN_NAME="trektrack"
if [[ "$TARGET_GOOS" == "windows" ]]; then
  BIN_NAME="trektrack.exe"
fi

mkdir -p "$OUT_DIR"
OUT_PATH="${OUT_DIR}/${BIN_NAME}"

echo "==> Building Go single binary (${TARGET_GOOS}/${TARGET_GOARCH}, version ${VERSION})..."
CGO_ENABLED=0 GOOS="$TARGET_GOOS" GOARCH="$TARGET_GOARCH" \
  go build \
  -trimpath \
  -ldflags="-s -w -X main.version=${VERSION}" \
  -o "$OUT_PATH" \
  ./cmd/trektrack

ls -lh "$OUT_PATH"
echo "Done: ${OUT_PATH}"
