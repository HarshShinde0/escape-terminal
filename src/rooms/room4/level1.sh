# src/rooms/room4/level1.sh - The Vault, Level 1
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[1]="Locked Drawer"
LEVEL_STORY[1]="A hidden keycard lies on the floor, but you have no permission to read it."
LEVEL_HINT[1]="Show hidden permissions: ls -la
Grant read permission: chmod +r .vault_key
Then read it: cat .vault_key"
LEVEL_DONE[1]="The drawer latch releases."
LEVEL_SETUP[1]=room4_level1

room4_level1() {
  local code
  code="$(gen_pin)"
  set_level_answer 1 "$code"

  cat > "$SANDBOX/README.txt" <<'EOF'
VAULT SECURITY NOTICE
=====================
Some files have their read bits stripped (----------).
Inspect permissions with ls -la and unlock what you need using chmod.
EOF

  printf 'VAULT CODE: %s\n' "$code" > "$SANDBOX/.vault_key"
  sandbox_lock_read ".vault_key"

  cat > "$SANDBOX/manifest.txt" <<'EOF'
ARCHIVE MANIFEST
1 crate of old manuals
3 boxes of magnetic tape
EOF
}
