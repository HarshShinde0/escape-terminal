#!/usr/bin/env bash
# packaging/build-rpm-repo.sh - build a DNF/YUM repository from built RPMs
#
# Usage:
#   bash packaging/build-rpm-repo.sh [--key KEYID] [--url REPO_URL] [--out DIR]

set -u

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../src/core/version.sh
. "$APP_DIR/src/core/version.sh"

PKG="$APP_PKG"
KEYID=""
REPO_URL="https://harshshinde0.github.io/${PKG}/rpm"
OUT="$APP_DIR/build/rpm-repo"
BUILD_DIR="$APP_DIR/build"

while [ $# -gt 0 ]; do
  case "$1" in
    --key)
      shift
      KEYID="${1:-}"
      ;;
    --url)
      shift
      REPO_URL="${1:-}"
      ;;
    --out)
      shift
      OUT="${1:-}"
      ;;
    *)
      printf 'Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
  shift
done

if ! command -v createrepo_c >/dev/null 2>&1 && ! command -v createrepo >/dev/null 2>&1; then
  printf 'Need createrepo_c (or createrepo) to index an RPM repository.\n' >&2
  exit 1
fi

rm -rf "$OUT"
mkdir -p "$OUT/packages"

found=0
for rpm_file in "${BUILD_DIR}/${PKG}-${APP_VERSION}-"*.noarch.rpm; do
  [ -f "$rpm_file" ] || continue
  cp "$rpm_file" "$OUT/packages/"
  found=1
done

if [ "$found" -eq 0 ]; then
  printf 'No RPM files found in %s. Run: make rpm\n' "$BUILD_DIR" >&2
  exit 1
fi

if command -v createrepo_c >/dev/null 2>&1; then
  createrepo_c "$OUT"
else
  createrepo "$OUT"
fi

if [ -n "$KEYID" ] && command -v gpg >/dev/null 2>&1; then
  if [ -n "${GPG_PASSPHRASE:-}" ]; then
    printf '%s\n' "$GPG_PASSPHRASE" | gpg --batch --yes --pinentry-mode loopback --passphrase-fd 0 --default-key "$KEYID" --detach-sign --armor "$OUT/repodata/repomd.xml"
  else
    gpg --batch --yes --default-key "$KEYID" --detach-sign --armor "$OUT/repodata/repomd.xml"
  fi
  gpg --armor --export "$KEYID" > "$OUT/key.asc"
  gpg_enabled=1
else
  gpg_enabled=0
fi

cat > "$OUT/${PKG}.repo" <<EOF
[${PKG}]
name=Escape Terminal
baseurl=${REPO_URL%/}
enabled=1
gpgcheck=${gpg_enabled}
repo_gpgcheck=${gpg_enabled}
$( [ "$gpg_enabled" -eq 1 ] && printf 'gpgkey=%s/key.asc\n' "${REPO_URL%/}" )
EOF

printf 'Built RPM repository in %s\n' "$OUT"
