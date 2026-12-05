# src/core/scenes.sh - per-room terminal illustrations
# shellcheck shell=bash
# Sourced by src/main.sh.

scene_draw() {
  local r="$1" l="$2"
  local leds="" i mark

  for ((i = 1; i <= MAX_LEVELS_PER_ROOM; i++)); do
    if [ "$i" -lt "$l" ]; then
      mark="${UI_GREEN}${GFX_DOT_ON}${UI_RESET}"
    elif [ "$i" -eq "$l" ]; then
      mark="${UI_YELLOW}${GFX_DOT_ON}${UI_RESET}"
    else
      mark="${UI_RED}${GFX_DOT_OFF}${UI_RESET}"
    fi
    leds+="$mark "
  done

  case "$r" in
    1)
      if [ "$UI_UTF8" -eq 1 ]; then
        printf '  %s┌──────────────┐%s   Locks: %s\n' "$UI_MUTED" "$UI_RESET" "$leds"
        printf '  %s│  CELL 13     │%s   %s[ 1 2 3 ]%s\n' "$UI_MUTED" "$UI_RESET" "$UI_CYAN" "$UI_RESET"
        printf '  %s│  ║  ║  ║  ║  │%s   %s[ 4 5 6 ]%s\n' "$UI_MUTED" "$UI_RESET" "$UI_CYAN" "$UI_RESET"
        printf '  %s└──────────────┘%s   %s[ ? ? ? ? ]%s\n' "$UI_MUTED" "$UI_RESET" "$UI_YELLOW" "$UI_RESET"
      else
        printf '  +--------------+   Locks: %s\n' "$leds"
        printf '  |  CELL 13     |   [ 1 2 3 ]\n'
        printf '  |  |  |  |  |  |   [ 4 5 6 ]\n'
        printf '  +--------------+   [ ? ? ? ? ]\n'
      fi
      ;;
    2)
      if [ "$UI_UTF8" -eq 1 ]; then
        printf '  %s[║║][║║][║║]%s  %s┌─────┐%s  Locks: %s\n' "$UI_MUTED" "$UI_RESET" "$UI_BORDER" "$UI_RESET" "$leds"
        printf '  %s[║║][║║][║║]%s  %s│GATE │%s\n' "$UI_MUTED" "$UI_RESET" "$UI_BORDER" "$UI_RESET"
        printf '  %s[║║][║║][║║]%s  %s└─────┘%s\n' "$UI_MUTED" "$UI_RESET" "$UI_BORDER" "$UI_RESET"
      else
        printf '  [||][||][||]  +-----+  Locks: %s\n' "$leds"
        printf '  [||][||][||]  |GATE |\n'
        printf '  [||][||][||]  +-----+\n'
      fi
      ;;
    3)
      if [ "$UI_UTF8" -eq 1 ]; then
        printf '  %s┌──────────┐%s  %sRACK-03%s  Locks: %s\n' "$UI_MUTED" "$UI_RESET" "$UI_CYAN" "$UI_RESET" "$leds"
        printf '  %s│%s %s●%s %s○%s %s●%s    %s│%s  %s[syslog >]%s\n' "$UI_MUTED" "$UI_RESET" "$UI_GREEN" "$UI_RESET" "$UI_RED" "$UI_RESET" "$UI_GREEN" "$UI_RESET" "$UI_MUTED" "$UI_RESET" "$UI_DIM" "$UI_RESET"
        printf '  %s└──────────┘%s\n' "$UI_MUTED" "$UI_RESET"
      else
        printf '  +----------+  RACK-03  Locks: %s\n' "$leds"
        printf '  | * o *    |  [syslog >]\n'
        printf '  +----------+\n'
      fi
      ;;
    4)
      if [ "$UI_UTF8" -eq 1 ]; then
        printf '  %s┌────────────┐%s  Locks: %s\n' "$UI_MUTED" "$UI_RESET" "$leds"
        printf '  %s│  VAULT 04  │%s  %s[ chmod / find ]%s\n' "$UI_MUTED" "$UI_RESET" "$UI_DIM" "$UI_RESET"
        printf '  %s│   ( %s╬%s )    │%s\n' "$UI_MUTED" "$UI_YELLOW" "$UI_MUTED" "$UI_RESET"
        printf '  %s└────────────┘%s\n' "$UI_MUTED" "$UI_RESET"
      else
        printf '  +------------+  Locks: %s\n' "$leds"
        printf '  |  VAULT 04  |  [ chmod / find ]\n'
        printf '  |   ( + )    |\n'
        printf '  +------------+\n'
      fi
      ;;
    5)
      if [ "$UI_UTF8" -eq 1 ]; then
        printf '  %s╔══════════════╗%s  Rings: %s\n' "$UI_BORDER" "$UI_RESET" "$leds"
        printf '  %s║  (( %sCORE%s ))  ║%s  %s[FINAL GATE]%s\n' "$UI_BORDER" "$UI_YELLOW" "$UI_BORDER" "$UI_RESET" "$UI_RED" "$UI_RESET"
        printf '  %s╚══════════════╝%s\n' "$UI_BORDER" "$UI_RESET"
      else
        printf '  +==============+  Rings: %s\n' "$leds"
        printf '  |  (( CORE ))  |  [FINAL GATE]\n'
        printf '  +==============+\n'
      fi
      ;;
  esac
}

scene_unlock_flash() {
  [ "${OPT_PLAIN:-0}" = "1" ] && return 0
  [ -t 1 ] || return 0
  [ "$COLOR_TIER" -eq 0 ] && return 0

  printf '\r  %s[ unlocking .   ]%s' "$UI_YELLOW" "$UI_RESET"
  sleep 0.05 2>/dev/null || true
  printf '\r  %s[ unlocking ..  ]%s' "$UI_YELLOW" "$UI_RESET"
  sleep 0.05 2>/dev/null || true
  printf '\r  %s[ %s unlocked    ]%s\n' "$UI_GREEN" "$GFX_OK" "$UI_RESET"
}
