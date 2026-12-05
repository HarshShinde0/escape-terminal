# src/rooms/room2/level3.sh - The Library, Level 3
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[3]="Whisper"
LEVEL_STORY[3]="The code is written in lowercase, but the loud copies are uppercase."
LEVEL_HINT[3]="The -i flag ignores case:
   grep -i code diary.txt"
LEVEL_DONE[3]="The whisper wins."
LEVEL_SETUP[3]=room2_level3

room2_level3() {
  local code
  code="$(gen_pin)"
  set_level_answer 3 "$code"

  cat > "$SANDBOX/README.txt" <<'EOF'
The real code is quiet. The fakes shout.

grep is case sensitive by default. -i ignores case:

    grep -i code diary.txt
EOF

  cat > "$SANDBOX/diary.txt" <<EOF
Day 12: Someone keeps writing SECRET CODE: FAKE on the walls.
Day 13: Still FAKE. I am starting to hate that word.
Day 14: I hid the real one in lowercase: secret code: $code
Day 15: The wall says SECRET CODE: FAKE again.
EOF
}
