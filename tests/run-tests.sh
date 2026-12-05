#!/usr/bin/env bash
# tests/run-tests.sh - automated test suite for Escape Terminal
# shellcheck disable=SC2034

set -u

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export APP_DIR

# shellcheck source=../src/main.sh
. "$APP_DIR/src/main.sh"

PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL: %s\n' "$1"; }
assert_ok() {
  local msg="$1"
  shift
  if "$@"; then
    pass
  else
    fail "$msg"
  fi
}

OPT_NO_COLOR=1
OPT_PLAIN=1
ui_init

TEST_STATE_HOME="$(mktemp -d "${TMPDIR:-/tmp}/escape-state.XXXXXX")"
export XDG_STATE_HOME="$TEST_STATE_HOME"

cleanup_all() {
  sandbox_cleanup
  rm -rf "$TEST_STATE_HOME"
}

sandbox_init || {
  printf 'cannot create a sandbox folder\n'
  exit 1
}
trap cleanup_all EXIT

# Extract the real code from the active sandbox using allowed commands only.
solve_sandbox_code() {
  local r="$1" l="$2" out=""
  case "${r}_${l}" in
    1_1)
      out="$(sandbox_run "cat key.txt")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
    1_2)
      out="$(sandbox_run "cat .hidden_note")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
    1_3)
      out="$(sandbox_run "cat \"my door code.txt\"")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
    1_4)
      out="$(sandbox_run "grep CODE door*.txt")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
    1_5)
      sandbox_run "cd .tunnel/alcove" >/dev/null
      out="$(sandbox_run "cat exit_code.txt")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
    2_1)
      out="$(sandbox_run "grep CODE book.txt")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
    2_2)
      out="$(sandbox_run "grep -r CODE library")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
    2_3)
      out="$(sandbox_run "grep \"secret code:\" diary.txt")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
    2_4)
      out="$(sandbox_run "grep -r CODE library")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
    2_5)
      out="$(sandbox_run "diff ledger_a.txt ledger_b.txt" | grep 'real gate code')"
      out="${out#*= }"
      printf '%s' "${out%% *}" | tr -d '\r\n'
      ;;
    3_1)
      out="$(sandbox_run "grep door_code system.log")"
      printf '%s' "${out##*=}" | tr -d '\r\n'
      ;;
    3_2)
      out="$(sandbox_run "grep CRIT system.log | cut -d= -f2")"
      trim "$out"
      ;;
    3_3)
      out="$(sandbox_run "grep ERROR access.log | tail -n 1")"
      printf '%s' "${out##*=}" | tr -d '\r\n'
      ;;
    3_4)
      out="$(sandbox_run "sort beacons.txt | uniq -u")"
      printf '%s' "${out##* }" | tr -d '\r\n'
      ;;
    3_5)
      out="$(sandbox_run "cat *.log | grep AUTH_OK | wc -l")"
      trim "$out"
      ;;
    4_1)
      sandbox_run "chmod +r .vault_key" >/dev/null
      out="$(sandbox_run "cat .vault_key")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
    4_2)
      out="$(sandbox_run "cat vault.b64 | base64 -d")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
    4_3)
      out="$(sandbox_run "find . -name \"*.key\"")"
      out="$(sandbox_run "cat ${out#./}")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
    4_4)
      sandbox_run "chmod +x gate_check.sh" >/dev/null
      out="$(sandbox_run "./gate_check.sh")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
    4_5)
      out="$(sandbox_run "cat final.dat | base64 -d | base64 -d")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
    5_1)
      out="$(sandbox_run "cat core/fragment_* | sort | cut -d' ' -f2 | tr -d '\n'")"
      trim "$out"
      ;;
    5_2)
      out="$(sandbox_run "cat part_* | sort | cut -d' ' -f3 | tr -d '\n'")"
      trim "$out"
      ;;
    5_3)
      out="$(sandbox_run "cat number_*.txt | sort -n | tail -n 1")"
      trim "$out"
      ;;
    5_4)
      out="$(sandbox_run "cat mirror.txt | tr -d ' ' | cut -d: -f2")"
      trim "$out"
      ;;
    5_5)
      sandbox_run "chmod +r .core/vault/final.b64" >/dev/null
      out="$(sandbox_run "cat .core/vault/final.b64 | base64 -d")"
      printf '%s' "${out##*: }" | tr -d '\r\n'
      ;;
  esac
}

# --------------------------------------------------------------------------
# 1. version, metadata, and absence of plaintext LEVEL_CODE
# --------------------------------------------------------------------------
assert_ok "expected APP_VERSION=1.0.0, got '$APP_VERSION'" test "$APP_VERSION" = "1.0.0"
assert_ok "expected 5 rooms" test "$TOTAL_ROOMS" -eq 5
assert_ok "expected 5 levels per room" test "$MAX_LEVELS_PER_ROOM" -eq 5
if grep -rq 'LEVEL_CODE' "$APP_DIR/src"; then
  fail "src/ still contains plaintext LEVEL_CODE"
else
  pass
fi

# --------------------------------------------------------------------------
# 2. room and per-level file structure
# --------------------------------------------------------------------------
for r in 1 2 3 4 5; do
  assert_ok "missing room$r/room.sh" test -f "$APP_DIR/src/rooms/room$r/room.sh"
  load_room "$r"
  assert_ok "room $r should have 5 levels" test "$LEVEL_COUNT" -eq 5
  assert_ok "room $r has no name" test -n "$ROOM_NAME"

  for l in 1 2 3 4 5; do
    assert_ok "missing room$r/level$l.sh" test -f "$APP_DIR/src/rooms/room$r/level$l.sh"
    assert_ok "room $r level $l has no title" test -n "${LEVEL_TITLE[$l]}"
    assert_ok "room $r level $l has no story" test -n "${LEVEL_STORY[$l]}"
    assert_ok "room $r level $l has no setup" test -n "${LEVEL_SETUP[$l]}"
    assert_ok "room $r level $l has no hint" test -n "${LEVEL_HINT[$l]}"
  done
done

# --------------------------------------------------------------------------
# 3. every level builds sandbox files, sets salted hash, and solves cleanly
# --------------------------------------------------------------------------
for r in 1 2 3 4 5; do
  load_room "$r"
  for l in 1 2 3 4 5; do
    ROOM=$r
    LEVEL=$l
    setup_level
    if [ -d "$SANDBOX" ] && [ -n "$(ls -A "$SANDBOX" 2>/dev/null)" ]; then
      pass
    else
      fail "room $r level $l built an empty sandbox"
    fi
    if [ -n "${LEVEL_HASH[$l]:-}" ] && [ -n "${LEVEL_SALT[$l]:-}" ]; then
      pass
    else
      fail "room $r level $l missing salted hash"
    fi

    solved_code="$(solve_sandbox_code "$r" "$l")"
    if [ -n "$solved_code" ] && check_code "$solved_code"; then
      pass
    else
      fail "room $r level $l failed to solve (got '$solved_code')"
    fi
    if check_code "0000"; then
      fail "room $r level $l accepted wrong code"
    else
      pass
    fi
  done
done

# Case-insensitive word code check on Room 4 Level 4
load_room 4
ROOM=4
LEVEL=4
setup_level
tok44="$(solve_sandbox_code 4 4)"
lower_tok44="$(printf '%s' "$tok44" | tr '[:upper:]' '[:lower:]')"
assert_ok "lowercase word token '$lower_tok44' should pass" check_code "$lower_tok44"

# --------------------------------------------------------------------------
# 4. sandbox security whitelist
# --------------------------------------------------------------------------
while IFS= read -r cmd; do
  if [ -n "$(sandbox_deny_reason "$cmd")" ]; then
    pass
  else
    fail "should block: $cmd"
  fi
done <<'EOF'
cat /etc/passwd
cat '/etc/passwd'
cat "/etc/passwd"
cat ../escape-terminal
rm -rf /
cat ~/.bashrc
echo hi > file
cat $(whoami)
ls /
cat ../../etc/passwd
EOF

for cmd in \
  "ls -la" \
  "grep -r CODE ." \
  "cat door*.txt" \
  "cat core/fragment_* | sort" \
  "sort beacons.txt | uniq -u" \
  "chmod +r .vault_key" \
  "grep -r CODE lib | head"; do
  if [ -z "$(sandbox_deny_reason "$cmd")" ]; then
    pass
  else
    fail "should allow: $cmd"
  fi
done

assert_ok "segment: ls -a" sandbox_segment_allowed "ls -a"
assert_ok "segment: chmod" sandbox_segment_allowed "chmod +x gate_check.sh"
for bad_seg in \
  "rm -rf ." \
  "sort -o out.txt" \
  "sort --output=out.txt" \
  "find . -exec sh {} ;" \
  "find . -execdir sh {} ;" \
  "find . -delete"; do
  if sandbox_segment_allowed "$bad_seg"; then
    fail "segment should be blocked: $bad_seg"
  else
    pass
  fi
done

# --------------------------------------------------------------------------
# 5. cd / pwd clamping inside sandbox
# --------------------------------------------------------------------------
load_room 1
ROOM=1
LEVEL=5
setup_level
sandbox_run "cd .tunnel/alcove" >/dev/null
assert_ok "cd into .tunnel/alcove failed" test "$(sandbox_virtual_pwd)" = "/room/.tunnel/alcove"
got="$(sandbox_run "cat exit_code.txt")"
assert_ok "room 1 level 5 inside .tunnel/alcove gave '$got'" check_code "${got##*: }"
sandbox_run "cd ../../../.." >/dev/null
assert_ok "cd .. escaped or failed to clamp to /room" test "$(sandbox_virtual_pwd)" = "/room"
out_bad_cd="$(sandbox_run "cd /etc")"
if [[ "$out_bad_cd" == *"stay inside"* ]]; then pass; else fail "cd /etc should be blocked"; fi

# --------------------------------------------------------------------------
# 6. permission locks: chmod +r, chmod +x, chmod +rx
# --------------------------------------------------------------------------
load_room 4
ROOM=4
LEVEL=1
setup_level
locked_out="$(sandbox_run "cat .vault_key")"
if [[ "$locked_out" == *"Permission denied"* ]]; then pass; else fail "room 4 level 1 should deny before chmod"; fi
sandbox_run "chmod +rx .vault_key" >/dev/null
unlocked_out="$(sandbox_run "cat .vault_key")"
assert_ok "room 4 level 1 failed after chmod +rx: '$unlocked_out'" check_code "${unlocked_out##*: }"

load_room 4
ROOM=4
LEVEL=4
setup_level
locked_exec="$(sandbox_run "./gate_check.sh")"
if [[ "$locked_exec" == *"Permission denied"* ]]; then pass; else fail "room 4 level 4 should deny exec before chmod +x"; fi
sandbox_run "chmod +x gate_check.sh" >/dev/null
unlocked_exec="$(sandbox_run "./gate_check.sh")"
assert_ok "room 4 level 4 failed after chmod +x: '$unlocked_exec'" check_code "${unlocked_exec##*: }"

load_room 5
ROOM=5
LEVEL=5
setup_level
found_b64="$(sandbox_run "find . -name \"*.b64\"")"
if [[ "$found_b64" == *".core/vault/final.b64"* ]]; then pass; else fail "room 5 level 5 find missed final.b64"; fi
denied_final="$(sandbox_run "cat .core/vault/final.b64 | base64 -d")"
if [[ "$denied_final" == *"Permission denied"* ]]; then pass; else fail "room 5 level 5 should deny before chmod"; fi
sandbox_run "chmod +r .core/vault/final.b64" >/dev/null
final_out="$(sandbox_run "cat .core/vault/final.b64 | base64 -d")"
assert_ok "room 5 level 5 failed after chmod: '$final_out'" check_code "${final_out##*: }"

# --------------------------------------------------------------------------
# 7. CLI flags, graphics fallback, narrow banner, and map system line
# --------------------------------------------------------------------------
ver_out="$(bash "$APP_DIR/escape-terminal" --version)"
assert_ok "--version gave '$ver_out'" test "$ver_out" = "Escape Terminal 1.0.0"

rooms_out="$(bash "$APP_DIR/escape-terminal" --list-rooms)"
if [[ "$rooms_out" == *"Cell 13"* && "$rooms_out" == *"The Vault"* && "$rooms_out" == *"The Core"* ]]; then
  pass
else
  fail "--list-rooms unexpected output"
fi

OPT_PLAIN=0
OPT_ASCII=1
ui_chars_init
if [ "$UI_UTF8" -eq 0 ] && [ "$GFX_TL" = "+" ]; then pass; else fail "--ascii did not switch to ASCII"; fi

COLUMNS=48
ui_width_init
narrow_banner="$(ui_banner)"
if [ "${#narrow_banner}" -gt 0 ] && [[ "$narrow_banner" != *"terminal bash escape room"* ]]; then pass; else fail "narrow 48-col banner did not compact"; fi
COLUMNS=80
ui_width_init

map_out="$(ui_status_panel)"
if [[ "$map_out" == *"System"* ]]; then pass; else fail "map panel missing System line"; fi

# --------------------------------------------------------------------------
# 8. staged install.sh --destdir / --uninstall
# --------------------------------------------------------------------------
stage_dir="$(mktemp -d "${TMPDIR:-/tmp}/escape-stage.XXXXXX")"
bash "$APP_DIR/install.sh" --prefix /usr --destdir "$stage_dir" >/dev/null
for f in \
  "$stage_dir/usr/bin/escape-terminal" \
  "$stage_dir/usr/share/escape-terminal/escape-terminal" \
  "$stage_dir/usr/share/man/man6/escape-terminal.6" \
  "$stage_dir/usr/share/bash-completion/completions/escape-terminal"; do
  assert_ok "staged install missing $f" test -f "$f"
done
bash "$APP_DIR/install.sh" --uninstall --prefix /usr --destdir "$stage_dir" >/dev/null
assert_ok "uninstall left binary behind" test ! -e "$stage_dir/usr/bin/escape-terminal"
rm -rf "$stage_dir"

# --------------------------------------------------------------------------
# 9. persistent save, resume, command history, --new, and --reset-save
# --------------------------------------------------------------------------
read_until_prompt() {
  local fd="$1" chunk="" acc=""
  while IFS= read -r -d '>' chunk <&"$fd"; do
    acc+="${chunk}>"
    case "$acc" in
      *bash\>* | *bash:*\> )
        printf '%s' "$acc"
        return 0
        ;;
    esac
  done
  printf '%s' "$acc"
  return 1
}

coproc GAME_SAVE { bash "$APP_DIR/escape-terminal" --plain --new 2>&1; }
read_until_prompt "${GAME_SAVE[0]}" >/dev/null
printf 'ls\n' >&"${GAME_SAVE[1]}"
read_until_prompt "${GAME_SAVE[0]}" >/dev/null
printf 'cat key.txt\n' >&"${GAME_SAVE[1]}"
key_resp="$(read_until_prompt "${GAME_SAVE[0]}")"
code11="$(printf '%s\n' "$key_resp" | grep 'DOOR CODE:' | sed 's/.*DOOR CODE: //')"
printf 'unlock %s\n' "$code11" >&"${GAME_SAVE[1]}"
read_until_prompt "${GAME_SAVE[0]}" >/dev/null
printf 'quit\n' >&"${GAME_SAVE[1]}"
save_out="$(cat <&"${GAME_SAVE[0]}")"
wait "${GAME_SAVE_PID:-}" 2>/dev/null || true

if [[ "$save_out" == *"Progress saved"* ]]; then pass; else fail "quit did not confirm saved progress"; fi
assert_ok "save file not created" test -f "$TEST_STATE_HOME/escape-terminal/save"
assert_ok "history file not created" test -f "$TEST_STATE_HOME/escape-terminal/history"
assert_ok "command history missing ls" grep -Fxq "ls" "$TEST_STATE_HOME/escape-terminal/history"

resumed_out="$(printf 'map\nquit\n' | bash "$APP_DIR/escape-terminal" --plain --resume 2>&1)"
if [[ "$resumed_out" == *"LEVEL 2/5"* && "$resumed_out" == *"1/25 solved"* ]]; then
  pass
else
  fail "--resume did not restore Room 1 Level 2"
fi

new_out="$(printf 'quit\n' | bash "$APP_DIR/escape-terminal" --plain --new 2>&1)"
if [[ "$new_out" == *"LEVEL 1/5"* ]]; then pass; else fail "--new did not start at Level 1"; fi

bash "$APP_DIR/escape-terminal" --reset-save >/dev/null
if [ ! -e "$TEST_STATE_HOME/escape-terminal/save" ] && [ ! -e "$TEST_STATE_HOME/escape-terminal/history" ]; then
  pass
else
  fail "--reset-save left files behind"
fi

# Verify start menu shows START/NEW/RESET on first run and RESUME/NEW/RESET when saved
state_init
menu_fresh="$(printf '6\n' | show_start_menu 2>&1)"
if [[ "$menu_fresh" == *"1. START"* && "$menu_fresh" == *"2. NEW"* && "$menu_fresh" == *"3. ONLINE"* && "$menu_fresh" == *"4. RESET"* ]]; then
  pass
else
  fail "first-run start menu labels mismatch"
fi

ROOM=2
LEVEL=3
SOLVED=7
state_save 2 3
menu_return="$(printf '6\n' | show_start_menu 2>&1)"
if [[ "$menu_return" == *"1. RESUME"* && "$menu_return" == *"2. NEW"* && "$menu_return" == *"3. ONLINE"* && "$menu_return" == *"4. RESET"* ]]; then
  pass
else
  fail "returning start menu labels mismatch"
fi
state_reset_all

# --------------------------------------------------------------------------
# 10. full interactive 25-level playthrough via launcher
# --------------------------------------------------------------------------
solve_launcher_level() {
  local r="$1" l="$2" fd_in="$3" fd_out="$4" resp="" c=""
  case "${r}_${l}" in
    1_1)
      printf 'cat key.txt\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'DOOR CODE:' | sed 's/.*DOOR CODE: //')"
      ;;
    1_2)
      printf 'cat .hidden_note\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'DOOR CODE:' | sed 's/.*DOOR CODE: //')"
      ;;
    1_3)
      printf 'cat "my door code.txt"\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'DOOR CODE:' | sed 's/.*DOOR CODE: //')"
      ;;
    1_4)
      printf 'grep CODE door*.txt\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'DOOR CODE:' | sed 's/.*DOOR CODE: //')"
      ;;
    1_5)
      printf 'cd .tunnel/alcove\n' >&"$fd_in"
      read_until_prompt "$fd_out" >/dev/null
      printf 'cat exit_code.txt\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'TUNNEL EXIT CODE:' | sed 's/.*TUNNEL EXIT CODE: //')"
      ;;
    2_1)
      printf 'grep CODE book.txt\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'SECRET CODE:' | sed 's/.*SECRET CODE: //')"
      ;;
    2_2)
      printf 'grep -r CODE library\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'SECRET CODE:' | sed 's/.*SECRET CODE: //')"
      ;;
    2_3)
      printf 'grep "secret code:" diary.txt\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'secret code:' | sed 's/.*secret code: //')"
      ;;
    2_4)
      printf 'grep -r CODE library\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'SECRET CODE:' | sed 's/.*SECRET CODE: //')"
      ;;
    2_5)
      printf 'diff ledger_a.txt ledger_b.txt\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'real gate code' | sed 's/.*= \([0-9]*\).*/\1/')"
      ;;
    3_1)
      printf 'grep door_code system.log\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'door_code=' | sed 's/.*door_code=//')"
      ;;
    3_2)
      printf 'grep CRIT system.log | cut -d= -f2\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep -E '^[[:space:]]*[0-9]+[[:space:]]*$' | tr -d '[:space:]')"
      ;;
    3_3)
      printf 'grep ERROR access.log | tail -n 1\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'door_code=' | sed 's/.*door_code=//')"
      ;;
    3_4)
      printf 'sort beacons.txt | uniq -u\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'BEACON ' | sed 's/.*BEACON //')"
      ;;
    3_5)
      printf 'cat *.log | grep AUTH_OK | wc -l\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep -E '^[[:space:]]*[0-9]+[[:space:]]*$' | tr -d '[:space:]')"
      ;;
    4_1)
      printf 'chmod +r .vault_key\n' >&"$fd_in"
      read_until_prompt "$fd_out" >/dev/null
      printf 'cat .vault_key\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'VAULT CODE:' | sed 's/.*VAULT CODE: //')"
      ;;
    4_2)
      printf 'cat vault.b64 | base64 -d\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'VAULT CODE:' | sed 's/.*VAULT CODE: //')"
      ;;
    4_3)
      printf 'find . -name "*.key"\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      local path
      path="$(printf '%s\n' "$resp" | grep '\.key$')"
      printf 'cat %s\n' "${path#./}" >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'ARCHIVE CODE:' | sed 's/.*ARCHIVE CODE: //')"
      ;;
    4_4)
      printf 'chmod +x gate_check.sh\n' >&"$fd_in"
      read_until_prompt "$fd_out" >/dev/null
      printf './gate_check.sh\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'OVERRIDE TOKEN:' | sed 's/.*OVERRIDE TOKEN: //')"
      ;;
    4_5)
      printf 'cat final.dat | base64 -d | base64 -d\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'CORE KEY:' | sed 's/.*CORE KEY: //')"
      ;;
    5_1)
      printf 'cat core/fragment_* | sort\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | sed 's/^[[:space:]]*//' | grep -E '^[0-9]+: ' | sed 's/^[0-9]*: //' | tr -d '\n')"
      ;;
    5_2)
      printf 'cat part_* | sort\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | sed 's/^[[:space:]]*//' | grep -E '^[0-9]+ - ' | sed 's/^[0-9]* - //' | tr -d '\n')"
      ;;
    5_3)
      printf 'cat number_*.txt | sort -n | tail -n 1\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep -E '^[[:space:]]*[0-9]+[[:space:]]*$' | tr -d '[:space:]')"
      ;;
    5_4)
      printf 'cat mirror.txt | tr -d " " | cut -d: -f2\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep -E '^[[:space:]]*[0-9]+[[:space:]]*$' | tr -d '[:space:]')"
      ;;
    5_5)
      printf 'chmod +r .core/vault/final.b64\n' >&"$fd_in"
      read_until_prompt "$fd_out" >/dev/null
      printf 'cat .core/vault/final.b64 | base64 -d\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep 'FINAL KEY:' | sed 's/.*FINAL KEY: //')"
      ;;
  esac
  printf '%s' "$c" | tr -d '\r\n'
}

coproc GAME_FULL { bash "$APP_DIR/escape-terminal" --plain --new 2>&1; }
read_until_prompt "${GAME_FULL[0]}" >/dev/null
printf 'look\n' >&"${GAME_FULL[1]}"
read_until_prompt "${GAME_FULL[0]}" >/dev/null
printf 'map\n' >&"${GAME_FULL[1]}"
read_until_prompt "${GAME_FULL[0]}" >/dev/null

OUT=""
aborted=0
for r in 1 2 3 4 5; do
  for l in 1 2 3 4 5; do
    code="$(solve_launcher_level "$r" "$l" "${GAME_FULL[1]}" "${GAME_FULL[0]}")"
    if [ -z "$code" ]; then
      fail "launcher could not extract code at room $r level $l"
      printf 'quit\n' >&"${GAME_FULL[1]}"
      aborted=1
      break 2
    fi
    printf 'unlock %s\n' "$code" >&"${GAME_FULL[1]}"
    if [ "$r" -eq 5 ] && [ "$l" -eq 5 ]; then
      OUT="$(cat <&"${GAME_FULL[0]}")"
    else
      read_until_prompt "${GAME_FULL[0]}" >/dev/null
    fi
  done
done
if [ "$aborted" -eq 1 ]; then
  cat <&"${GAME_FULL[0]}" >/dev/null || true
fi
wait "${GAME_FULL_PID:-}" 2>/dev/null || true

if [[ "$OUT" == *"YOU ESCAPED"* && "$OUT" == *"25/25"* && ! -e "$TEST_STATE_HOME/escape-terminal/save" ]]; then
  pass
else
  fail "full playthrough did not finish cleanly"
  printf '%s\n' "$OUT" | tail -n 20
fi

# --------------------------------------------------------------------------
printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
