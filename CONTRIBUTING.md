# Contributing

This is a compact pure-bash project. Keep changes readable, portable, and covered by tests.

## Before sending a change

```bash
make check    # syntax check and full test suite
make lint     # shellcheck, when installed
```

Play through any room you touch. Automated checks verify codes and hints, not whether a puzzle text is clear.

## Code style

- Target `bash` 4.0+ without Linux-only flags where portable Unix options exist (for example, `tail -n 1` instead of `tail -1`).
- Quote variable expansions: `"$ROOM"`, not `$ROOM`.
- Keep room content plain ASCII so every terminal can display it cleanly.
- Use two-space indentation in `.sh` files and tabs in `Makefile`.
- Keep comments short and focused on why a constraint or fallback exists.

## Adding or editing a level

### Offline levels (`src/rooms/`)

Each room lives in `src/rooms/roomN/` with a `room.sh` metadata file and five level files (`level1.sh` through `level5.sh`). `discover_rooms()` counts `src/rooms/room*/room.sh` automatically when you add a new room.

A level file defines the level arrays at index `k` and a setup function `roomN_levelk`, generating a dynamic code at setup time and storing only its salted hash via `set_level_answer`:

```bash
LEVEL_TITLE[3]="The Space Between"
LEVEL_STORY[3]="One file has spaces in its name. bash splits words on spaces, so be careful."
LEVEL_HINT[3]="Put quotes around the name: cat \"my door code.txt\""
LEVEL_DONE[3]="The panel accepts the code."
LEVEL_SETUP[3]=room1_level3

room1_level3() {
  local code
  code="$(gen_pin)"
  set_level_answer 3 "$code"

  cat > "$SANDBOX/README.txt" <<'EOF'
A short note for the player.
EOF
  printf 'DOOR CODE: %s\n' "$code" > "$SANDBOX/my door code.txt"
}
```

Level guidelines:
- The player must be able to derive the code using only commands in `ALLOWED_CMDS` (`src/core/sandbox.sh`).
- Do not require `$` in player commands (blocked by the sandbox) or descending `tr` ranges like `Z-A` (rejected by GNU `tr`; write `ZYX...CBA`).
- Pipe `cat FILE | base64 -d` instead of `base64 -d FILE` so hints work on both Linux and macOS.
- The hint must produce the exact code when run inside `$SANDBOX`.
- `README.txt` should point toward the right tool without giving away the answer.

## Changing the command whitelist

Edit `ALLOWED_CMDS` in `src/core/sandbox.sh`. Do not add commands that can spawn subshells, execute arbitrary files, or write outside `$SANDBOX`.
