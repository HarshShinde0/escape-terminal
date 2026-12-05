# src/rooms/room3/level2.sh - The Broken Logs, Level 2
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[2]="Only The Important Line"
LEVEL_STORY[2]="Several lines mention the code. Only the CRITICAL one is real."
LEVEL_HINT[2]="Filter first, then cut the number out:
   grep CRIT system.log | cut -d= -f2"
LEVEL_DONE[2]="A red light turns green."
LEVEL_SETUP[2]=room3_level2

room3_level2() {
  local code
  code="$(gen_pin)"
  set_level_answer 2 "$code"

  cat > "$SANDBOX/README.txt" <<'EOF'
Three lines mention door_code, and two are locked decoys.
Filter for the CRITICAL line and split out the number with cut.
EOF

  cat > "$SANDBOX/system.log" <<EOF
2026-03-01 09:14:02 INFO  door controller started
2026-03-01 09:14:07 WARN  door_code=**** (locked)
2026-03-01 09:15:11 INFO  door sensor ping
2026-03-01 09:16:40 WARN  door_code=**** (locked)
2026-03-01 09:17:03 CRIT  override accepted door_code=$code
2026-03-01 09:17:09 INFO  door closed again
EOF
}
