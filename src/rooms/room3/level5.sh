# src/rooms/room3/level5.sh - The Broken Logs, Level 5
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[5]="Count The Breach"
LEVEL_STORY[5]="The keypad asks for the exact count of AUTH_OK lines across all logs."
LEVEL_HINT[5]="Combine the logs, filter AUTH_OK, and count lines:
   cat *.log | grep AUTH_OK | wc -l"
LEVEL_DONE[5]="Every rack LED turns green."
LEVEL_SETUP[5]=room3_level5

room3_level5() {
  local i count_a count_b total
  count_a="$(gen_pin 5 9)"
  count_b="$(gen_pin 5 9)"
  total=$((count_a + count_b))
  set_level_answer 5 "$total"

  cat > "$SANDBOX/README.txt" <<'EOF'
The server door locks if too many logins succeed.
Enter the total number of AUTH_OK events across every .log file.

Useful tools: cat, grep, wc -l
EOF

  {
    for ((i = 1; i <= 20; i++)); do
      if [ "$i" -le "$count_a" ]; then
        printf '2026-03-02 01:%02d:00 AUTH_OK user=ops\n' "$i"
      else
        printf '2026-03-02 01:%02d:00 AUTH_FAIL user=guest\n' "$i"
      fi
    done
  } > "$SANDBOX/auth_a.log"

  {
    for ((i = 1; i <= 24; i++)); do
      if [ "$i" -le "$count_b" ]; then
        printf '2026-03-02 02:%02d:00 AUTH_OK user=admin\n' "$i"
      else
        printf '2026-03-02 02:%02d:00 PING sensor=ok\n' "$i"
      fi
    done
  } > "$SANDBOX/auth_b.log"
}
