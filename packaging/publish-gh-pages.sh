#!/usr/bin/env bash
# packaging/publish-gh-pages.sh - assemble static GitHub Pages bundle
#
# Combines the multi-arch APT repository, optional RPM repository, release
# downloads, SHA256SUMS, GPG public key, and static index.html pages into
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

write_html_page() {
  local dest="$1" title="$2" body="$3"
  cat > "$dest" <<EOF
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${title}</title>
  <link rel="icon" type="image/png" href="${PAGES_URL}/escape-terminal.png">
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
${body}
</body>
</html>
EOF
}

build_dir_listing_html() {
  local dir="$1" title="$2" lead="$3" extra="$4"
  local items="" rel base size
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    rel="${f#"$dir/"}"
    base="$(basename "$rel")"
    [ "$base" = "index.html" ] && continue
    size="$(wc -c < "$f" | tr -d '[:space:]')"
    items="${items}    <li><a href=\"${rel}\">${rel}</a> <span class=\"meta\">(${size} bytes)</span></li>
"
  done < <(find "$dir" -maxdepth 6 -type f | LC_ALL=C sort)

  write_html_page "$dir/index.html" "$title" \
"  <h1>${title}</h1>
  <p class=\"meta\"><a href=\"../\">&larr; Back to ${APP_NAME} v${APP_VERSION}</a></p>
  <p>${lead}</p>
${extra}
  <h2>Files</h2>
  <ul>
${items}  </ul>"
}

rm -rf "$OUT"
mkdir -p "$OUT/releases"
touch "$OUT/.nojekyll"

cp "$APP_DIR/install.sh" "$OUT/install.sh"
[ -f "$APP_DIR/assets/escape-terminal.png" ] && cp "$APP_DIR/assets/escape-terminal.png" "$OUT/escape-terminal.png"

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

# Generate release checksums before writing releases/index.html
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

# Static directory index pages (GitHub Pages has no directory listing)
build_dir_listing_html \
  "$OUT/releases" \
  "${APP_NAME} v${APP_VERSION} - Releases" \
  "Release archives, Debian/RPM packages, GPG key, and SHA-256 checksums." \
  ""

if [ -d "$OUT/apt" ]; then
  build_dir_listing_html \
    "$OUT/apt" \
    "${APP_NAME} - APT Repository" \
    "Signed multi-architecture Debian/Ubuntu/Kali APT repository." \
    "  <pre><code>sudo mkdir -p /etc/apt/keyrings
curl -fsSL ${PAGES_URL}/key.asc | sudo gpg --dearmor --yes -o /etc/apt/keyrings/${PKG}.gpg
echo \"deb [signed-by=/etc/apt/keyrings/${PKG}.gpg] ${PAGES_URL}/apt stable main\" | sudo tee /etc/apt/sources.list.d/${PKG}.list
sudo apt update &amp;&amp; sudo apt install -y ${PKG}</code></pre>"
fi

if [ -d "$OUT/rpm" ]; then
  build_dir_listing_html \
    "$OUT/rpm" \
    "${APP_NAME} - RPM Repository" \
    "Signed Fedora/RHEL/Rocky/openSUSE DNF repository." \
    "  <pre><code>curl -fsSL ${PAGES_URL}/rpm/${PKG}.repo | sudo tee /etc/yum.repos.d/${PKG}.repo
sudo dnf install -y ${PKG}</code></pre>"
fi

rpm_nav=""
if [ -d "$OUT/rpm" ]; then
  rpm_nav="    <li><a href=\"rpm/\">RPM repository</a></li>
"
fi

write_html_page "$OUT/index.html" "${APP_NAME} v${APP_VERSION}" \
"  <h1>${APP_NAME}</h1>
  <p class=\"meta\">Version ${APP_VERSION} &middot; 5 rooms &middot; 25 levels &middot; Pure Bash + Unix tools</p>
  <p>A terminal escape-room puzzle game. Each level puts files in a temporary sandbox. Find the door code using standard shell commands and type <code>unlock CODE</code>.</p>

  <h2>Ubuntu / Debian / Kali Linux (APT, all architectures)</h2>
  <pre><code>sudo mkdir -p /etc/apt/keyrings
curl -fsSL ${PAGES_URL}/key.asc | sudo gpg --dearmor --yes -o /etc/apt/keyrings/${PKG}.gpg
echo \"deb [signed-by=/etc/apt/keyrings/${PKG}.gpg] ${PAGES_URL}/apt stable main\" | sudo tee /etc/apt/sources.list.d/${PKG}.list
sudo apt update
sudo apt install ${PKG}</code></pre>

  <h2>Fedora / RHEL / Rocky / openSUSE (RPM)</h2>
  <pre><code>curl -fsSL ${PAGES_URL}/rpm/${PKG}.repo | sudo tee /etc/yum.repos.d/${PKG}.repo
sudo dnf install ${PKG}</code></pre>
  <p>Or install the noarch RPM directly from <a href=\"releases/\">releases/</a>.</p>

  <h2>Any Linux, macOS, FreeBSD, OpenBSD, or Git Bash</h2>
  <pre><code>curl -fsSL ${PAGES_URL}/releases/${PKG}-${APP_VERSION}.tar.gz -o ${PKG}.tar.gz
tar -xzf ${PKG}.tar.gz
cd ${PKG}-${APP_VERSION}
./install.sh</code></pre>

  <h2>Artifacts</h2>
  <ul>
    <li><a href=\"releases/\">Release packages and SHA256SUMS</a></li>
    <li><a href=\"apt/\">APT repository</a></li>
${rpm_nav}    <li><a href=\"key.asc\">GPG public key (key.asc)</a></li>
  </ul>"

printf 'GitHub Pages bundle ready at %s\n' "$OUT"
