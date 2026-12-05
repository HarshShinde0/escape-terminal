# src/rooms/room4/level2.sh - The Vault, Level 2
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[2]="Scrambled Dispatch"
LEVEL_STORY[2]="The vault log is encoded in base64 instead of plain text."
LEVEL_HINT[2]="Decode with: cat vault.b64 | base64 -d"
LEVEL_DONE[2]="The second bolt slides open."
LEVEL_SETUP[2]=room4_level2

room4_level2() {
  local code
  code="$(gen_pin)"
  set_level_answer 2 "$code"

  cat > "$SANDBOX/README.txt" <<'EOF'
Binary-safe archives often store notes in Base64.
Look for encoded files and decode them with base64 -d.
EOF

  printf 'VAULT CODE: %s\n' "$code" | base64 > "$SANDBOX/vault.b64"
  printf 'Nothing here but dust.\n' | base64 > "$SANDBOX/dust.b64"
}
