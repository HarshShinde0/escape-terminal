# src/rooms/room5/level3.sh - The Core, Level 3
# shellcheck shell=bash
# shellcheck disable=SC2034

LEVEL_TITLE[3]="The Biggest Number"
LEVEL_STORY[3]="A shelf of numbers. The code is the largest one."
LEVEL_HINT[3]="cat number_*.txt | sort -n | tail -n 1"
LEVEL_DONE[3]="The third ring turns."
LEVEL_SETUP[3]=room5_level3

room5_level3() {
  local i max_num values
  max_num="$(gen_pin 5000 9800)"
  set_level_answer 3 "$max_num"
  values=(128 "$max_num" 402 97 2310 66)

  for ((i = 0; i < ${#values[@]}; i++)); do
    printf '%d\n' "${values[$i]}" > "$SANDBOX/number_$((i + 1)).txt"
  done

  cat > "$SANDBOX/README.txt" <<'EOF'
One number per file. Plain sort compares text left-to-right (so 97 beats 8153).
Sort numerically to find the largest number.
EOF
}
