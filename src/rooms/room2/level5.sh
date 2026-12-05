# src/rooms/room2/level5.sh - The Library, Level 5
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[5]="Spot The Forgery"
LEVEL_STORY[5]="Two ledgers sit on the lectern. One line was altered in the second copy."
LEVEL_HINT[5]="Compare both files with: diff ledger_a.txt ledger_b.txt
Or find the unique line: sort ledger_a.txt ledger_b.txt | uniq -u"
LEVEL_DONE[5]="The library gate swings open."
LEVEL_SETUP[5]=room2_level5

room2_level5() {
  local i code real_entry
  code="$(gen_pin 2100 9999)"
  real_entry="$(gen_pin 4 28)"
  set_level_answer 5 "$code"

  cat > "$SANDBOX/README.txt" <<'EOF'
The librarian kept two backups of the same ledger.
Reading 30 entries by eye is slow, but Unix can compare two files
and show only what changed.
EOF

  {
    for ((i = 1; i <= 30; i++)); do
      printf 'entry_%02d = %04d\n' "$i" "$((1100 + i * 29))"
    done
  } > "$SANDBOX/ledger_a.txt"

  {
    for ((i = 1; i <= 30; i++)); do
      if [ "$i" -eq "$real_entry" ]; then
        printf 'entry_%02d = %s  # real gate code\n' "$i" "$code"
      else
        printf 'entry_%02d = %04d\n' "$i" "$((1100 + i * 29))"
      fi
    done
  } > "$SANDBOX/ledger_b.txt"
}
