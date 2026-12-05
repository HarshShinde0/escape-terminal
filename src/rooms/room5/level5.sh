# src/rooms/room5/level5.sh - The Core, Level 5 (Final Boss CTF)
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[5]="The Final Gate"
LEVEL_STORY[5]="Hidden path, stripped permissions, encoded payload. Combine everything to escape."
LEVEL_HINT[5]="1. Find hidden files: find . -name \"*.b64\"
2. Unlock read access: chmod +r .core/vault/final.b64
3. Decode it: cat .core/vault/final.b64 | base64 -d"
LEVEL_DONE[5]=""
LEVEL_SETUP[5]=room5_level5

room5_level5() {
  local token
  token="$(gen_pick ESCAPE BREACH UNLOCK CIPHER)-$(gen_pin 100 999)"
  set_level_answer 5 "$token"

  mkdir -p "$SANDBOX/.core/vault" "$SANDBOX/.core/decoys"

  cat > "$SANDBOX/README.txt" <<'EOF'
THE FINAL GATE
==============
Somewhere beneath this room lies an encoded key inside a hidden folder.
It is also locked down so plain readers get Permission denied.

Use find, chmod, and base64 together to claim the final token.
EOF

  printf 'Not this vault.\n' | base64 > "$SANDBOX/.core/decoys/dust.b64"
  printf 'FINAL KEY: %s\n' "$token" | base64 > "$SANDBOX/.core/vault/final.b64"
  sandbox_lock_read ".core/vault/final.b64"
}
