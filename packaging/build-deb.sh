#!/usr/bin/env bash
# packaging/build-deb.sh - build per-architecture .deb packages
#
# Builds native-architecture Debian packages (amd64, arm64, armhf, i386,
# riscv64, ppc64el, s390x) for Ubuntu, Debian, Kali Linux, and Mint.
#
# Usage:
#   bash packaging/build-deb.sh                 # host architecture
#   bash packaging/build-deb.sh --arch arm64    # specific architecture
#   bash packaging/build-deb.sh --all-arches    # all supported architectures

set -u

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../src/core/version.sh
. "$APP_DIR/src/core/version.sh"

PKG="$APP_PKG"
SUPPORTED_ARCHES="amd64 arm64 armhf i386 riscv64 ppc64el s390x"
MAINTAINER="${PKG_MAINTAINER:-Escape Terminal Maintainers <escape-terminal@covipel.dev>}"
BUILD_DIR="$APP_DIR/build"
TARGET_ARCHES=""

usage() {
  cat <<EOF
Usage: bash packaging/build-deb.sh [options]

Options:
  --arch ARCH     build for one Debian architecture (default: host arch)
  --all-arches    build separate .deb packages for: $SUPPORTED_ARCHES
  -h, --help      show this help
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --arch)
      shift
      TARGET_ARCHES="${1:-}"
      [ -z "$TARGET_ARCHES" ] && { printf 'Error: --arch needs a value.\n' >&2; exit 1; }
      ;;
    --all-arches)
      TARGET_ARCHES="$SUPPORTED_ARCHES"
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      printf 'Unknown option: %s\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
  shift
done

if ! command -v dpkg-deb >/dev/null 2>&1; then
  printf 'dpkg-deb not found.\n' >&2
  printf 'Build .deb packages on Debian, Ubuntu, or Kali.\n' >&2
  exit 1
fi

if [ -z "$TARGET_ARCHES" ]; then
  if command -v dpkg >/dev/null 2>&1; then
    TARGET_ARCHES="$(dpkg --print-architecture)"
  else
    TARGET_ARCHES="amd64"
  fi
fi

build_one_arch() {
  local arch="$1"
  local stage="$BUILD_DIR/${PKG}_${APP_VERSION}_${arch}"
  local deb="$BUILD_DIR/${PKG}_${APP_VERSION}_${arch}.deb"

  rm -rf "$stage"
  mkdir -p "$stage/DEBIAN"

  bash "$APP_DIR/install.sh" --prefix /usr --destdir "$stage"

  if [ -f "$stage/usr/share/man/man6/${PKG}.6" ]; then
    gzip -9n "$stage/usr/share/man/man6/${PKG}.6"
  fi

  {
    printf '%s (%s) stable; urgency=medium\n\n' "$PKG" "$APP_VERSION"
    printf '  * Release %s.\n\n' "$APP_VERSION"
    printf ' -- %s  %s\n' "$MAINTAINER" "$(date -u -R 2>/dev/null || date -u '+%a, %d %b %Y %H:%M:%S +0000')"
  } | gzip -9n > "$stage/usr/share/doc/$PKG/changelog.Debian.gz"

  cat > "$stage/DEBIAN/control" <<EOF
Package: $PKG
Version: $APP_VERSION
Section: games
Priority: optional
Architecture: $arch
Depends: bash (>= 4.0), coreutils, grep, findutils, diffutils
Maintainer: $MAINTAINER
Description: terminal escape-room puzzle game written in bash
 Five rooms with five levels each. Every level hides a code inside a
 disposable sandbox folder; solve it using real shell commands and
 unlock the door.
 .
 Uses pure bash and standard Unix tools with adaptive UTF-8 and ANSI
 terminal graphics.
EOF

  chmod -R go-w "$stage"
  chmod 755 "$stage/DEBIAN"
  chmod 644 "$stage/DEBIAN/control"

  if ! dpkg-deb --build --root-owner-group "$stage" "$deb" 2>/dev/null; then
    rm -f "$deb"
    dpkg-deb --build "$stage" "$deb" || return 1
  fi

  rm -rf "$stage"
  printf 'Built %s\n' "$deb"
}

for arch in $TARGET_ARCHES; do
  build_one_arch "$arch" || exit 1
done
