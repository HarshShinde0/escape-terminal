# src/rooms/room4/level5.sh - The Vault, Level 5
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[5]="Twice Locked"
LEVEL_STORY[5]="One encoded file was wrapped twice to survive the archives."
LEVEL_HINT[5]="Decode into a pipe and decode again:
   cat final.dat | base64 -d | base64 -d"
LEVEL_DONE[5]="The inner vault door opens."
LEVEL_SETUP[5]=room4_level5

room4_level5() {
  local code
  code="$(gen_pin)"
  set_level_answer 5 "$code"

  cat > "$SANDBOX/README.txt" <<'EOF'
Running base64 -d once on final.dat still looks garbled.
Pipes can feed the output straight into a second pass.
EOF

  printf 'CORE KEY: %s\n' "$code" | base64 | base64 > "$SANDBOX/final.dat"
}
