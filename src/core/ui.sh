# src/core/ui.sh - terminal capabilities, colors, and layout helpers
# shellcheck shell=bash
# shellcheck disable=SC2034
# Sourced by src/main.sh.

UI_WIDTH=76
UI_UTF8=0
COLOR_TIER=0

UI_RESET=""
UI_BOLD=""
UI_DIM=""
UI_RED=""
UI_GREEN=""
UI_YELLOW=""
UI_CYAN=""
UI_BORDER=""
UI_MUTED=""

GFX_TL="+"
GFX_TR="+"
GFX_BL="+"
GFX_BR="+"
GFX_H="="
GFX_V="|"
GFX_TH="-"
GFX_BAR_FULL="#"
GFX_BAR_EMPTY="."
GFX_PTR=">"
GFX_OK="*"
GFX_DOT_ON="*"
GFX_DOT_OFF="o"

ui_width_init() {
  local cols="${COLUMNS:-}" sz=""

  if [ -z "$cols" ] && [ -t 1 ] && command -v tput >/dev/null 2>&1; then
    cols="$(tput cols 2>/dev/null || true)"
  fi
  if [ -z "$cols" ] && [ -t 0 ] && command -v stty >/dev/null 2>&1; then
    sz="$(stty size 2>/dev/null || true)"
    case "$sz" in
      *' '*) cols="${sz##* }" ;;
    esac
  fi

  case "$cols" in
    '' | *[!0-9]*) cols=80 ;;
  esac
  [ "$cols" -lt 48 ] && cols=48
  [ "$cols" -gt 96 ] && cols=96
  UI_WIDTH=$((cols - 4))
}

ui_chars_init() {
  UI_UTF8=0
  GFX_TL="+"
  GFX_TR="+"
  GFX_BL="+"
  GFX_BR="+"
  GFX_H="="
  GFX_V="|"
  GFX_TH="-"
  GFX_BAR_FULL="#"
  GFX_BAR_EMPTY="."
  GFX_PTR=">"
  GFX_OK="*"
  GFX_DOT_ON="*"
  GFX_DOT_OFF="o"

  [ "${OPT_PLAIN:-0}" = "1" ] && return 0
  [ "${OPT_ASCII:-0}" = "1" ] && return 0

  case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in
    *UTF-8* | *utf-8* | *UTF8* | *utf8*) ;;
    *) return 0 ;;
  esac

  UI_UTF8=1
  GFX_TL="╔"
  GFX_TR="╗"
  GFX_BL="╚"
  GFX_BR="╝"
  GFX_H="═"
  GFX_V="║"
  GFX_TH="─"
  GFX_BAR_FULL="█"
  GFX_BAR_EMPTY="░"
  GFX_PTR="▸"
  GFX_OK="✓"
  GFX_DOT_ON="●"
  GFX_DOT_OFF="○"
}

ui_color_init() {
  local tcolors=""

  COLOR_TIER=0
  UI_RESET=""
  UI_BOLD=""
  UI_DIM=""
  UI_RED=""
  UI_GREEN=""
  UI_YELLOW=""
  UI_CYAN=""
  UI_BORDER=""
  UI_MUTED=""

  [ "${OPT_NO_COLOR:-0}" = "1" ] && return 0
  [ "${OPT_PLAIN:-0}" = "1" ] && return 0
  [ -n "${NO_COLOR:-}" ] && return 0
  [ -t 1 ] || return 0
  case "${TERM:-dumb}" in
    dumb | "") return 0 ;;
  esac

  COLOR_TIER=16
  case "${COLORTERM:-}" in
    truecolor | 24bit) COLOR_TIER=256 ;;
  esac
  case "${TERM:-}" in
    *-256color | *256color* | alacritty* | kitty* | wezterm* | foot*) COLOR_TIER=256 ;;
  esac
  if [ "$COLOR_TIER" -lt 256 ] && command -v tput >/dev/null 2>&1; then
    tcolors="$(tput colors 2>/dev/null || printf '8')"
    case "$tcolors" in
      '' | *[!0-9]*) tcolors=8 ;;
    esac
    [ "$tcolors" -ge 256 ] && COLOR_TIER=256
  fi

  UI_RESET=$'\033[0m'
  UI_BOLD=$'\033[1m'
  UI_DIM=$'\033[2m'

  if [ "$COLOR_TIER" -ge 256 ]; then
    UI_RED=$'\033[38;5;203m'
    UI_GREEN=$'\033[38;5;78m'
    UI_YELLOW=$'\033[38;5;221m'
    UI_CYAN=$'\033[38;5;45m'
    UI_BORDER=$'\033[38;5;38m'
    UI_MUTED=$'\033[38;5;245m'
  else
    UI_RED=$'\033[31m'
    UI_GREEN=$'\033[32m'
    UI_YELLOW=$'\033[33m'
    UI_CYAN=$'\033[36m'
    UI_BORDER=$'\033[36m'
    UI_MUTED=$'\033[2m'
  fi
}

ui_init() {
  ui_width_init
  ui_chars_init
  ui_color_init
}

ui_clear() {
  [ -t 1 ] || return 0
  printf '\033[2J\033[H'
}

ui_repeat() {
  local ch="$1" count="$2" out="" i
  for ((i = 0; i < count; i++)); do
    out+="$ch"
  done
  printf '%s' "$out"
}

ui_rule() {
  local ch="${1:-$GFX_TH}"
  printf '%s%s%s\n' "$UI_MUTED" "$(ui_repeat "$ch" "$UI_WIDTH")" "$UI_RESET"
}

ui_wrap() {
  [ $# -eq 0 ] && return 0
  printf '%s\n' "$1" | fold -s -w "$UI_WIDTH"
}

ui_box_top() {
  printf '%s%s%s%s%s\n' "$UI_BORDER" "$GFX_TL" "$(ui_repeat "$GFX_H" "$((UI_WIDTH - 2))")" "$GFX_TR" "$UI_RESET"
}

ui_box_bottom() {
  printf '%s%s%s%s%s\n' "$UI_BORDER" "$GFX_BL" "$(ui_repeat "$GFX_H" "$((UI_WIDTH - 2))")" "$GFX_BR" "$UI_RESET"
}

# Pads using plain text length so ANSI codes never misalign the right border.
ui_box_row() {
  local plain="$1" rendered="${2:-$1}"
  local inner=$((UI_WIDTH - 4))
  local pad=0

  [ "${#plain}" -lt "$inner" ] && pad=$((inner - ${#plain}))
  printf '%s%s%s %s%*s %s%s%s\n' \
    "$UI_BORDER" "$GFX_V" "$UI_RESET" \
    "$rendered" "$pad" "" \
    "$UI_BORDER" "$GFX_V" "$UI_RESET"
}

ui_bar() {
  local done="$1" total="$2" width="${3:-20}"
  local filled i out=""

  [ "$total" -le 0 ] 2>/dev/null && total=1
  filled=$((done * width / total))

  for ((i = 0; i < width; i++)); do
    if [ "$i" -lt "$filled" ]; then
      out+="$GFX_BAR_FULL"
    else
      out+="$GFX_BAR_EMPTY"
    fi
  done
  printf '%s[%s%s%s%s]%s' "$UI_MUTED" "$UI_GREEN" "$out" "$UI_RESET" "$UI_MUTED" "$UI_RESET"
}

ui_banner() {
  local plain="$APP_NAME  |  $APP_TAGLINE  |  v$APP_VERSION"
  local rich="${UI_BOLD}${APP_NAME}${UI_RESET}  ${UI_MUTED}|${UI_RESET}  ${APP_TAGLINE}  ${UI_MUTED}|${UI_RESET}  ${UI_CYAN}v${APP_VERSION}${UI_RESET}"

  if [ "${#plain}" -gt "$((UI_WIDTH - 4))" ]; then
    plain="$APP_NAME  v$APP_VERSION"
    rich="${UI_BOLD}${APP_NAME}${UI_RESET}  ${UI_CYAN}v${APP_VERSION}${UI_RESET}"
  fi

  printf '\n'
  ui_box_top
  ui_box_row "$plain" "$rich"
  ui_box_bottom
  printf '\n'
}

ui_pause() {
  [ -t 0 ] || return 0
  printf '%s' "${1:-Press Enter to continue... }"
  read -r _
}

ui_room_map() {
  local current="$1" r mark out=""

  for ((r = 1; r <= TOTAL_ROOMS; r++)); do
    if [ "$r" -lt "$current" ]; then
      mark="${UI_GREEN}${GFX_OK}${UI_RESET}"
    elif [ "$r" -eq "$current" ]; then
      mark="${UI_YELLOW}${GFX_PTR}${UI_RESET}"
    else
      mark="${UI_MUTED}${GFX_BAR_EMPTY}${UI_RESET}"
    fi
    out+="[${mark}] "
  done
  printf '%s' "$out"
}

ui_level_header() {
  local room_plain="ROOM $ROOM/$TOTAL_ROOMS  $ROOM_NAME"
  local level_plain="LEVEL $LEVEL/$LEVEL_COUNT  ${LEVEL_TITLE[$LEVEL]}"

  ui_width_init
  ui_box_top
  ui_box_row "$room_plain" "${UI_BOLD}ROOM $ROOM/$TOTAL_ROOMS${UI_RESET}  ${UI_YELLOW}${ROOM_NAME}${UI_RESET}"
  ui_box_row "$level_plain" "${UI_BOLD}LEVEL $LEVEL/$LEVEL_COUNT${UI_RESET}  ${LEVEL_TITLE[$LEVEL]}"
  ui_box_bottom

  printf '  %s  ' "$(ui_room_map "$ROOM")"
  ui_bar "$SOLVED" "$TOTAL_LEVELS"
  printf '  %d/%d solved\n' "$SOLVED" "$TOTAL_LEVELS"
  if [ "${ONLINE_MODE:-0}" -eq 1 ]; then
    if [ -n "${PARTY_CODE:-}" ]; then
      printf '  %sParty:%s %s (%s / %s)  |  type %sparty%s for live scoreboard\n' \
        "$UI_CYAN" "$UI_RESET" "$PARTY_CODE" "$ONLINE_MODE_TYPE" "$ONLINE_PACK" "$UI_BOLD" "$UI_RESET"
    else
      printf '  %sOnline:%s %s (%s)  |  type %sboard%s for rankings\n' \
        "$UI_CYAN" "$UI_RESET" "$ONLINE_KIND" "$ONLINE_PACK" "$UI_BOLD" "$UI_RESET"
    fi
  fi
  printf '\n'

  scene_draw "$ROOM" "$LEVEL"
  printf '\n'
}

ui_display_mode() {
  local charset="ASCII" colors="plain"
  [ "$UI_UTF8" -eq 1 ] && charset="UTF-8"
  if [ "$COLOR_TIER" -ge 256 ]; then
    colors="256-color"
  elif [ "$COLOR_TIER" -gt 0 ]; then
    colors="16-color"
  fi
  printf '%s / %s' "$charset" "$colors"
}

ui_status_panel() {
  local elapsed sys_info arch_info
  elapsed="$(state_elapsed)"
  sys_info="$(uname -s 2>/dev/null || printf 'Unix')"
  arch_info="$(uname -m 2>/dev/null || printf 'unknown')"

  ui_rule
  printf '  %sProgress%s : ' "$UI_BOLD" "$UI_RESET"
  ui_room_map "$ROOM"
  printf ' (%d/%d solved)\n' "$SOLVED" "$TOTAL_LEVELS"
  printf '  %sRoom%s     : %d/%d - %s\n' "$UI_BOLD" "$UI_RESET" "$ROOM" "$TOTAL_ROOMS" "$ROOM_NAME"
  printf '  %sLevel%s    : %d/%d - %s\n' "$UI_BOLD" "$UI_RESET" "$LEVEL" "$LEVEL_COUNT" "${LEVEL_TITLE[$LEVEL]}"
  printf '  %sLocation%s : %s\n' "$UI_BOLD" "$UI_RESET" "$(sandbox_virtual_pwd)"
  printf '  %sStats%s    : %d commands, %d hints, %dm %02ds\n' "$UI_BOLD" "$UI_RESET" "$CMD_COUNT" "$HINT_COUNT" "$((elapsed / 60))" "$((elapsed % 60))"
  printf '  %sSystem%s   : %s (%s)  |  %s\n' "$UI_BOLD" "$UI_RESET" "$sys_info" "$arch_info" "$(ui_display_mode)"
  if [ "${ONLINE_MODE:-0}" -eq 1 ]; then
    printf '  %sOnline%s   : %s (%s)%s\n' \
      "$UI_BOLD" "$UI_RESET" "$ONLINE_KIND" "$ONLINE_PACK" \
      "${PARTY_CODE:+  |  party $PARTY_CODE ($ONLINE_MODE_TYPE)}"
  fi
  ui_rule
}

ui_finish_card() {
  local mins="$1" secs="$2" rank="$3"

  ui_clear
  ui_banner
  ui_box_top
  ui_box_row "YOU ESCAPED" "${UI_GREEN}${UI_BOLD}YOU ESCAPED${UI_RESET}"
  ui_box_bottom
  printf '\n'
  ui_wrap "The final hatch opens onto cold night air. Every lock is behind you."
  printf '\n'
  printf '  Rooms cleared : %d/%d\n' "$TOTAL_ROOMS" "$TOTAL_ROOMS"
  printf '  Levels solved : %d/%d\n' "$SOLVED" "$TOTAL_LEVELS"
  printf '  Commands used : %d\n' "$CMD_COUNT"
  printf '  Hints used    : %d\n' "$HINT_COUNT"
  printf '  Time          : %dm %02ds\n' "$mins" "$secs"
  printf '  Rank          : %s%s%s\n\n' "$UI_YELLOW" "$rank" "$UI_RESET"
  printf 'The terminal powers down.\n'
}
