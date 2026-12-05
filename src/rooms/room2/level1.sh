# src/rooms/room2/level1.sh - The Library, Level 1
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[1]="One Book"
LEVEL_STORY[1]="One book, one code, too many pages to read by hand."
LEVEL_HINT[1]="grep prints only the lines that match:
   grep CODE book.txt"
LEVEL_DONE[1]="The gate notices you found something."
LEVEL_SETUP[1]=room2_level1

room2_level1() {
  local i code real_page
  code="$(gen_pin)"
  real_page="$(gen_pin 15 55)"
  set_level_answer 1 "$code"

  cat > "$SANDBOX/README.txt" <<'EOF'
LIBRARIAN'S NOTE
================
This book has 60 pages. Instead of reading every line,
search for the word CODE with grep.
EOF

  {
    for ((i = 1; i <= 60; i++)); do
      printf 'Page %d. The shelves are quiet.\n' "$i"
      if [ "$i" -eq "$real_page" ]; then
        printf 'SECRET CODE: %s\n' "$code"
      fi
    done
  } > "$SANDBOX/book.txt"
}
