# src/rooms/room4/level4.sh - The Vault, Level 4
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[4]="Dead Script"
LEVEL_STORY[4]="A diagnostic tool sits in the vault, but the system refuses to run it."
LEVEL_HINT[4]="Try ./gate_check.sh -> Permission denied.
Make it executable: chmod +x gate_check.sh
Then run it: ./gate_check.sh"
LEVEL_DONE[4]="The diagnostic panel flashes green."
LEVEL_SETUP[4]=room4_level4

room4_level4() {
  local token encoded
  token="$(gen_pick CHMOD PERMS EXEC GATE)-$(gen_pin 100 999)"
  encoded="$(printf '%s' "$token" | base64 | tr -d '\n')"
  set_level_answer 4 "$token"

  cat > "$SANDBOX/README.txt" <<'EOF'
The vault diagnostic script generates today's override token when executed,
but someone stripped its execute bit.

Check permissions (ls -l), grant execute rights, and run ./gate_check.sh
EOF

  cat > "$SANDBOX/gate_check.sh" <<EOF
#!/usr/bin/env bash
out="\$(printf '%s\n' '$encoded' | base64 -d 2>/dev/null || printf '%s\n' '$encoded' | base64 -D)"
printf 'DIAGNOSTIC OK -> OVERRIDE TOKEN: %s\n' "\$out"
EOF
  sandbox_lock_exec "gate_check.sh"
}
