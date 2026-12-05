# src/rooms/room1/level5.sh - Cell 13, Level 5
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[5]="The Hidden Tunnel"
LEVEL_STORY[5]="Behind a loose tile is a dark passage. Step inside to find the exit code."
LEVEL_HINT[5]="Show hidden folders: ls -a
Walk inside: cd .tunnel
Then list and read the file inside."
LEVEL_DONE[5]="The last lock in Cell 13 gives way."
LEVEL_SETUP[5]=room1_level5

room1_level5() {
  local code
  code="$(gen_pin)"
  set_level_answer 5 "$code"

  mkdir -p "$SANDBOX/.tunnel/alcove"

  cat > "$SANDBOX/README.txt" <<'EOF'
Someone scraped a tunnel behind the wall.
Directories can start with a dot just like files.

You can move into a folder with cd, check where you are with pwd,
and step back with cd ..
EOF

  cat > "$SANDBOX/.tunnel/wall_scratch.txt" <<'EOF'
Keep going deeper into the alcove...
EOF

  printf 'TUNNEL EXIT CODE: %s\n' "$code" > "$SANDBOX/.tunnel/alcove/exit_code.txt"
}
