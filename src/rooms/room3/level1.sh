# src/rooms/room3/level1.sh - The Broken Logs, Level 1
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[1]="Needle"
LEVEL_STORY[1]="The controller logs everything. One line has the code."
LEVEL_HINT[1]="grep door_code system.log"
LEVEL_DONE[1]="The controller blinks twice."
LEVEL_SETUP[1]=room3_level1

room3_level1() {
  local i lvl msg t code real_line
  code="$(gen_pin)"
  real_line="$(gen_pin 12 52)"
  set_level_answer 1 "$code"

  cat > "$SANDBOX/README.txt" <<'EOF'
OPERATOR NOTE
=============
The door controller writes to system.log.

    grep door_code system.log
EOF

  {
    printf '2026-03-01 12:00:00 INFO  boot sequence started\n'
    for ((i = 1; i <= 60; i++)); do
      t=$((i * 37))
      case $((RANDOM % 5)) in
        0) msg="cache miss on block $((RANDOM % 4096))" ;;
        1) msg="user admin logged in from tty$((RANDOM % 4))" ;;
        2) msg="disk usage $((RANDOM % 40 + 50))%" ;;
        3) msg="temperature $((RANDOM % 15 + 30))C" ;;
        *) msg="door sensor ping" ;;
      esac
      lvl="INFO"
      case $((RANDOM % 5)) in
        0) lvl="WARN" ;;
        1) lvl="DEBUG" ;;
      esac
      if [ "$i" -eq "$real_line" ]; then
        printf '2026-03-01 %02d:%02d:%02d %-5s door_code=%s\n' "$((12 + t / 3600))" "$(((t / 60) % 60))" "$((t % 60))" "CRIT" "$code"
        continue
      fi
      printf '2026-03-01 %02d:%02d:%02d %-5s %s\n' "$((12 + t / 3600))" "$(((t / 60) % 60))" "$((t % 60))" "$lvl" "$msg"
    done
  } > "$SANDBOX/system.log"
}
