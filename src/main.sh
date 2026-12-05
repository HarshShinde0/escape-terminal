# src/main.sh - entry point, CLI options, startup
# shellcheck shell=bash
# shellcheck disable=SC2034
# Sourced by the escape-terminal launcher and tests.

# shellcheck source=core/version.sh
. "$APP_DIR/src/core/version.sh"
# shellcheck source=core/ui.sh
. "$APP_DIR/src/core/ui.sh"
# shellcheck source=core/scenes.sh
. "$APP_DIR/src/core/scenes.sh"
# shellcheck source=core/sandbox.sh
. "$APP_DIR/src/core/sandbox.sh"
# shellcheck source=core/net.sh
. "$APP_DIR/src/core/net.sh"
# shellcheck source=core/engine.sh
. "$APP_DIR/src/core/engine.sh"

usage() {
  cat <<EOF
$APP_NAME $APP_VERSION - $APP_TAGLINE

Usage: escape-terminal [options]

Options:
  -h, --help          show this help
  -V, --version       show the version
      --room N        start at room N (1-$TOTAL_ROOMS)
      --level N       start at level N (1-$MAX_LEVELS_PER_ROOM)
      --resume        resume saved progress automatically
      --new           start a fresh run from Room 1 Level 1
      --reset-save    delete saved progress and history, then exit
      --list-rooms    print room names and exit
      --no-color      disable terminal colors
      --ascii         use ASCII borders instead of UTF-8 box characters
      --plain         plain ASCII output (no unicode, no color)

Online & multiplayer options:
      --api URL       online server URL (or set ESCAPE_API_URL)
      --register [H]  create account (handle + password) for leaderboards
      --login [H]     log in to an existing account
      --logout        revoke current session token
      --online        play ranked campaign on server
      --ctf           play server-only public CTF rooms
      --host          create a 5-player party (prints 1-time join code)
      --join CODE     join a friend's party with a 1-time code
      --pack NAME     party puzzle pack: campaign (default) or ctf
      --mode TYPE     party mode: race (default) or coop
      --leaderboard [SCOPE]  show leaderboard (global, ctf, or me)

Game commands (typed while playing):
  help, hint, look, map, party, board, restart, clear, unlock CODE, quit
EOF
}

parse_args() {
  while [ $# -gt 0 ]; do
    case "$1" in
      -h | --help)
        usage
        exit 0
        ;;
      -V | --version)
        printf '%s %s\n' "$APP_NAME" "$APP_VERSION"
        exit 0
        ;;
      --list-rooms)
        OPT_LIST_ROOMS=1
        ;;
      --resume)
        OPT_RESUME=1
        ;;
      --new)
        OPT_NEW=1
        ;;
      --reset-save)
        OPT_RESET_SAVE=1
        ;;
      --no-color)
        OPT_NO_COLOR=1
        ;;
      --ascii)
        OPT_ASCII=1
        ;;
      --plain)
        OPT_PLAIN=1
        ;;
      --api)
        shift
        API_URL="${1:-}"
        ;;
      --register)
        OPT_REGISTER=1
        if [ $# -gt 1 ] && [[ "${2:-}" != -* ]]; then
          shift
          OPT_REG_HANDLE="$1"
        fi
        ;;
      --login)
        OPT_LOGIN=1
        if [ $# -gt 1 ] && [[ "${2:-}" != -* ]]; then
          shift
          OPT_LOGIN_HANDLE="$1"
        fi
        ;;
      --logout)
        OPT_LOGOUT=1
        ;;
      --online)
        OPT_ONLINE=1
        ;;
      --ctf)
        OPT_CTF=1
        ;;
      --host)
        OPT_HOST=1
        ;;
      --join)
        shift
        OPT_JOIN="${1:-}"
        ;;
      --pack)
        shift
        OPT_PACK="${1:-campaign}"
        ;;
      --mode)
        shift
        OPT_MODE="${1:-race}"
        ;;
      --leaderboard)
        OPT_LEADERBOARD=1
        if [ $# -gt 1 ] && [[ "${2:-}" != -* ]]; then
          shift
          OPT_LB_SCOPE="$1"
        fi
        ;;
      --room)
        shift
        OPT_START_ROOM="${1:-}"
        OPT_CUSTOM_START=1
        ;;
      --level)
        shift
        OPT_START_LEVEL="${1:-}"
        OPT_CUSTOM_START=1
        ;;
      *)
        printf 'Unknown option: %s\n\n' "$1" >&2
        usage >&2
        return 1
        ;;
    esac
    shift
  done

  case "$OPT_START_ROOM" in
    '' | *[!0-9]*) OPT_START_ROOM=1 ;;
  esac
  [ "$OPT_START_ROOM" -lt 1 ] && OPT_START_ROOM=1
  [ "$OPT_START_ROOM" -gt "$TOTAL_ROOMS" ] && OPT_START_ROOM=$TOTAL_ROOMS

  case "$OPT_START_LEVEL" in
    '' | *[!0-9]*) OPT_START_LEVEL=1 ;;
  esac
  [ "$OPT_START_LEVEL" -lt 1 ] && OPT_START_LEVEL=1
  [ "$OPT_START_LEVEL" -gt "$MAX_LEVELS_PER_ROOM" ] && OPT_START_LEVEL=$MAX_LEVELS_PER_ROOM

  return 0
}

on_signal_exit() {
  save_on_exit
  exit 130
}

main() {
  OPT_NO_COLOR=0
  OPT_ASCII=0
  OPT_PLAIN=0
  OPT_LIST_ROOMS=0
  OPT_RESUME=0
  OPT_NEW=0
  OPT_RESET_SAVE=0
  OPT_CUSTOM_START=0
  OPT_START_ROOM=1
  OPT_START_LEVEL=1
  OPT_REGISTER=0
  OPT_REG_HANDLE=""
  OPT_LOGIN=0
  OPT_LOGIN_HANDLE=""
  OPT_LOGOUT=0
  OPT_ONLINE=0
  OPT_CTF=0
  OPT_HOST=0
  OPT_JOIN=""
  OPT_PACK="campaign"
  OPT_MODE="race"
  OPT_LEADERBOARD=0
  OPT_LB_SCOPE="global"

  discover_rooms
  parse_args "$@" || return 1

  if [ "$OPT_LIST_ROOMS" -eq 1 ]; then
    list_rooms
    return 0
  fi

  state_init
  net_init

  if [ "$OPT_RESET_SAVE" -eq 1 ]; then
    state_clear
    [ -n "$HIST_FILE" ] && rm -f "$HIST_FILE"
    printf 'Saved progress and command history cleared.\n'
    return 0
  fi

  ui_init

  if [ "$OPT_REGISTER" -eq 1 ]; then
    net_register "$OPT_REG_HANDLE"
    return $?
  fi

  if [ "$OPT_LOGIN" -eq 1 ]; then
    net_login "$OPT_LOGIN_HANDLE"
    return $?
  fi

  if [ "$OPT_LOGOUT" -eq 1 ]; then
    net_logout
    return $?
  fi

  if [ "$OPT_LEADERBOARD" -eq 1 ]; then
    net_show_leaderboard "$OPT_LB_SCOPE"
    return $?
  fi

  if ! sandbox_init; then
    printf 'Could not create a temporary folder.\n' >&2
    return 1
  fi
  trap sandbox_cleanup EXIT
  trap on_signal_exit INT TERM HUP
  trap ui_width_init WINCH 2>/dev/null || true

  ROOM=$OPT_START_ROOM
  LEVEL=$OPT_START_LEVEL

  if [ "$OPT_HOST" -eq 1 ]; then
    net_party_create "$OPT_PACK" "$OPT_MODE" || return 1
    printf 'Party created! Share code: %s (max 5 players, %s/%s)\n' "$PARTY_CODE" "$ONLINE_PACK" "$ONLINE_MODE_TYPE"
    ui_pause "Press Enter to start... "
  elif [ -n "$OPT_JOIN" ]; then
    net_party_join "$OPT_JOIN" || return 1
  elif [ "$OPT_CTF" -eq 1 ]; then
    net_start_run "public_ctf" || return 1
  elif [ "$OPT_ONLINE" -eq 1 ]; then
    net_start_run "global" || return 1
  elif [ "$OPT_NEW" -eq 1 ]; then
    state_clear
  elif [ "$OPT_RESUME" -eq 1 ]; then
    state_maybe_resume
  elif [ "$OPT_CUSTOM_START" -eq 0 ] && [ -t 0 ]; then
    show_start_menu
  fi

  if [ "$ONLINE_MODE" -eq 0 ] && [ "$ROOM" -eq 1 ] && [ "$LEVEL" -eq 1 ] && { [ ! -t 0 ] || [ "$OPT_NEW" -eq 1 ]; }; then
    show_intro
  fi

  game_run
}
