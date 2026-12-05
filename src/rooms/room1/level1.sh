# src/rooms/room1/level1.sh - Cell 13, Level 1
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[1]="Lights On"
LEVEL_STORY[1]="A dim bulb flickers over a desk of papers. One file holds the keypad code."
LEVEL_HINT[1]="List the files with: ls
Read the file that starts with k: cat key.txt"
LEVEL_DONE[1]="The keypad turns green. One lock down."
LEVEL_SETUP[1]=room1_level1

room1_level1() {
  local code
  code="$(gen_pin)"
  set_level_answer 1 "$code"

  cat > "$SANDBOX/README.txt" <<'EOF'
CELL 13 - GUARD DESK
====================
Start by seeing what is on the desk (ls), then read files with cat.
When you find the 4-digit code, run: unlock 1234
EOF

  cat > "$SANDBOX/notes.txt" <<'EOF'
Day 1: The lights never go out.
Day 3: I moved the door code into a file whose name starts with "k".
EOF

  printf 'DOOR CODE: %s\n' "$code" > "$SANDBOX/key.txt"

  cat > "$SANDBOX/junk.dat" <<'EOF'
##@%!  random noise  !!??
7f 3a 91 00 4c
EOF
}
