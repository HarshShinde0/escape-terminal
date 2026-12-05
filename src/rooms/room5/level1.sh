# src/rooms/room5/level1.sh - The Core, Level 1
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[1]="Fragments"
LEVEL_STORY[1]="Five pieces of a word, out of order. Sort them."
LEVEL_HINT[1]="Read every fragment at once and sort:
   cat core/fragment_* | sort
The number on the left is the position. The letter is the key."
LEVEL_DONE[1]="The first ring of the Core turns."
LEVEL_SETUP[1]=room5_level1

room5_level1() {
  local word
  word="$(gen_pick SHELL PIPES TRACE NODES)"
  set_level_answer 1 "$word"

  mkdir -p "$SANDBOX/core"

  cat > "$SANDBOX/core/README.txt" <<'EOF'
Five fragments out of order inside core/.
Read them together and sort by the line numbers.
EOF

  printf '1: %s\n' "${word:0:1}" > "$SANDBOX/core/fragment_c"
  printf '2: %s\n' "${word:1:1}" > "$SANDBOX/core/fragment_a"
  printf '3: %s\n' "${word:2:1}" > "$SANDBOX/core/fragment_e"
  printf '4: %s\n' "${word:3:1}" > "$SANDBOX/core/fragment_b"
  printf '5: %s\n' "${word:4:1}" > "$SANDBOX/core/fragment_d"
}
