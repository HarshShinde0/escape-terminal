# src/rooms/room5/level4.sh - The Core, Level 4
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[4]="The Mirror"
LEVEL_STORY[4]="The code is written with spaces between every character."
LEVEL_HINT[4]="Delete the spaces, then cut the number:
   cat mirror.txt | tr -d ' ' | cut -d: -f2"
LEVEL_DONE[4]="The fourth ring turns."
LEVEL_SETUP[4]=room5_level4

room5_level4() {
  local code
  code="$(gen_pin)"
  set_level_answer 4 "$code"

  printf 'D O O R : %s %s %s %s\n' \
    "${code:0:1}" "${code:1:1}" "${code:2:1}" "${code:3:1}" > "$SANDBOX/mirror.txt"

  cat > "$SANDBOX/README.txt" <<'EOF'
The mirror writes with spaces between every character.
Use tr to strip spaces before cutting the value.
EOF
}
