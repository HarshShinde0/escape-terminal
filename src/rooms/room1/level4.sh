# src/rooms/room1/level4.sh - Cell 13, Level 4
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[4]="Many Doors"
LEVEL_STORY[4]="Ten doors, one code. You do not have to open them one by one."
LEVEL_HINT[4]="A glob matches every file: cat door*.txt
Read all of them at once and look for the code."
LEVEL_DONE[4]="One of the ten doors was real."
LEVEL_SETUP[4]=room1_level4

room1_level4() {
  local i code real_door
  code="$(gen_pin)"
  real_door="$(gen_pin 2 9)"
  set_level_answer 4 "$code"

  cat > "$SANDBOX/README.txt" <<'EOF'
Ten doors, one real code.
You can inspect many matching files at once using a wildcard (*).
EOF

  for ((i = 1; i <= 10; i++)); do
    if [ "$i" -eq "$real_door" ]; then
      printf 'Door %d.\n\nDOOR CODE: %s\n' "$i" "$code" > "$SANDBOX/door$i.txt"
    else
      printf 'Door %d.\n\nNothing behind this door.\n' "$i" > "$SANDBOX/door$i.txt"
    fi
  done
}
