#!/usr/bin/env bash
# packaging/build-rpm.sh - build noarch .rpm for Fedora, RHEL, Rocky, openSUSE

set -u

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../src/core/version.sh
. "$APP_DIR/src/core/version.sh"

PKG="$APP_PKG"
BUILD_DIR="$APP_DIR/build"
RPM_TOP="$BUILD_DIR/rpmbuild"
TARBALL="$BUILD_DIR/${PKG}-${APP_VERSION}.tar.gz"

if ! command -v rpmbuild >/dev/null 2>&1; then
  printf 'rpmbuild not found.\n' >&2
  printf 'Install rpm-build on Fedora/RHEL (sudo dnf install rpm-build) or rpm on Debian/Ubuntu.\n' >&2
  exit 1
fi

bash "$APP_DIR/packaging/build-tarball.sh" || exit 1

rm -rf "$RPM_TOP"
mkdir -p "$RPM_TOP"/{BUILD,RPMS,SOURCES,SPECS,SRPMS}
cp "$TARBALL" "$RPM_TOP/SOURCES/"
cp "$APP_DIR/packaging/escape-terminal.spec" "$RPM_TOP/SPECS/"

rpmbuild \
  --define "_topdir $RPM_TOP" \
  --define "_version $APP_VERSION" \
  -bb "$RPM_TOP/SPECS/escape-terminal.spec" || exit 1

find "$RPM_TOP/RPMS" -name '*.rpm' -exec cp {} "$BUILD_DIR/" \;

printf 'Built RPM package(s) in %s\n' "$BUILD_DIR"
