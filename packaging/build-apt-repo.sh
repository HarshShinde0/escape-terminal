#!/usr/bin/env bash
# packaging/build-apt-repo.sh - build a multi-arch signed APT repository
#
# Indexes each per-architecture .deb found in build/ into its own
# dists/stable/main/binary-<arch>/Packages(.gz) index:
#   build/apt-repo/
#   ├── pool/main/e/escape-terminal/escape-terminal_<version>_<arch>.deb
#   ├── dists/stable/main/binary-<arch>/Packages(.gz)
#   ├── dists/stable/Release
#   ├── dists/stable/Release.gpg   (when signed)
#   ├── dists/stable/InRelease     (when signed)
#   └── key.asc                    (public key, when signed)
#
# Usage:
#   bash packaging/build-apt-repo.sh [--key KEYID] [--out DIR]

set -u

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../src/core/version.sh
. "$APP_DIR/src/core/version.sh"

PKG="$APP_PKG"
KEYID=""
OUT="$APP_DIR/build/apt-repo"
BUILD_DIR="$APP_DIR/build"

usage() {
  cat <<EOF
Usage: bash packaging/build-apt-repo.sh [options]

Options:
  --key KEYID    sign Release/InRelease with this GPG key
  --out DIR      output folder (default: build/apt-repo)
  -h, --help     show this help

Build .deb package(s) first with: make deb  (or make deb-all)
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --key)
      shift
      KEYID="${1:-}"
      ;;
    --out)
      shift
      OUT="${1:-}"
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

if ! command -v dpkg-scanpackages >/dev/null 2>&1 && ! command -v apt-ftparchive >/dev/null 2>&1; then
  printf 'Need dpkg-scanpackages (dpkg-dev) or apt-ftparchive.\n' >&2
  exit 1
fi

if [ -n "$KEYID" ] && ! command -v gpg >/dev/null 2>&1; then
  printf 'Signing needs gpg.\n' >&2
  exit 1
fi

POOL="$OUT/pool/main/e/$PKG"
DIST="$OUT/dists/stable"

rm -rf "$OUT"
mkdir -p "$POOL"

ARCHES=""
for deb_file in "$BUILD_DIR/${PKG}_${APP_VERSION}_"*.deb; do
  [ -f "$deb_file" ] || continue
  cp "$deb_file" "$POOL/"
  arch="${deb_file##*_}"
  arch="${arch%.deb}"
  ARCHES="$ARCHES $arch"
done
ARCHES="${ARCHES# }"

if [ -z "$ARCHES" ]; then
  printf 'No .deb packages found in %s.\nRun: make deb  (or make deb-all)\n' "$BUILD_DIR" >&2
  exit 1
fi

for arch in $ARCHES; do
  bin_dir="$DIST/main/binary-$arch"
  mkdir -p "$bin_dir"
  (
    cd "$OUT" || exit 1
    if command -v dpkg-scanpackages >/dev/null 2>&1; then
      dpkg-scanpackages --arch "$arch" pool/ > "dists/stable/main/binary-$arch/Packages"
    else
      apt-ftparchive --arch "$arch" packages pool/ > "dists/stable/main/binary-$arch/Packages"
    fi
  )
  gzip -9c "$bin_dir/Packages" > "$bin_dir/Packages.gz"
done

do_hash() {
  local name="$1" cmd="$2" f
  printf '%s:\n' "$name"
  while IFS= read -r f; do
    f="${f#./}"
    [ "$f" = "Release" ] && continue
    printf ' %s %s %s\n' "$("$cmd" "$f" | cut -d' ' -f1)" "$(wc -c < "$f")" "$f"
  done < <(find . -type f | sort)
}

(
  cd "$DIST" || exit 1
  {
    printf 'Origin: Escape Terminal\n'
    printf 'Label: Escape Terminal\n'
    printf 'Suite: stable\n'
    printf 'Codename: stable\n'
    printf 'Version: %s\n' "$APP_VERSION"
    printf 'Architectures: %s\n' "$ARCHES"
    printf 'Components: main\n'
    printf 'Description: Escape Terminal multi-architecture APT repository\n'
    printf 'Date: %s\n' "$(date -u '+%a, %d %b %Y %H:%M:%S UTC')"
    do_hash "MD5Sum" "md5sum"
    do_hash "SHA1" "sha1sum"
    do_hash "SHA256" "sha256sum"
  } > Release
)

gpg_run() {
  if [ -n "${GPG_PASSPHRASE:-}" ]; then
    printf '%s\n' "$GPG_PASSPHRASE" | gpg --batch --yes --pinentry-mode loopback --passphrase-fd 0 "$@"
  else
    gpg --batch --yes "$@"
  fi
}

if [ -n "$KEYID" ]; then
  gpg_run --default-key "$KEYID" -abs -o "$DIST/Release.gpg" "$DIST/Release"
  gpg_run --default-key "$KEYID" --clearsign -o "$DIST/InRelease" "$DIST/Release"
  gpg --armor --export "$KEYID" > "$OUT/key.asc"
  printf 'Signed APT repository with key %s\n' "$KEYID"
else
  printf 'APT repository built unsigned (pass --key KEYID to sign).\n'
fi

printf 'Built APT repository (%s) in %s\n' "$ARCHES" "$OUT"
