#!/bin/sh
# The hazards (tools/emu/hazardtest.lua): the hiker, the wolf, the crow, the
# rams; the pen safe from them; the frame rate. Screenshots in
# build/hazards/a7800/.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
A7800=${A7800:-$HOME/Software/a7800/mame64}
OUT="$ROOT/build/hazards"
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$(dirname "$A7800")"
LOG=$("$A7800" a7800 -cart "$ROOT/build/sheepdog.a78" -video none -sound none -nothrottle \
  -seconds_to_run 180 -snapshot_directory "$OUT" -autoboot_script "$ROOT/tools/emu/hazardtest.lua" \
  -skip_gameinfo -nomouse 2>&1 | grep -E "^[a-z ]+: |^result")
echo "$LOG" | grep -v "^result"
set -- $(echo "$LOG" | sed -n 's/^result //p')
if [ "$1" = 0 ] && [ "$2" -lt 60 ]; then echo "hazard test: PASS (slow frames $2)";
else echo "hazard test: FAIL (checks failed ${1:-?}, slow frames ${2:-?})"; exit 1; fi
