# src/rooms/room1/level3.sh - Cell 13, Level 3
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[3]="The Space Between"
LEVEL_STORY[3]="One file has spaces in its name. bash splits words on spaces, so be careful."
LEVEL_HINT[3]="Put quotes around the name: cat \"my door code.txt\""
LEVEL_DONE[3]="The panel accepts the code."
LEVEL_SETUP[3]=room1_level3

room1_level3() {
  local code
  code="$(gen_pin)"
  set_level_answer 3 "$code"

  cat > "$SANDBOX/README.txt" <<'EOF'
One file here has spaces in its name.
Without quotes, bash splits a filename at every space.

Wrap the filename in quotes to read it cleanly.
EOF

  printf 'DOOR CODE: %s\n' "$code" > "$SANDBOX/my door code.txt"

  cat > "$SANDBOX/my door code.txt.bak" <<'EOF'
old code: 0000
ignore this one
EOF
}
