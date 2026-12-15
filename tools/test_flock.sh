#!/bin/sh
# The flock, in set scenes (tools/emu/flocktest.lua): a calm flock stays
# put, it runs from the dog, the worn patch draws sheep in, those behind
# the pen drift back out, a gathered flock driven at the gate goes in,
# and the game keeps its 60 frames a second. Screenshots in
# build/flock/a7800/.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
A7800=${A7800:-$HOME/Software/a7800/mame64}
OUT="$ROOT/build/flock"
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$(dirname "$A7800")"
LOG=$("$A7800" a7800 -cart "$ROOT/build/sheepdog.a78" -video none -sound none -nothrottle \
  -seconds_to_run 120 -snapshot_directory "$OUT" -autoboot_script "$ROOT/tools/emu/flocktest.lua" \
  -skip_gameinfo -nomouse 2>&1 | grep -E "^calm|^flee|^patch|^lane|^drive|^result|^  time")
echo "$LOG" | grep -v "^result"
set -- $(echo "$LOG" | sed -n 's/^result //p')
if [ "$1" = 0 ] && [ "$2" -lt 60 ]; then echo "flock test: PASS (slow frames $2)";
else echo "flock test: FAIL (checks failed ${1:-?}, slow frames ${2:-?})"; exit 1; fi
