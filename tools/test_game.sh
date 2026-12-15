#!/bin/sh
# The game's flow (tools/emu/gametest.lua): the title, play, the music
# opening up as the pen fills, all penned (the gate shut, the best time),
# time up, reset. Screenshots in build/game/a7800/.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
A7800=${A7800:-$HOME/Software/a7800/mame64}
OUT="$ROOT/build/game"
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$(dirname "$A7800")"
LOG=$("$A7800" a7800 -cart "$ROOT/build/sheepdog.a78" -video none -sound none -nothrottle \
  -seconds_to_run 60 -snapshot_directory "$OUT" -autoboot_script "$ROOT/tools/emu/gametest.lua" \
  -skip_gameinfo -nomouse 2>&1 | grep -E "^[a-z]+: |^result")
echo "$LOG" | grep -v "^result"
R=$(echo "$LOG" | sed -n 's/^result //p')
if [ "$R" = 0 ]; then echo "game test: PASS"; else echo "game test: FAIL (${R:-no result})"; exit 1; fi
