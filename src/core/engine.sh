# src/core/engine.sh - game loop and room/level loader
# shellcheck shell=bash
# shellcheck disable=SC2034
# Sourced by src/main.sh.

ROOM=1
LEVEL=1
SOLVED=0
CMD_COUNT=0
HINT_COUNT=0
SAVED_ELAPSED=0
START_TIME=$SECONDS

STATE_DIR=""
SAVE_FILE=""
HIST_FILE=""

ROOM_NAME=""
ROOM_INTRO=""
ROOM_DONE=""
LEVEL_COUNT=0

LEVEL_TITLE=()
LEVEL_STORY=()
LEVEL_HASH=()
LEVEL_SALT=()
LEVEL_HINT=()
LEVEL_DONE=()
LEVEL_SETUP=()

sha256_str() {
  local input="$1" out=""
  if command -v sha256sum >/dev/null 2>&1; then
    out="$(printf '%s' "$input" | sha256sum)"
    printf '%s' "${out%% *}"
  elif command -v shasum >/dev/null 2>&1; then
    out="$(printf '%s' "$input" | shasum -a 256)"
    printf '%s' "${out%% *}"
  elif command -v sha256 >/dev/null 2>&1; then
    printf '%s' "$input" | sha256 -q
  elif command -v openssl >/dev/null 2>&1; then
    out="$(printf '%s' "$input" | openssl dgst -sha256 -r)"
    printf '%s' "${out%% *}"
  else
    printf '%s' "$input" | cksum | tr ' ' ':'
  fi
}

gen_rand() {
  local val=""
  if [ -r /dev/urandom ] && command -v od >/dev/null 2>&1; then
    val="$(od -An -N2 -tu2 /dev/urandom 2>/dev/null | tr -dc '0-9')"
  fi
  [ -n "$val" ] || val="$RANDOM"
  printf '%s' "$val"
}

gen_pin() {
  local min="${1:-1000}" max="${2:-9999}" span n
  span=$((max - min + 1))
  n="$(gen_rand)"
  printf '%d' $((min + (n % span)))
}

gen_pick() {
  local idx
  idx=$(($(gen_rand) % $# + 1))
  printf '%s' "${!idx}"
}

set_level_answer() {
  local lvl="$1" raw="$2" norm salt
  norm="$(printf '%s' "$raw" | tr '[:lower:]' '[:upper:]')"
  salt="r${ROOM}l${lvl}_$(gen_rand)_$$"
  LEVEL_SALT[lvl]="$salt"
  LEVEL_HASH[lvl]="$(sha256_str "${salt}:${norm}")"
}

state_init() {
  local base="" sys

  if [ -n "${XDG_STATE_HOME:-}" ]; then
    base="$XDG_STATE_HOME"
  elif [ -n "${HOME:-}" ]; then
    sys="$(uname -s 2>/dev/null || printf 'Linux')"
    case "$sys" in
      Darwin) base="$HOME/Library/Application Support" ;;
      *) base="$HOME/.local/state" ;;
    esac
  fi
  [ -z "$base" ] && return 0

  STATE_DIR="$base/$APP_PKG"
  if ! mkdir -p "$STATE_DIR" 2>/dev/null; then
    STATE_DIR="${HOME:-}/.escape-terminal"
    mkdir -p "$STATE_DIR" 2>/dev/null || { STATE_DIR=""; return 0; }
  fi
  chmod 700 "$STATE_DIR" 2>/dev/null || true

  SAVE_FILE="$STATE_DIR/save"
  HIST_FILE="$STATE_DIR/history"
  HISTSIZE=500
  HISTFILESIZE=500
  HISTCONTROL=ignoredups
  history -r "$HIST_FILE" 2>/dev/null || true
}

state_elapsed() {
  printf '%d' $((SAVED_ELAPSED + SECONDS - START_TIME))
}

state_save() {
  local target_room="${1:-$ROOM}" target_level="${2:-$LEVEL}" tmp
  [ -n "$SAVE_FILE" ] || return 0

  tmp="${SAVE_FILE}.tmp"
  {
    printf 'ROOM=%d\n' "$target_room"
    printf 'LEVEL=%d\n' "$target_level"
    printf 'SOLVED=%d\n' "$SOLVED"
    printf 'CMD_COUNT=%d\n' "$CMD_COUNT"
    printf 'HINT_COUNT=%d\n' "$HINT_COUNT"
    printf 'ELAPSED=%d\n' "$(state_elapsed)"
  } > "$tmp" 2>/dev/null && chmod 600 "$tmp" 2>/dev/null && mv "$tmp" "$SAVE_FILE" 2>/dev/null || true
}

state_save_history() {
  if [ -n "$HIST_FILE" ]; then
    history -w "$HIST_FILE" 2>/dev/null || true
    chmod 600 "$HIST_FILE" 2>/dev/null || true
  fi
}

state_clear() {
  [ -n "$SAVE_FILE" ] && rm -f "$SAVE_FILE"
}

state_reset_all() {
  state_clear
  [ -n "$HIST_FILE" ] && rm -f "$HIST_FILE"
  history -c 2>/dev/null || true
}

state_read_values() {
  local k v
  SAVE_ROOM=1
  SAVE_LEVEL=1
  SAVE_SOLVED=0
  SAVE_CMDS=0
  SAVE_HINTS=0
  SAVE_ELAPSED=0

  [ -n "$SAVE_FILE" ] && [ -r "$SAVE_FILE" ] || return 1

  while IFS='=' read -r k v; do
    case "$v" in
      '' | *[!0-9]*) continue ;;
    esac
    case "$k" in
      ROOM) SAVE_ROOM="$v" ;;
      LEVEL) SAVE_LEVEL="$v" ;;
      SOLVED) SAVE_SOLVED="$v" ;;
      CMD_COUNT) SAVE_CMDS="$v" ;;
      HINT_COUNT) SAVE_HINTS="$v" ;;
      ELAPSED) SAVE_ELAPSED="$v" ;;
    esac
  done < "$SAVE_FILE"

  [ "$SAVE_ROOM" -ge 1 ] && [ "$SAVE_ROOM" -le "$TOTAL_ROOMS" ] || return 1
  [ "$SAVE_LEVEL" -ge 1 ] && [ "$SAVE_LEVEL" -le "$MAX_LEVELS_PER_ROOM" ] || return 1
  return 0
}

state_apply_loaded() {
  ROOM="$SAVE_ROOM"
  LEVEL="$SAVE_LEVEL"
  SOLVED="$SAVE_SOLVED"
  CMD_COUNT="$SAVE_CMDS"
  HINT_COUNT="$SAVE_HINTS"
  SAVED_ELAPSED="$SAVE_ELAPSED"
  START_TIME=$SECONDS
}

state_has_progress() {
  state_read_values || return 1
  if [ "$SAVE_ROOM" -eq 1 ] && [ "$SAVE_LEVEL" -eq 1 ] && [ "$SAVE_SOLVED" -eq 0 ] && [ "$SAVE_CMDS" -eq 0 ]; then
    return 1
  fi
  return 0
}

state_maybe_resume() {
  state_has_progress || return 0
  if [ "${OPT_RESUME:-0}" -eq 1 ]; then
    state_apply_loaded
  fi
}

show_controls() {
  ui_clear
  ui_banner
  ui_wrap "Every room hides codes inside files, hidden folders, logs, and locked scripts. Use real bash commands inside the sandbox to find the code, then run unlock CODE."
  printf '\n'
  print_help
  ui_pause "\nPress Enter to return to menu... "
}

discover_rooms() {
  local count=0 d
  for d in "$APP_DIR"/src/rooms/room*; do
    [ -f "$d/room.sh" ] && count=$((count + 1))
  done
  if [ "$count" -gt 0 ]; then
    TOTAL_ROOMS="$count"
    TOTAL_LEVELS=$((TOTAL_ROOMS * MAX_LEVELS_PER_ROOM))
  fi
}

show_online_menu() {
  local choice pmode ppack pcode
  while :; do
    ui_clear
    ui_banner
    printf '  %sServer:%s %s  |  %sHandle:%s %s\n\n' \
      "$UI_BOLD" "$UI_RESET" "${API_URL:-unset}" \
      "$UI_BOLD" "$UI_RESET" "${API_HANDLE:-guest}"
    printf '  %s1. PUBLIC CTF%s    Play server-only CTF rooms\n' "$UI_GREEN" "$UI_RESET"
    printf '  %s2. GLOBAL RUN%s    Play ranked campaign on server\n' "$UI_BOLD" "$UI_RESET"
    printf '  %s3. HOST PARTY%s    Create 5-player party (1-time code)\n' "$UI_CYAN" "$UI_RESET"
    printf '  %s4. JOIN PARTY%s    Join friend party with code\n' "$UI_YELLOW" "$UI_RESET"
    printf '  %s5. LEADERBOARD%s   View Global / Public CTF / Personal\n' "$UI_DIM" "$UI_RESET"
    printf '  %s6. ACCOUNT%s       Login, register, or logout\n' "$UI_DIM" "$UI_RESET"
    printf '  %s7. BACK%s          Return to main menu\n' "$UI_DIM" "$UI_RESET"
    printf '\nSelect [1]: '
    if ! IFS= read -r choice; then
      return 1
    fi
    choice="$(printf '%s' "$(trim "$choice")" | tr '[:upper:]' '[:lower:]')"
    case "$choice" in
      "" | 1)
        net_start_run "public_ctf" && return 0
        ui_pause "Press Enter... "
        ;;
      2)
        net_start_run "global" && return 0
        ui_pause "Press Enter... "
        ;;
      3)
        printf 'Pack [campaign/ctf] (campaign): '
        IFS= read -r ppack
        ppack="$(trim "${ppack:-campaign}")"
        [ "$ppack" != "ctf" ] && ppack="campaign"
        printf 'Mode [race/coop] (race): '
        IFS= read -r pmode
        pmode="$(trim "${pmode:-race}")"
        [ "$pmode" != "coop" ] && pmode="race"
        if net_party_create "$ppack" "$pmode"; then
          printf '\n%sParty created! Share code: %s%s (max 5 players, %s/%s)\n' \
            "$UI_GREEN" "$PARTY_CODE" "$UI_RESET" "$ONLINE_PACK" "$ONLINE_MODE_TYPE"
          ui_pause "Press Enter to start... "
          return 0
        fi
        ui_pause "Press Enter... "
        ;;
      4)
        printf 'Enter party code (e.g. CELL-7492): '
        IFS= read -r pcode
        pcode="$(trim "$pcode")"
        if [ -n "$pcode" ] && net_party_join "$pcode"; then
          return 0
        fi
        ui_pause "Press Enter... "
        ;;
      5)
        net_show_leaderboard "global" || true
        net_show_leaderboard "ctf" || true
        ui_pause "\nPress Enter... "
        ;;
      6)
        printf '[L]ogin, [R]egister, or log[O]ut? '
        IFS= read -r pcode
        pcode="$(printf '%s' "$(trim "$pcode")" | tr '[:upper:]' '[:lower:]')"
        case "$pcode" in
          l | login) net_login "" || true ;;
          r | register) net_register "" || true ;;
          o | logout) net_logout ;;
        esac
        ui_pause "Press Enter... "
        ;;
      7 | b | back)
        return 1
        ;;
      *)
        printf 'Choose 1-7.\n'
        ui_pause "Press Enter... "
        ;;
    esac
  done
}

show_start_menu() {
  local choice has_save=0 saved_room_name="" first_label first_desc

  while :; do
    has_save=0
    if state_has_progress; then
      has_save=1
      load_room "$SAVE_ROOM"
      saved_room_name="$ROOM_NAME"
    fi

    ui_clear
    ui_banner

    if [ "$has_save" -eq 1 ]; then
      printf '  %sSaved Run:%s Room %d/%d (%s)  |  Level %d/%d  |  %d/%d solved  |  %dm %02ds\n\n' \
        "$UI_YELLOW" "$UI_RESET" \
        "$SAVE_ROOM" "$TOTAL_ROOMS" "$saved_room_name" \
        "$SAVE_LEVEL" "$MAX_LEVELS_PER_ROOM" \
        "$SAVE_SOLVED" "$TOTAL_LEVELS" \
        "$((SAVE_ELAPSED / 60))" "$((SAVE_ELAPSED % 60))"
      first_label="1. RESUME"
      first_desc="Continue from Room $SAVE_ROOM, Level $SAVE_LEVEL"
    else
      first_label="1. START "
      first_desc="Begin escape run (Room 1, Level 1)"
    fi

    printf '  %s%-9s%s     %s\n' "$UI_GREEN" "$first_label" "$UI_RESET" "$first_desc"
    printf '  %s2. NEW%s         Start fresh from Room 1, Level 1\n' "$UI_BOLD" "$UI_RESET"
    printf '  %s3. ONLINE%s      Multiplayer party (up to 5), CTF & leaderboards\n' "$UI_CYAN" "$UI_RESET"
    printf '  %s4. RESET%s       Wipe saved progress and command history\n' "$UI_RED" "$UI_RESET"
    printf '  %s5. CONTROLS%s    How to play and commands\n' "$UI_DIM" "$UI_RESET"
    printf '  %s6. QUIT%s        Exit\n' "$UI_DIM" "$UI_RESET"
    printf '\nSelect [1]: '
    if ! IFS= read -r choice; then
      exit 0
    fi
    choice="$(printf '%s' "$(trim "$choice")" | tr '[:upper:]' '[:lower:]')"
    case "$choice" in
      "" | 1 | r | resume | s | start)
        if [ "$has_save" -eq 1 ]; then
          state_apply_loaded
        else
          ROOM=1
          LEVEL=1
        fi
        return 0
        ;;
      2 | n | new)
        state_clear
        ROOM=1
        LEVEL=1
        return 0
        ;;
      3 | o | online)
        if show_online_menu; then
          return 0
        fi
        ;;
      4 | x | reset)
        state_reset_all
        printf '\n%sSaved progress and command history cleared.%s\n' "$UI_YELLOW" "$UI_RESET"
        ui_pause "Press Enter... "
        ;;
      5 | c | controls)
        show_controls
        ;;
      6 | q | quit | exit)
        exit 0
        ;;
      *)
        printf 'Choose 1-6.\n'
        ui_pause "Press Enter... "
        ;;
    esac
  done
}

load_room() {
  local n="$1" l

  ROOM_NAME=""
  ROOM_INTRO=""
  ROOM_DONE=""
  LEVEL_COUNT=0
  LEVEL_TITLE=()
  LEVEL_STORY=()
  LEVEL_HASH=()
  LEVEL_SALT=()
  LEVEL_HINT=()
  LEVEL_DONE=()
  LEVEL_SETUP=()

  # shellcheck source=../rooms/room1/room.sh
  . "$APP_DIR/src/rooms/room$n/room.sh"

  for ((l = 1; l <= LEVEL_COUNT; l++)); do
    # shellcheck source=../rooms/room1/level1.sh
    . "$APP_DIR/src/rooms/room$n/level$l.sh"
  done
}

list_rooms() {
  local r
  for ((r = 1; r <= TOTAL_ROOMS; r++)); do
    load_room "$r"
    printf 'Room %d/%d: %-18s (%d levels)\n' "$r" "$TOTAL_ROOMS" "$ROOM_NAME" "$LEVEL_COUNT"
  done
}

setup_level() {
  if [ "$ONLINE_MODE" -eq 1 ]; then
    net_fetch_level
    return $?
  fi
  local fn="${LEVEL_SETUP[$LEVEL]}"

  sandbox_new "room${ROOM}_level${LEVEL}"
  "$fn"
}

check_code() {
  local code got want_hash salt got_hash
  code="$(trim "$1")"
  [ -n "$code" ] || return 1

  want_hash="${LEVEL_HASH[$LEVEL]:-}"
  salt="${LEVEL_SALT[$LEVEL]:-}"
  [ -n "$want_hash" ] || return 1

  got="$(printf '%s' "$code" | tr '[:lower:]' '[:upper:]')"
  got_hash="$(sha256_str "${salt}:${got}")"
  [ "$got_hash" = "$want_hash" ]
}

print_help() {
  printf '%sGAME COMMANDS%s\n' "$UI_BOLD" "$UI_RESET"
  printf '  help            show this help\n'
  printf '  hint            show a hint for the current level\n'
  printf '  look            redraw the room scene and prompt\n'
  printf '  map             show overall progress and stats\n'
  printf '  restart         rebuild the current level files\n'
  printf '  clear           clear the screen\n'
  printf '  unlock CODE     try to open the door (number or word)\n'
  if [ "$ONLINE_MODE" -eq 1 ]; then
    printf '  party           show live 5-player party scoreboard\n'
    printf '  board           show online leaderboard\n'
  fi
  printf '  quit            leave the game\n'
  printf '\n%sSANDBOX COMMANDS%s  (cd, pwd, ./script, and | pipes work)\n' "$UI_BOLD" "$UI_RESET"
  printf '  %s\n' "$ALLOWED_CMDS"
  printf '\nExample:  grep -r CODE . | head\n'
  printf 'Every command runs inside this level sandbox.\n'
}

try_unlock() {
  local code="$1" next_room next_level

  if [ "$ONLINE_MODE" -eq 1 ]; then
    net_verify_code "$code"
    return $?
  fi

  if ! check_code "$code"; then
    printf '%sThe lock stays shut. Wrong code.%s\n' "$UI_RED" "$UI_RESET"
    return 1
  fi

  SOLVED=$((SOLVED + 1))
  next_room="$ROOM"
  next_level=$((LEVEL + 1))
  if [ "$next_level" -gt "$LEVEL_COUNT" ]; then
    next_room=$((ROOM + 1))
    next_level=1
  fi
  if [ "$next_room" -le "$TOTAL_ROOMS" ]; then
    state_save "$next_room" "$next_level"
  else
    state_clear
  fi
  state_save_history

  scene_unlock_flash
  printf '\n%s* click *  The lock opens.%s\n' "$UI_GREEN" "$UI_RESET"
  if [ -n "${LEVEL_DONE[$LEVEL]}" ]; then
    ui_wrap "${LEVEL_DONE[$LEVEL]}"
  fi
  ui_pause
  return 0
}

show_level_prompt() {
  ui_clear
  ui_level_header

  if [ "$LEVEL" -eq 1 ]; then
    ui_wrap "$ROOM_INTRO"
    printf '\n'
  fi
  ui_wrap "${LEVEL_STORY[$LEVEL]}"
  printf '\n%sExplore the sandbox with ls, cd, grep, find, chmod, pipes. Type help if needed.%s\n' "$UI_DIM" "$UI_RESET"
}

save_on_exit() {
  if [ "$ONLINE_MODE" -eq 0 ] && [ "$ROOM" -le "$TOTAL_ROOMS" ]; then
    if [ "$ROOM" -gt 1 ] || [ "$LEVEL" -gt 1 ] || [ "$SOLVED" -gt 0 ] || [ "$CMD_COUNT" -gt 0 ]; then
      state_save "$ROOM" "$LEVEL"
    fi
  fi
  state_save_history
}

play_level() {
  local line prompt rc=0

  setup_level || rc=$?
  if [ "$rc" -eq 2 ]; then
    return 0
  elif [ "$rc" -ne 0 ]; then
    exit 1
  fi
  show_level_prompt

  while :; do
    if [ -t 0 ]; then
      if [ -n "$UI_GREEN" ]; then
        prompt=$'\n\001'"$UI_GREEN"$'\002'"$(sandbox_prompt_label)"$'\001'"$UI_RESET"$'\002 '
      else
        prompt=$'\n'"$(sandbox_prompt_label) "
      fi
      set -o history
      if ! IFS= read -re -p "$prompt" line; then
        set +o history
        printf '\n%sThe terminal goes dark.%s\n' "$UI_DIM" "$UI_RESET"
        save_on_exit
        exit 0
      fi
      set +o history
    else
      printf '\n%s%s%s ' "$UI_GREEN" "$(sandbox_prompt_label)" "$UI_RESET"
      if ! IFS= read -r line; then
        printf '\n%sThe terminal goes dark.%s\n' "$UI_DIM" "$UI_RESET"
        save_on_exit
        exit 0
      fi
    fi

    line="$(trim "$line")"
    [ -z "$line" ] && continue
    history -s "$line" 2>/dev/null || true

    case "$line" in
      help | \?)
        print_help
        ;;
      hint)
        if [ "$ONLINE_MODE" -eq 1 ]; then
          net_fetch_hint
        else
          HINT_COUNT=$((HINT_COUNT + 1))
          save_on_exit
          printf '%sHint:%s ' "$UI_YELLOW" "$UI_RESET"
          ui_wrap "${LEVEL_HINT[$LEVEL]}"
        fi
        ;;
      party)
        if [ "$ONLINE_MODE" -eq 1 ]; then
          net_show_party
        else
          printf 'Offline mode. Start with --host or --join for party play.\n'
        fi
        ;;
      board | leaderboard)
        if [ "$ONLINE_MODE" -eq 1 ]; then
          if [ "$ONLINE_PACK" = "ctf" ] && [ -z "$PARTY_CODE" ]; then
            net_show_leaderboard "ctf"
          else
            net_show_leaderboard "global"
          fi
        else
          printf 'Offline mode. Run escape-terminal --leaderboard for online rankings.\n'
        fi
        ;;
      look)
        show_level_prompt
        ;;
      map | status)
        ui_status_panel
        ;;
      restart)
        setup_level
        printf 'Level files restored.\n'
        ;;
      clear)
        ui_clear
        ;;
      quit | exit)
        save_on_exit
        printf 'Progress saved. You leave the terminal behind.\n'
        exit 0
        ;;
      unlock)
        printf 'Usage: unlock CODE\n'
        ;;
      unlock\ *)
        if try_unlock "${line#unlock }"; then
          return 0
        fi
        ;;
      *)
        sandbox_run "$line"
        ;;
    esac
  done
}

finish_game() {
  local elapsed rank

  elapsed="$(state_elapsed)"
  if [ "$ONLINE_MODE" -eq 0 ]; then
    state_clear
  fi
  state_save_history

  if [ "$HINT_COUNT" -eq 0 ]; then
    rank="S"
  elif [ "$HINT_COUNT" -le 4 ]; then
    rank="A"
  elif [ "$HINT_COUNT" -le 9 ]; then
    rank="B"
  else
    rank="C"
  fi

  ui_finish_card "$((elapsed / 60))" "$((elapsed % 60))" "$rank"
}

game_run_online() {
  local prev_room prev_done
  while [ "$ROOM" -le "$TOTAL_ROOMS" ]; do
    prev_room="$ROOM"
    play_level
    if [ "$ROOM" -gt "$prev_room" ] && [ "$ROOM" -le "$TOTAL_ROOMS" ]; then
      prev_done="$ROOM_DONE"
      ui_clear
      ui_rule
      printf '  %sROOM %d CLEARED%s  %s\n' "$UI_GREEN" "$prev_room" "$UI_RESET" "$ROOM_NAME"
      ui_rule
      [ -n "$prev_done" ] && ui_wrap "$prev_done"
      ui_pause
    fi
  done

  finish_game
}

game_run() {
  if [ "$ONLINE_MODE" -eq 1 ]; then
    game_run_online
    return 0
  fi

  while [ "$ROOM" -le "$TOTAL_ROOMS" ]; do
    load_room "$ROOM"

    while [ "$LEVEL" -le "$LEVEL_COUNT" ]; do
      play_level
      LEVEL=$((LEVEL + 1))
    done

    if [ "$ROOM" -lt "$TOTAL_ROOMS" ]; then
      ui_clear
      ui_rule
      printf '  %sROOM %d CLEARED%s  %s\n' "$UI_GREEN" "$ROOM" "$UI_RESET" "$ROOM_NAME"
      ui_rule
      ui_wrap "$ROOM_DONE"
      ui_pause
    fi

    ROOM=$((ROOM + 1))
    LEVEL=1
  done

  finish_game
}

show_intro() {
  ui_clear
  ui_banner
  ui_wrap "You wake up locked inside an underground facility. Five rooms, five levels each, one terminal."
  printf '\n'
  ui_wrap "Every room hides codes inside real files, hidden paths, logs, and locked scripts. Use bash commands to uncover them and unlock each door."
  printf '\n'
  printf '  %shelp%s     show commands\n' "$UI_BOLD" "$UI_RESET"
  printf '  %shint%s     help when stuck\n' "$UI_BOLD" "$UI_RESET"
  printf '  %slook%s     redraw room view\n' "$UI_BOLD" "$UI_RESET"
  printf '  %smap%s      check progress\n' "$UI_BOLD" "$UI_RESET"
  printf '  %sunlock%s   try a code\n' "$UI_BOLD" "$UI_RESET"
  printf '  %squit%s     give up\n' "$UI_BOLD" "$UI_RESET"
  printf '\n'
  ui_wrap "Everything runs inside a disposable sandbox. Your real files are safe."
  ui_pause "\nPress Enter to begin... "
}
