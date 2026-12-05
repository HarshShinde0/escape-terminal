# src/rooms/room2/level4.sh - The Library, Level 4
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[4]="Which Book?"
LEVEL_STORY[4]="Forty books. One hides the code. Do not read them one by one."
LEVEL_HINT[4]="grep -l prints only the FILE NAME that matches:
   grep -l CODE library/*
Then cat that file."
LEVEL_DONE[4]="You pull the right book from the shelf."
LEVEL_SETUP[4]=room2_level4

room2_level4() {
  local i code real_book dir="$SANDBOX/library"
  code="$(gen_pin)"
  real_book="$(gen_pin 5 38)"
  set_level_answer 4 "$code"

  mkdir -p "$dir"
  cat > "$SANDBOX/README.txt" <<'EOF'
Forty books, one code.
Use grep -l to print only matching filenames before reading the file.
EOF

  for ((i = 1; i <= 40; i++)); do
    if [ "$i" -eq "$real_book" ]; then
      printf 'Book %d.\n\nSECRET CODE: %s\n' "$i" "$code" > "$dir/book_$i.txt"
    else
      printf 'Book %d.\n\nNothing here.\n' "$i" > "$dir/book_$i.txt"
    fi
  done
}
