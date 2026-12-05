# src/core/net.sh - thin HTTPS client for online CTF, party mode, and leaderboards
# shellcheck shell=bash
# shellcheck disable=SC2034
# Sourced by src/main.sh.

ONLINE_MODE=0
ONLINE_KIND="global"
ONLINE_PACK="campaign"
ONLINE_MODE_TYPE="race"
PARTY_CODE=""
RUN_ID=""

DEFAULT_API_URL="https://escape.covipel.dev"
API_URL="${ESCAPE_API_URL:-$DEFAULT_API_URL}"
API_HANDLE=""
API_TOKEN=""
AUTH_FILE=""

net_init() {
  [ -n "$STATE_DIR" ] && AUTH_FILE="$STATE_DIR/auth"
  net_load_auth
}

net_load_auth() {
  local k v
  [ -n "$AUTH_FILE" ] && [ -r "$AUTH_FILE" ] || return 0
  while IFS='=' read -r k v; do
    case "$k" in
      API_URL) [ -z "$API_URL" ] && API_URL="$v" ;;
      HANDLE) [ -z "$API_HANDLE" ] && API_HANDLE="$v" ;;
      TOKEN) [ -z "$API_TOKEN" ] && API_TOKEN="$v" ;;
    esac
  done < "$AUTH_FILE"
}

net_save_auth() {
  local tmp
  [ -n "$AUTH_FILE" ] || return 0
  tmp="${AUTH_FILE}.tmp"
  {
    printf 'API_URL=%s\n' "$API_URL"
    printf 'HANDLE=%s\n' "$API_HANDLE"
    printf 'TOKEN=%s\n' "$API_TOKEN"
  } > "$tmp" 2>/dev/null && chmod 600 "$tmp" 2>/dev/null && mv "$tmp" "$AUTH_FILE" 2>/dev/null || true
}

net_require_curl() {
  if ! command -v curl >/dev/null 2>&1; then
    printf '%sOnline mode requires curl.%s\n' "$UI_RED" "$UI_RESET" >&2
    return 1
  fi
  return 0
}

net_require_api() {
  net_require_curl || return 1
  if [ -z "$API_URL" ] && [ -t 0 ]; then
    printf 'Server URL (e.g. https://escape-terminal.workers.dev): '
    IFS= read -r API_URL
    API_URL="$(trim "$API_URL")"
  fi
  API_URL="${API_URL%/}"
  if [ -z "$API_URL" ]; then
    printf '%sSet ESCAPE_API_URL or pass --api URL for online play.%s\n' "$UI_RED" "$UI_RESET" >&2
    return 1
  fi
  return 0
}

net_kv_get() {
  local body="$1" key="$2" k v
  while IFS='=' read -r k v; do
    if [ "$k" = "$key" ]; then
      printf '%s' "$v"
      return 0
    fi
  done <<< "$body"
  return 1
}

net_req() {
  local method="$1" path="$2" payload="${3:-}" out status
  local -a args=(-sS --max-time 8 -w '\n__HTTP_CODE__=%{http_code}' -X "$method")

  [ -n "$API_TOKEN" ] && args+=(-H "Authorization: Bearer $API_TOKEN")
  if [ "$method" = "POST" ]; then
    args+=(-H "Content-Type: text/plain; charset=utf-8" --data-binary "$payload")
  fi

  if ! out="$(curl "${args[@]}" "${API_URL}${path}" 2>/dev/null)"; then
    printf 'OK=0\nERROR=Cannot reach server %s.\n' "$API_URL"
    return 1
  fi

  status="${out##*__HTTP_CODE__=}"
  out="${out%$'\n'__HTTP_CODE__=*}"
  printf '%s\n' "$out"

  case "$status" in
    2*) return 0 ;;
    *) return 1 ;;
  esac
}

net_fail() {
  local resp="$1" fallback="$2" err_msg
  err_msg="$(net_kv_get "$resp" ERROR || printf '%s' "$fallback")"
  printf '%s%s%s\n' "$UI_RED" "$err_msg" "$UI_RESET" >&2
  return 1
}

net_apply_run_meta() {
  local resp="$1" default_pack="$2" default_mode="$3"
  RUN_ID="$(net_kv_get "$resp" RUN_ID || true)"
  ONLINE_PACK="$(net_kv_get "$resp" PACK || printf '%s' "$default_pack")"
  ONLINE_MODE_TYPE="$(net_kv_get "$resp" MODE || printf '%s' "$default_mode")"
  TOTAL_ROOMS="$(net_kv_get "$resp" TOTAL_ROOMS || printf '5')"
  TOTAL_LEVELS="$(net_kv_get "$resp" TOTAL_LEVELS || printf '25')"
  ONLINE_MODE=1
}

net_read_secret() {
  local prompt="$1" val=""
  if [ -t 0 ]; then
    IFS= read -rs -p "$prompt" val
    printf '\n' >&2
  else
    IFS= read -r val || true
  fi
  printf '%s' "$val"
}

net_auth_submit() {
  local endpoint="$1" handle="$2" pass="$3" resp tok h
  resp="$(net_req POST "$endpoint" "handle=${handle}"$'\n'"password=${pass}")" || {
    net_fail "$resp" "Authentication failed."
    return 1
  }

  tok="$(net_kv_get "$resp" TOKEN || true)"
  h="$(net_kv_get "$resp" HANDLE || true)"
  [ -n "$tok" ] || return 1
  API_HANDLE="$h"
  API_TOKEN="$tok"
  net_save_auth
}

net_register() {
  local handle="${1:-}" pass="${ESCAPE_PASSWORD:-}" pass2=""
  net_require_api || return 1

  if [ -z "$handle" ] && [ -t 0 ]; then
    printf 'Choose handle (2-20 chars, letters/digits/_/-): '
    IFS= read -r handle
    handle="$(trim "$handle")"
  fi
  [ -z "$handle" ] && { printf 'Handle required.\n' >&2; return 1; }

  if [ -z "$pass" ]; then
    pass="$(net_read_secret 'Password (min 8 chars): ')"
    if [ -t 0 ]; then
      pass2="$(net_read_secret 'Confirm password: ')"
      if [ "$pass" != "$pass2" ]; then
        printf '%sPasswords do not match.%s\n' "$UI_RED" "$UI_RESET" >&2
        return 1
      fi
    fi
  fi
  if [ "${#pass}" -lt 8 ]; then
    printf '%sPassword must be at least 8 characters.%s\n' "$UI_RED" "$UI_RESET" >&2
    return 1
  fi

  net_auth_submit "/api/v1/register" "$handle" "$pass" || return 1
  printf '%sRegistered and logged in as %s.%s\n' "$UI_GREEN" "$API_HANDLE" "$UI_RESET"
}

net_login() {
  local handle="${1:-}" pass="${ESCAPE_PASSWORD:-}"
  net_require_api || return 1

  if [ -z "$handle" ] && [ -t 0 ]; then
    printf 'Handle: '
    IFS= read -r handle
    handle="$(trim "$handle")"
  fi
  [ -z "$handle" ] && { printf 'Handle required.\n' >&2; return 1; }

  [ -z "$pass" ] && pass="$(net_read_secret 'Password: ')"
  [ -z "$pass" ] && { printf 'Password required.\n' >&2; return 1; }

  net_auth_submit "/api/v1/login" "$handle" "$pass" || return 1
  printf '%sLogged in as %s.%s\n' "$UI_GREEN" "$API_HANDLE" "$UI_RESET"
}

net_logout() {
  if [ -n "$API_TOKEN" ] && [ -n "$API_URL" ] && command -v curl >/dev/null 2>&1; then
    net_req POST "/api/v1/logout" "" >/dev/null 2>&1 || true
  fi
  API_TOKEN=""
  API_HANDLE=""
  [ -n "$AUTH_FILE" ] && rm -f "$AUTH_FILE"
  printf 'Logged out.\n'
}

net_ensure_auth() {
  local pick=""
  if [ -n "$API_TOKEN" ]; then
    return 0
  fi
  if [ -t 0 ] && [ -z "${ESCAPE_HANDLE:-}" ]; then
    printf 'Account required for online leaderboards. [L]ogin or [R]egister [R]: '
    IFS= read -r pick
    pick="$(printf '%s' "$(trim "$pick")" | tr '[:upper:]' '[:lower:]')"
    case "$pick" in
      l | login) net_login "" ;;
      *) net_register "" ;;
    esac
    return $?
  fi
  net_register "${ESCAPE_HANDLE:-}"
}

net_start_run() {
  local kind="${1:-global}" resp
  net_require_api || return 1
  net_ensure_auth || return 1

  resp="$(net_req POST "/api/v1/run/start" "kind=${kind}")" || {
    net_fail "$resp" "Could not start run."
    return 1
  }

  ONLINE_KIND="$(net_kv_get "$resp" KIND || printf '%s' "$kind")"
  PARTY_CODE=""
  net_apply_run_meta "$resp" "campaign" "solo"
}

net_party_create() {
  local pack="${1:-campaign}" mode="${2:-race}" resp
  net_require_api || return 1
  net_ensure_auth || return 1

  resp="$(net_req POST "/api/v1/party/create" "pack=${pack}"$'\n'"mode=${mode}")" || {
    net_fail "$resp" "Could not create party."
    return 1
  }

  PARTY_CODE="$(net_kv_get "$resp" PARTY_CODE || true)"
  ONLINE_KIND="private_ctf"
  net_apply_run_meta "$resp" "$pack" "$mode"
}

net_party_join() {
  local code="$1" handle="${2:-${ESCAPE_HANDLE:-}}" resp tok h
  net_require_api || return 1

  code="$(printf '%s' "$(trim "$code")" | tr '[:lower:]' '[:upper:]')"
  if [ -z "$API_TOKEN" ] && [ -z "$handle" ] && [ -t 0 ]; then
    printf 'Nickname for party %s: ' "$code"
    IFS= read -r handle
    handle="$(trim "$handle")"
  fi

  resp="$(net_req POST "/api/v1/party/join" "code=${code}"$'\n'"handle=${handle}")" || {
    net_fail "$resp" "Could not join party."
    return 1
  }

  tok="$(net_kv_get "$resp" TOKEN || true)"
  h="$(net_kv_get "$resp" HANDLE || true)"
  if [ -n "$tok" ]; then
    API_TOKEN="$tok"
    API_HANDLE="$h"
    net_save_auth
  fi

  PARTY_CODE="$(net_kv_get "$resp" PARTY_CODE || printf '%s' "$code")"
  ONLINE_KIND="private_ctf"
  net_apply_run_meta "$resp" "campaign" "race"
}

net_safe_relpath() {
  local rel="$1"
  [ -n "$rel" ] || return 1
  case "$rel" in
    /* | *..* | *~* | *'$'* | *'`'*) return 1 ;;
  esac
  return 0
}

net_b64_decode() {
  local b64="$1"
  if printf '%s\n' "$b64" | base64 -d 2>/dev/null; then
    return 0
  fi
  printf '%s\n' "$b64" | base64 -D 2>/dev/null
}

net_fetch_level() {
  local resp fin line fpath fmode fb64 lkind lpath dir
  resp="$(net_req GET "/api/v1/run/level?run_id=${RUN_ID}")" || {
    net_fail "$resp" "Failed to fetch level."
    return 1
  }

  fin="$(net_kv_get "$resp" FINISHED || printf '0')"
  if [ "$fin" = "1" ]; then
    ROOM=$((TOTAL_ROOMS + 1))
    return 2
  fi

  ROOM="$(net_kv_get "$resp" ROOM || printf '1')"
  LEVEL="$(net_kv_get "$resp" LEVEL || printf '1')"
  ROOM_NAME="$(net_kv_get "$resp" ROOM_NAME || printf 'Room %s' "$ROOM")"
  ROOM_INTRO="$(net_kv_get "$resp" ROOM_INTRO || printf '')"
  ROOM_DONE="$(net_kv_get "$resp" ROOM_DONE || printf '')"
  LEVEL_COUNT="$(net_kv_get "$resp" LEVEL_COUNT || printf '5')"
  TOTAL_ROOMS="$(net_kv_get "$resp" TOTAL_ROOMS || printf '5')"
  TOTAL_LEVELS="$(net_kv_get "$resp" TOTAL_LEVELS || printf '25')"
  SOLVED="$(net_kv_get "$resp" SOLVED || printf '0')"
  HINT_COUNT="$(net_kv_get "$resp" HINT_COUNT || printf '0')"
  SAVED_ELAPSED="$(net_kv_get "$resp" ELAPSED || printf '0')"
  START_TIME=$SECONDS

  LEVEL_TITLE[LEVEL]="$(net_kv_get "$resp" TITLE || printf 'Level %s' "$LEVEL")"
  LEVEL_STORY[LEVEL]="$(net_kv_get "$resp" STORY || printf '')"
  LEVEL_DONE[LEVEL]="$(net_kv_get "$resp" DONE || printf '')"
  LEVEL_HINT[LEVEL]=""

  sandbox_new "online_r${ROOM}_l${LEVEL}"

  while IFS= read -r line; do
    case "$line" in
      FILE\|*)
        IFS='|' read -r _ fpath fmode fb64 <<< "$line"
        net_safe_relpath "$fpath" || continue
        dir="$(dirname "$fpath")"
        [ "$dir" != "." ] && mkdir -p "$SANDBOX/$dir"
        net_b64_decode "$fb64" > "$SANDBOX/$fpath"
        chmod "${fmode:-644}" "$SANDBOX/$fpath" 2>/dev/null || true
        ;;
      LOCK\|*)
        IFS='|' read -r _ lkind lpath <<< "$line"
        net_safe_relpath "$lpath" || continue
        case "$lkind" in
          read) sandbox_lock_read "$lpath" ;;
          exec) sandbox_lock_exec "$lpath" ;;
        esac
        ;;
    esac
  done <<< "$resp"
  return 0
}

net_fetch_hint() {
  local resp hint_txt hc
  resp="$(net_req POST "/api/v1/run/hint" "run_id=${RUN_ID}")" || {
    net_fail "$resp" "Could not fetch hint."
    return 1
  }
  hint_txt="$(net_kv_get "$resp" HINT || printf 'No hint available.')"
  hc="$(net_kv_get "$resp" HINT_COUNT || printf '%s' "$HINT_COUNT")"
  HINT_COUNT="$hc"
  printf '%sHint:%s ' "$UI_YELLOW" "$UI_RESET"
  ui_wrap "$hint_txt"
}

net_verify_code() {
  local code="$1" resp ok fin next_r next_l
  resp="$(net_req POST "/api/v1/verify" "run_id=${RUN_ID}"$'\n'"code=${code}")" || {
    net_fail "$resp" "Verification request failed."
    return 1
  }
  ok="$(net_kv_get "$resp" OK || printf '0')"
  if [ "$ok" != "1" ]; then
    printf '%sThe lock stays shut. Wrong code.%s\n' "$UI_RED" "$UI_RESET"
    return 1
  fi

  SOLVED="$(net_kv_get "$resp" SOLVED || printf '%d' $((SOLVED + 1)))"
  fin="$(net_kv_get "$resp" FINISHED || printf '0')"
  next_r="$(net_kv_get "$resp" NEXT_ROOM || printf '%d' "$ROOM")"
  next_l="$(net_kv_get "$resp" NEXT_LEVEL || printf '%d' $((LEVEL + 1)))"

  scene_unlock_flash
  printf '\n%s* click *  The lock opens.%s\n' "$UI_GREEN" "$UI_RESET"
  [ -n "${LEVEL_DONE[$LEVEL]:-}" ] && ui_wrap "${LEVEL_DONE[$LEVEL]}"
  ui_pause

  if [ "$fin" = "1" ]; then
    ROOM=$((TOTAL_ROOMS + 1))
    LEVEL=1
  else
    ROOM="$next_r"
    LEVEL="$next_l"
  fi
  return 0
}

net_show_party() {
  local resp mode pack cnt maxp total_l line h r l s hc el is_done mark
  [ -n "$PARTY_CODE" ] || { printf 'Not in a party.\n'; return 0; }
  resp="$(net_req GET "/api/v1/party/${PARTY_CODE}")" || {
    net_fail "$resp" "Could not fetch party status."
    return 1
  }
  mode="$(net_kv_get "$resp" MODE || printf 'race')"
  pack="$(net_kv_get "$resp" PACK || printf 'campaign')"
  cnt="$(net_kv_get "$resp" COUNT || printf '1')"
  maxp="$(net_kv_get "$resp" MAX_PLAYERS || printf '5')"
  total_l="$(net_kv_get "$resp" TOTAL_LEVELS || printf '%s' "$TOTAL_LEVELS")"

  ui_rule
  printf '  %sParty %s%s  [%s / %s]  (%s/%s players)\n' "$UI_BOLD" "$PARTY_CODE" "$UI_RESET" "$mode" "$pack" "$cnt" "$maxp"
  while IFS= read -r line; do
    case "$line" in
      PLAYER\|*)
        IFS='|' read -r _ h r l s hc el is_done <<< "$line"
        mark=""
        [ "$is_done" = "1" ] && mark=" [DONE]"
        printf '    %-16s R%s L%s  (%s/%s)  %s hints  %dm %02ds%s\n' \
          "$h" "$r" "$l" "$s" "$total_l" "$hc" "$((el / 60))" "$((el % 60))" "$mark"
        ;;
    esac
  done <<< "$resp"
  ui_rule
}

net_show_leaderboard() {
  local scope="${1:-global}" resp line idx h s hc el grade pack found=0
  net_require_api || return 1
  resp="$(net_req GET "/api/v1/leaderboard?scope=${scope}")" || {
    net_fail "$resp" "Could not load leaderboard."
    return 1
  }

  printf '\n%sLEADERBOARD (%s)%s\n' "$UI_BOLD" "$scope" "$UI_RESET"
  ui_rule
  printf '  %-4s %-18s %-8s %-7s %-8s %-5s %s\n' "#" "HANDLE" "SOLVED" "HINTS" "TIME" "RANK" "PACK"
  while IFS= read -r line; do
    case "$line" in
      BOARD\|*)
        found=1
        IFS='|' read -r _ idx h s hc el grade pack <<< "$line"
        printf '  %-4s %-18s %-8s %-7s %2dm %02ds  %-5s %s\n' \
          "$idx" "$h" "$s" "$hc" "$((el / 60))" "$((el % 60))" "$grade" "$pack"
        ;;
    esac
  done <<< "$resp"
  [ "$found" -eq 0 ] && printf '  No runs recorded yet.\n'
  ui_rule
}
