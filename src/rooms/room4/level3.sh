# src/rooms/room4/level3.sh - The Vault, Level 3
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[3]="Deep Shelves"
LEVEL_STORY[3]="The master key was filed deep inside the deposit tree."
LEVEL_HINT[3]="Search recursively by filename: find . -name \"*.key\"
Then read the file it prints."
LEVEL_DONE[3]="You pull the key from the lowest shelf."
LEVEL_SETUP[3]=room4_level3

room4_level3() {
  local code
  code="$(gen_pin)"
  set_level_answer 3 "$code"

  mkdir -p "$SANDBOX/deposits/wing_a/2021" \
           "$SANDBOX/deposits/wing_b/manifests" \
           "$SANDBOX/deposits/wing_c/backup"

  cat > "$SANDBOX/README.txt" <<'EOF'
Too many folders to check by hand.
Use find to locate files matching a pattern anywhere below this directory.
EOF

  printf 'ARCHIVE CODE: %s\n' "$code" > "$SANDBOX/deposits/wing_b/manifests/master.key"
  printf 'Empty folder.\n' > "$SANDBOX/deposits/wing_a/2021/notes.txt"
  printf 'Empty folder.\n' > "$SANDBOX/deposits/wing_c/backup/index.txt"
}
