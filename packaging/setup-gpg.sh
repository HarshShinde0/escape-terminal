#!/usr/bin/env bash
# packaging/setup-gpg.sh - create or export a GPG signing key for APT/RPM repos
#
# Usage:
#   bash packaging/setup-gpg.sh --name "Your Name" --email "you@example.com"
#   bash packaging/setup-gpg.sh --export KEYID

set -u

NAME=""
EMAIL=""
EXPORT_KEY=""

usage() {
  cat <<EOF
Usage:
  bash packaging/setup-gpg.sh --name "Name" --email "email@domain"
  bash packaging/setup-gpg.sh --export KEYID

Creates an RSA-4096 signing key or prints the values needed for GitHub
Actions secrets (GPG_PRIVATE_KEY and GPG_KEY_ID).
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --name)
      shift
      NAME="${1:-}"
      ;;
    --email)
      shift
      EMAIL="${1:-}"
      ;;
    --export)
      shift
      EXPORT_KEY="${1:-}"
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

if ! command -v gpg >/dev/null 2>&1; then
  printf 'gpg not found. Install gnupg first.\n' >&2
  exit 1
fi

if [ -t 0 ] && [ -z "${GPG_TTY:-}" ]; then
  GPG_TTY="$(tty 2>/dev/null || true)"
  [ -n "$GPG_TTY" ] && export GPG_TTY
fi

export_for_ci() {
  local keyid="$1"
  printf '\nPublic key (save as key.asc or verify with):\n'
  gpg --fingerprint "$keyid"
  printf '\nAdd these GitHub repository secrets:\n'
  printf '  GPG_KEY_ID      = %s\n' "$keyid"
  printf '  GPG_PASSPHRASE  = <the passphrase you entered, if any>\n'
  printf '  GPG_PRIVATE_KEY = output of:\n'
  printf '    gpg --armor --export-secret-keys %s | base64 -w 0\n\n' "$keyid"
}

if [ -n "$EXPORT_KEY" ]; then
  export_for_ci "$EXPORT_KEY"
  exit 0
fi

if [ -z "$NAME" ] || [ -z "$EMAIL" ]; then
  usage
  exit 1
fi

printf 'Generating RSA-4096 signing key for %s <%s>...\n' "$NAME" "$EMAIL"
printf 'You will be prompted for a passphrase (recommended for release keys).\n\n'

gpg --batch --full-generate-key <<EOF
Key-Type: RSA
Key-Length: 4096
Subkey-Type: RSA
Subkey-Length: 4096
Name-Real: $NAME
Name-Email: $EMAIL
Expire-Date: 2y
%commit
EOF

KEYID="$(gpg --list-secret-keys --with-colons "$EMAIL" | awk -F: '/^sec/{print $5; exit}')"
if [ -z "$KEYID" ]; then
  printf 'Key created; run gpg --list-secret-keys --keyid-format long to view its ID.\n'
  exit 0
fi

export_for_ci "$KEYID"
