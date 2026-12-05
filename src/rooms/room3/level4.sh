# src/rooms/room3/level4.sh - The Broken Logs, Level 4
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[4]="The Odd Signal"
LEVEL_STORY[4]="Every beacon repeats in pairs except one rogue signal."
LEVEL_HINT[4]="Sort the lines first so duplicates sit together, then print the unique line:
   sort beacons.txt | uniq -u"
LEVEL_DONE[4]="The rogue signal clears the fourth relay."
LEVEL_SETUP[4]=room3_level4

room3_level4() {
  local i code unique_code
  local -a pool=()

  unique_code="$(gen_pin 5000 9999)"
  set_level_answer 4 "$unique_code"

  cat > "$SANDBOX/README.txt" <<'EOF'
All routine beacons broadcast twice. Only the real override code
appears a single time in beacons.txt.

Remember: uniq only collapses adjacent duplicates.
EOF

  for ((i = 1; i <= 18; i++)); do
    code=$((1020 + i * 173))
    pool+=("$code" "$code")
  done
  pool+=("$unique_code")

  # Deterministic interleaved order so sort is genuinely needed.
  {
    for ((i = 0; i < ${#pool[@]}; i++)); do
      printf 'BEACON %s\n' "${pool[$(( (i * 7) % ${#pool[@]} ))]}"
    done
  } > "$SANDBOX/beacons.txt"
}
