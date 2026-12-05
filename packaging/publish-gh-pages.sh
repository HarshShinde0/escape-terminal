#!/usr/bin/env bash
# packaging/publish-gh-pages.sh - assemble static GitHub Pages bundle
#
# Combines the multi-arch APT repository, optional RPM repository, release
# downloads, SHA256SUMS, GPG public key, and a static index.html into
# build/gh-pages/.
#
# Usage:
#   bash packaging/publish-gh-pages.sh [--key KEYID] [--url https://user.github.io/repo]

set -u

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../src/core/version.sh
. "$APP_DIR/src/core/version.sh"

PKG="$APP_PKG"
KEYID=""
PAGES_URL="https://harshshinde0.github.io/${PKG}"
BUILD_DIR="$APP_DIR/build"
OUT="$BUILD_DIR/gh-pages"

while [ $# -gt 0 ]; do
  case "$1" in
    --key)
      shift
      KEYID="${1:-}"
      ;;
    --url)
      shift
      PAGES_URL="${1:-}"
      ;;
    --out)
      shift
      OUT="${1:-}"
      ;;
    -h | --help)
      printf 'Usage: bash packaging/publish-gh-pages.sh [--key KEYID] [--url URL] [--out DIR]\n'
      exit 0
      ;;
    *)
      printf 'Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
  shift
done

PAGES_URL="${PAGES_URL%/}"

rm -rf "$OUT"
mkdir -p "$OUT/releases"
touch "$OUT/.nojekyll"

cp "$APP_DIR/install.sh" "$OUT/install.sh"

# Tarball + checksums
if [ ! -f "$BUILD_DIR/${PKG}-${APP_VERSION}.tar.gz" ]; then
  bash "$APP_DIR/packaging/build-tarball.sh" || exit 1
fi
cp "$BUILD_DIR/${PKG}-${APP_VERSION}.tar.gz" "$OUT/releases/"

# APT repository (per-architecture .deb packages)
deb_found=0
for deb_file in "$BUILD_DIR/${PKG}_${APP_VERSION}_"*.deb; do
  [ -f "$deb_file" ] || continue
  cp "$deb_file" "$OUT/releases/"
  deb_found=1
done

if [ "$deb_found" -eq 1 ]; then
  if [ -n "$KEYID" ]; then
    bash "$APP_DIR/packaging/build-apt-repo.sh" --out "$OUT/apt" --key "$KEYID" || exit 1
    cp "$OUT/apt/key.asc" "$OUT/key.asc"
    cp "$OUT/apt/key.asc" "$OUT/releases/key.asc"
  else
    bash "$APP_DIR/packaging/build-apt-repo.sh" --out "$OUT/apt" || exit 1
  fi
fi

# RPM package and optional DNF repository
for rpm_file in "${BUILD_DIR}/${PKG}-${APP_VERSION}-"*.noarch.rpm; do
  [ -f "$rpm_file" ] || continue
  cp "$rpm_file" "$OUT/releases/"
  if command -v createrepo_c >/dev/null 2>&1 || command -v createrepo >/dev/null 2>&1; then
    if [ -n "$KEYID" ]; then
      bash "$APP_DIR/packaging/build-rpm-repo.sh" --out "$OUT/rpm" --url "$PAGES_URL/rpm" --key "$KEYID" || exit 1
    else
      bash "$APP_DIR/packaging/build-rpm-repo.sh" --out "$OUT/rpm" --url "$PAGES_URL/rpm" || exit 1
    fi
  fi
  break
done

# Generate release checksums
(
  cd "$OUT/releases" || exit 1
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum ./* > SHA256SUMS
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 ./* > SHA256SUMS
  fi
  if [ -n "$KEYID" ] && [ -f SHA256SUMS ] && command -v gpg >/dev/null 2>&1; then
    if [ -n "${GPG_PASSPHRASE:-}" ]; then
      printf '%s\n' "$GPG_PASSPHRASE" | gpg --batch --yes --pinentry-mode loopback --passphrase-fd 0 --default-key "$KEYID" --detach-sign --armor SHA256SUMS
    else
      gpg --batch --yes --default-key "$KEYID" --detach-sign --armor SHA256SUMS
    fi
  fi
)

cat > "$OUT/index.html" <<EOF
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${APP_NAME} v${APP_VERSION}</title>
  <style>
    :root { color-scheme: dark light; }
    body { font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; max-width: 820px; margin: 2rem auto; padding: 0 1rem; line-height: 1.55; }
    h1, h2 { border-bottom: 1px solid #6664; padding-bottom: .3rem; }
    pre { background: #1e2228; color: #e6edf3; padding: .9rem 1rem; border-radius: 6px; overflow-x: auto; }
    code { font-family: inherit; }
    .meta { opacity: .75; }
  </style>
</head>
<body>
  <h1>${APP_NAME}</h1>
  <p class="meta">Version ${APP_VERSION} &middot; 5 rooms &middot; 25 levels &middot; Pure Bash + Unix tools</p>
  <p>A terminal escape-room puzzle game. Each level puts files in a temporary sandbox. Find the door code using standard shell commands and type <code>unlock CODE</code>.</p>

  <h2>Ubuntu / Debian / Kali Linux (APT, all architectures)</h2>
  <pre><code>curl -fsSL ${PAGES_URL}/key.asc | sudo gpg --dearmor -o /etc/apt/keyrings/${PKG}.gpg
echo "deb [signed-by=/etc/apt/keyrings/${PKG}.gpg] ${PAGES_URL}/apt stable main" | sudo tee /etc/apt/sources.list.d/${PKG}.list
sudo apt update
sudo apt install ${PKG}</code></pre>

  <h2>Fedora / RHEL / Rocky / openSUSE (RPM)</h2>
  <pre><code>curl -fsSL ${PAGES_URL}/rpm/${PKG}.repo | sudo tee /etc/yum.repos.d/${PKG}.repo
sudo dnf install ${PKG}</code></pre>
  <p>Or install the noarch RPM directly from <a href="releases/">releases/</a>.</p>

  <h2>Any Linux, macOS, FreeBSD, OpenBSD, or Git Bash</h2>
  <pre><code>curl -fsSL ${PAGES_URL}/releases/${PKG}-${APP_VERSION}.tar.gz -o ${PKG}.tar.gz
tar -xzf ${PKG}.tar.gz
cd ${PKG}-${APP_VERSION}
./install.sh</code></pre>

  <h2>Artifacts</h2>
  <ul>
    <li><a href="releases/">Release packages and SHA256SUMS</a></li>
    <li><a href="apt/">APT repository</a></li>
    <li><a href="key.asc">GPG public key (key.asc)</a></li>
  </ul>
</body>
</html>
EOF

printf 'GitHub Pages bundle ready at %s\n' "$OUT"
