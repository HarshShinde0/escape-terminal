# src/rooms/room3/level3.sh - The Broken Logs, Level 3
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[3]="Last Error"
LEVEL_STORY[3]="The access log is long. The code is in the last ERROR line."
LEVEL_HINT[3]="Keep the errors, take the last one:
   grep ERROR access.log | tail -n 1"
LEVEL_DONE[3]="The access log closes itself."
LEVEL_SETUP[3]=room3_level3

room3_level3() {
  local i code
  code="$(gen_pin)"
  set_level_answer 3 "$code"

  cat > "$SANDBOX/README.txt" <<'EOF'
Old errors in access.log hold stale 0000 codes.
Pipe grep into tail to read only the most recent ERROR entry.
EOF

  {
    for ((i = 1; i <= 40; i++)); do
      if [ "$i" -eq 18 ] || [ "$i" -eq 31 ]; then
        printf '10.0.0.%d - - [01/Mar/2026] "GET /door HTTP/1.1" 500 ERROR door_code=0000 (stale)\n' "$i"
      elif [ "$i" -eq 40 ]; then
        printf '10.0.0.%d - - [01/Mar/2026] "POST /door/open HTTP/1.1" 500 ERROR door_code=%s\n' "$i" "$code"
      else
        printf '10.0.0.%d - - [01/Mar/2026] "GET /status HTTP/1.1" 200 %d\n' "$i" "$((RANDOM % 5000 + 200))"
      fi
    done
  } > "$SANDBOX/access.log"
}
