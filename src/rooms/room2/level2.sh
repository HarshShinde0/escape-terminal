# src/rooms/room2/level2.sh - The Library, Level 2
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[2]="Every Shelf"
LEVEL_STORY[2]="The book moved. Search inside every file in the folder at once."
LEVEL_HINT[2]="The -r flag means recursive:
   grep -r CODE library"
LEVEL_DONE[2]="A shelf slides sideways."
LEVEL_SETUP[2]=room2_level2

room2_level2() {
  local f code real_book dir="$SANDBOX/library"
  code="$(gen_pin)"
  real_book="$(gen_pick a b c d e f g h i j k l m n o p q r s t u v w x y z)"
  set_level_answer 2 "$code"

  mkdir -p "$dir"
  cat > "$SANDBOX/README.txt" <<'EOF'
The book was filed somewhere inside the library/ directory.
Search every file inside that folder recursively with grep -r.
EOF

  for f in a b c d e f g h i j k l m n o p q r s t u v w x y z; do
    if [ "$f" = "$real_book" ]; then
      printf 'Book %s.\n\nSECRET CODE: %s\n' "$f" "$code" > "$dir/book_$f.txt"
    else
      printf 'Book %s.\n\nNothing but dust on these pages.\n' "$f" > "$dir/book_$f.txt"
    fi
  done
}
