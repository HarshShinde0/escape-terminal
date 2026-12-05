#!/usr/bin/env bash
# packaging/build-tarball.sh - build portable .tar.gz and SHA256SUMS

set -u

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../src/core/version.sh
. "$APP_DIR/src/core/version.sh"

PKG="$APP_PKG"
BUILD_DIR="$APP_DIR/build"
STAGE="$BUILD_DIR/${PKG}-${APP_VERSION}"
TARBALL="$BUILD_DIR/${PKG}-${APP_VERSION}.tar.gz"

rm -rf "$STAGE"
mkdir -p "$STAGE"

for item in \
  escape-terminal \
  install.sh \
  Makefile \
  README.md \
  CHANGELOG.md \
  CONTRIBUTING.md \
  LICENSE \
  .editorconfig \
  src \
  docs \
  man \
  completions \
  tests; do
  if [ -e "$APP_DIR/$item" ]; then
    cp -R "$APP_DIR/$item" "$STAGE/"
  fi
done

chmod 755 "$STAGE/escape-terminal" "$STAGE/install.sh" "$STAGE/tests/run-tests.sh"

(
  cd "$BUILD_DIR" || exit 1
  tar -czf "${PKG}-${APP_VERSION}.tar.gz" "${PKG}-${APP_VERSION}"
  rm -rf "$STAGE"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "${PKG}-${APP_VERSION}.tar.gz" > SHA256SUMS
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "${PKG}-${APP_VERSION}.tar.gz" > SHA256SUMS
  fi
)

printf 'Built %s\n' "$TARBALL"
