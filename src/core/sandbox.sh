# src/core/sandbox.sh - safe command sandbox with cd, pwd, and chmod locks
# shellcheck shell=bash
# Sourced by src/main.sh.

ALLOWED_CMDS="ls cat grep find head tail sort uniq wc cut tr base64 file strings xxd od echo printf diff du stat chmod"

SANDBOX_ROOT=""
SANDBOX=""
SANDBOX_CWD=""
SANDBOX_REL="."
READ_LOCKS_FILE=""
EXEC_LOCKS_FILE=""

sandbox_init() {
  SANDBOX_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/escape-terminal.XXXXXX")" || return 1
  READ_LOCKS_FILE="$SANDBOX_ROOT/.read_locks"
  EXEC_LOCKS_FILE="$SANDBOX_ROOT/.exec_locks"
}

sandbox_cleanup() {
  if [ -n "${SANDBOX_ROOT:-}" ] && [ -d "$SANDBOX_ROOT" ]; then
    rm -rf "$SANDBOX_ROOT"
  fi
}

sandbox_new() {
  SANDBOX="$SANDBOX_ROOT/$1"
  rm -rf "$SANDBOX"
  mkdir -p "$SANDBOX"
  SANDBOX_CWD="$SANDBOX"
  SANDBOX_REL="."
  : > "$READ_LOCKS_FILE"
  : > "$EXEC_LOCKS_FILE"
}

trim() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

sandbox_virtual_pwd() {
  if [ "$SANDBOX_REL" = "." ]; then
    printf '/room'
  else
    printf '/room/%s' "$SANDBOX_REL"
  fi
}

sandbox_prompt_label() {
  if [ "$SANDBOX_REL" = "." ]; then
    printf 'bash>'
  else
    printf 'bash:%s>' "$SANDBOX_REL"
  fi
}

# Normalize a relative path against SANDBOX_REL, clamped to sandbox root.
sandbox_norm_rel() {
  local raw="$1" base="$SANDBOX_REL" part
  local -a stack=() parts=()

  if [ "$base" != "." ]; then
    IFS='/' read -r -a stack <<< "$base"
  fi

  IFS='/' read -r -a parts <<< "$raw"
  for part in "${parts[@]}"; do
    case "$part" in
      "" | .) ;;
      ..)
        if [ "${#stack[@]}" -gt 0 ]; then
          unset 'stack[${#stack[@]}-1]'
        fi
        ;;
      *)
        stack+=("$part")
        ;;
    esac
  done

  if [ "${#stack[@]}" -eq 0 ]; then
    printf '.'
  else
    local joined
    joined="$(IFS='/'; printf '%s' "${stack[*]}")"
    printf '%s' "$joined"
  fi
}

sandbox_lock_read() {
  local rel="${1#./}"
  chmod 000 "$SANDBOX/$rel" 2>/dev/null || true
  printf '%s\n' "$rel" >> "$READ_LOCKS_FILE"
}

sandbox_lock_exec() {
  local rel="${1#./}"
  chmod 644 "$SANDBOX/$rel" 2>/dev/null || true
  printf '%s\n' "$rel" >> "$EXEC_LOCKS_FILE"
}

sandbox_lock_remove() {
  local lock_file="$1" rel="$2" tmp
  [ -f "$lock_file" ] || return 0
  tmp="${lock_file}.tmp"
  grep -Fxv "$rel" "$lock_file" > "$tmp" 2>/dev/null || : > "$tmp"
  mv "$tmp" "$lock_file"
}

sandbox_lock_has() {
  local lock_file="$1" rel="$2"
  [ -f "$lock_file" ] && grep -Fxq "$rel" "$lock_file"
}

sandbox_cap_output() {
  if head -c 1 </dev/null >/dev/null 2>&1; then
    head -c 8000
  else
    dd bs=1 count=8000 2>/dev/null
  fi
}

sandbox_cd() {
  local arg="${1:-}" new_rel new_cwd

  if [ -z "$arg" ] || [ "$arg" = "." ]; then
    [ -z "$arg" ] && { SANDBOX_REL="."; SANDBOX_CWD="$SANDBOX"; }
    return 0
  fi

  case "$arg" in
    /* | ~*)
      printf '%scd: stay inside the room sandbox (no / or ~).%s\n' "$UI_RED" "$UI_RESET"
      return 0
      ;;
  esac

  new_rel="$(sandbox_norm_rel "$arg")"
  if [ "$new_rel" = "." ]; then
    new_cwd="$SANDBOX"
  else
    new_cwd="$SANDBOX/$new_rel"
  fi

  if [ ! -d "$new_cwd" ]; then
    printf 'bash: cd: %s: No such directory\n' "$arg"
    return 0
  fi

  SANDBOX_REL="$new_rel"
  SANDBOX_CWD="$new_cwd"
}

sandbox_deny_reason() {
  local line="$1"

  case "$line" in
    *'`'* | *'$'* | *';'* | *'&'* | *'>'* | *'<'*)
      printf 'Only simple commands and pipes are allowed (no $, ;, &, >, < or backticks).'
      return 0
      ;;
  esac

  if printf '%s' "$line" | grep -Eq '(^|[[:space:]|'"'"'"])/|\.\.|~'; then
    printf 'Stay inside the sandbox: no absolute paths, no .. and no ~.'
    return 0
  fi

  case "$line" in
    *compress-program*)
      printf 'That option is not allowed here.'
      return 0
      ;;
  esac

  return 1
}

sandbox_segment_allowed() {
  local seg first

  seg="$(trim "$1")"
  [ -z "$seg" ] && return 1

  first="${seg%%[[:space:]]*}"
  case " $ALLOWED_CMDS " in
    *" $first "*) ;;
    *) return 1 ;;
  esac

  case "$seg" in
    *-exec* | *-ok* | *-delete* | *-fprint* | *-fls*) return 1 ;;
  esac

  if [ "$first" = "sort" ]; then
    case "$seg" in
      *" -o"* | *" --output"*) return 1 ;;
    esac
  fi

  return 0
}

sandbox_handle_chmod() {
  local line="$1" rest mode target rel owner_digit=0
  local -a parts

  rest="$(trim "${line#chmod}")"
  read -r -a parts <<< "$rest"
  if [ "${#parts[@]}" -lt 2 ]; then
    printf 'chmod: missing operand\n'
    return 0
  fi

  mode="${parts[0]}"
  target="${parts[1]}"
  target="${target#[\'\"]}"
  target="${target%[\'\"]}"
  rel="$(sandbox_norm_rel "$target")"

  if ! ( cd "$SANDBOX_CWD" && chmod "$mode" "$target" ) </dev/null 2>&1; then
    return 0
  fi

  case "$mode" in
    *[0-7][0-7][0-7])
      owner_digit="${mode: -3:1}"
      if [ $((owner_digit & 4)) -ne 0 ]; then
        sandbox_lock_remove "$READ_LOCKS_FILE" "$rel"
      else
        printf '%s\n' "$rel" >> "$READ_LOCKS_FILE"
      fi
      if [ $((owner_digit & 1)) -ne 0 ]; then
        sandbox_lock_remove "$EXEC_LOCKS_FILE" "$rel"
      else
        printf '%s\n' "$rel" >> "$EXEC_LOCKS_FILE"
      fi
      ;;
    *-*)
      case "$mode" in
        *r*) printf '%s\n' "$rel" >> "$READ_LOCKS_FILE" ;;
      esac
      case "$mode" in
        *x*) printf '%s\n' "$rel" >> "$EXEC_LOCKS_FILE" ;;
      esac
      ;;
    *[+=]*)
      case "$mode" in
        *r*) sandbox_lock_remove "$READ_LOCKS_FILE" "$rel" ;;
      esac
      case "$mode" in
        *x*) sandbox_lock_remove "$EXEC_LOCKS_FILE" "$rel" ;;
      esac
      ;;
  esac
}

sandbox_check_read_locks() {
  local line="$1" seg first locked base
  local -a segs

  [ -s "$READ_LOCKS_FILE" ] || return 0

  IFS='|' read -r -a segs <<< "$line"
  for seg in "${segs[@]}"; do
    seg="$(trim "$seg")"
    first="${seg%%[[:space:]]*}"
    case "$first" in
      ls | stat | file | chmod | find) continue ;;
    esac

    while IFS= read -r locked; do
      [ -z "$locked" ] && continue
      base="${locked##*/}"
      case "$seg" in
        *"$locked"* | *"$base"*)
          printf '%s: %s: Permission denied\n' "$first" "$base"
          return 1
          ;;
        *"*"* | *"?"* | *" -r"* | *" -R"*)
          if [ "$(id -u)" -eq 0 ]; then
            printf '%s: %s: Permission denied\n' "$first" "$base"
            return 1
          fi
          ;;
      esac
    done < "$READ_LOCKS_FILE"
  done
  return 0
}

sandbox_run_local_script() {
  local target="${1#./}" rel

  if [ -z "$target" ] || [[ "$target" == *" "* ]] || [[ "$target" == *"/"* ]]; then
    printf '%sCommand not allowed:%s %s\n' "$UI_RED" "$UI_RESET" "$1"
    return 0
  fi

  if [ ! -f "$SANDBOX_CWD/$target" ]; then
    printf 'bash: ./%s: No such file or directory\n' "$target"
    return 0
  fi

  rel="$(sandbox_norm_rel "$target")"
  if sandbox_lock_has "$EXEC_LOCKS_FILE" "$rel" || [ ! -x "$SANDBOX_CWD/$target" ]; then
    printf 'bash: ./%s: Permission denied\n' "$target"
    return 0
  fi

  CMD_COUNT=$((CMD_COUNT + 1))
  ( cd "$SANDBOX_CWD" && bash "./$target" ) </dev/null 2>&1 | sandbox_cap_output
}

sandbox_run() {
  local line="$1" reason seg
  local -a segs

  case "$line" in
    pwd)
      CMD_COUNT=$((CMD_COUNT + 1))
      printf '%s\n' "$(sandbox_virtual_pwd)"
      return 0
      ;;
    cd)
      CMD_COUNT=$((CMD_COUNT + 1))
      sandbox_cd ""
      return 0
      ;;
    cd\ *)
      CMD_COUNT=$((CMD_COUNT + 1))
      sandbox_cd "$(trim "${line#cd }")"
      return 0
      ;;
    ./*)
      sandbox_run_local_script "$line"
      return 0
      ;;
  esac

  if reason="$(sandbox_deny_reason "$line")"; then
    printf '%s%s%s\n' "$UI_RED" "$reason" "$UI_RESET"
    return 0
  fi

  IFS='|' read -r -a segs <<< "$line"
  for seg in "${segs[@]}"; do
    if ! sandbox_segment_allowed "$seg"; then
      printf '%sCommand not allowed:%s %s\n' "$UI_RED" "$UI_RESET" "$(trim "$seg")"
      printf 'Type %shelp%s to see what you can use.\n' "$UI_BOLD" "$UI_RESET"
      return 0
    fi
  done

  if [ "${#segs[@]}" -eq 1 ] && [ "${line%%[[:space:]]*}" = "chmod" ]; then
    CMD_COUNT=$((CMD_COUNT + 1))
    sandbox_handle_chmod "$line"
    return 0
  fi

  sandbox_check_read_locks "$line" || {
    CMD_COUNT=$((CMD_COUNT + 1))
    return 0
  }

  CMD_COUNT=$((CMD_COUNT + 1))
  ( cd "$SANDBOX_CWD" && bash -c "$line" ) </dev/null 2>&1 | sandbox_cap_output
}
