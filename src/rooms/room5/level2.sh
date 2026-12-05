# src/rooms/room5/level2.sh - The Core, Level 2
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[2]="Scattered"
LEVEL_STORY[2]="Another word, hidden in badly named parts."
LEVEL_HINT[2]="cat part_* | sort
Read the letters in order, top to bottom."
LEVEL_DONE[2]="The second ring turns."
LEVEL_SETUP[2]=room5_level2

room5_level2() {
  local word
  word="$(gen_pick LOGIC LINUX GREPS ROOTS)"
  set_level_answer 2 "$word"

  cat > "$SANDBOX/README.txt" <<'EOF'
The parts are named badly on purpose.

    cat part_* | sort
EOF

  printf '2 - %s\n' "${word:1:1}" > "$SANDBOX/part_b"
  printf '4 - %s\n' "${word:3:1}" > "$SANDBOX/part_d"
  printf '1 - %s\n' "${word:0:1}" > "$SANDBOX/part_a"
  printf '5 - %s\n' "${word:4:1}" > "$SANDBOX/part_e"
  printf '3 - %s\n' "${word:2:1}" > "$SANDBOX/part_c"
}
