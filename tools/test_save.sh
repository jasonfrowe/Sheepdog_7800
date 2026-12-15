#!/bin/sh
# The best times on a SaveKey (tools/emu/savetest.lua): saved in one run,
# there after the power's off. A blank SaveKey each time, in build/save/.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
A7800=${A7800:-$HOME/Software/a7800/mame64}
OUT="$ROOT/build/save"
rm -rf "$OUT"; mkdir -p "$OUT/nvram"
cd "$(dirname "$A7800")"
fail=0
for PHASE in A B; do
  echo "== $PHASE"
  LOG=$(PHASE=$PHASE "$A7800" a7800 -cart "$ROOT/build/sheepdog.a78" -joy2 savekey -nvram_directory "$OUT/nvram" \
    -video none -sound none -nothrottle -seconds_to_run 30 -snapshot_directory "$OUT" \
    -autoboot_script "$ROOT/tools/emu/savetest.lua" -skip_gameinfo -nomouse 2>&1 | grep -E "^[a-z]+: |^result")
  echo "$LOG" | grep -v "^result"
  [ "$(echo "$LOG" | sed -n 's/^result //p')" = 0 ] || fail=1
done
if [ $fail = 0 ]; then echo "save test: PASS"; else echo "save test: FAIL"; exit 1; fi
