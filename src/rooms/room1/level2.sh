# src/rooms/room1/level2.sh - Cell 13, Level 2
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[2]="Hidden Pocket"
LEVEL_STORY[2]="Some files do not show up in a normal listing. The code is in one of them."
LEVEL_HINT[2]="Dot files are hidden. Show everything with: ls -a
Then read it: cat .hidden_note"
LEVEL_DONE[2]="A hidden compartment clicks open."
LEVEL_SETUP[2]=room1_level2

room1_level2() {
  local code
  code="$(gen_pin)"
  set_level_answer 2 "$code"

  cat > "$SANDBOX/README.txt" <<'EOF'
The guard searched this cell and found nothing.
He never checked files whose names start with a dot.

Try listing everything, including hidden files (ls -a).
EOF

  printf 'DOOR CODE: %s\n' "$code" > "$SANDBOX/.hidden_note"

  cat > "$SANDBOX/notes.txt" <<'EOF'
Nothing in the mattress.
Nothing under the sink.
EOF
}
