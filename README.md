# Sheepdog 7800

A game for the Atari 7800 and the
[AstroCart V4](https://github.com/jasonfrowe/Atari_AstroCart_v4)'s math unit
(an FPGA cart with a fixed-point and CORDIC co-processor). You're a border
collie herding a flock of 24 sheep into a pen. Every sheep follows the
flocking rules each frame: it stays near the others, goes their way, keeps
out from under their feet, and steps away from the dog. The bark is how
you give orders; crouch to creep round them unseen.

[![The storm field: the flock, the dog, the hiker, a ram and the pen. Click to play it in your browser](docs/sheepdog_field.png)](https://jasonfrowe.github.io/Sheepdog_7800/)

**[▶ Play it in your browser](https://jasonfrowe.github.io/Sheepdog_7800/)**
(keyboard or gamepad: the arrows, [Z] and [X]), from the main branch as it
grows. It runs in [js7800_astrocart](https://github.com/jasonfrowe/js7800_astrocart),
an Atari 7800 emulator with the AstroCart's math unit.

**[The manual](docs/manual/Sheepdog_Manual_5x7.pdf)** (a 5 x 7 inch booklet).

**Status:** prototype, step 5. Pen all 24, against the clock: in through
the gate on the pen's left (those that stray round the pen slowly wander
back out). The gate shuts
behind the last one and the clock stops; at 5:00 it's time up. Steer the
dog with the stick: walking up, it only nudges them (run into them and
they scatter). Button 1 barks, an order: the sheep near run straight away
from the dog for a second. Hold button 2 to crouch: the sheep ignore you.
The flock starts in four groups. Reset starts the field
again.

Five fields, picked on the title, each adding one thing: the meadow (the
flock alone), the footpath (a hiker who keeps coming back to stand in
the gateway), the hillside (a wolf that catches sheep and takes three
barks to drive off), the moor (a crow that darts about the flock and
leaves only when the dog reaches it on the ground)
and the storm (all of them, and two rams who heed only a bark). A bark
sends a hazard off. Nothing gets a penned sheep back out. Each field's best
time is saved on a SaveKey (in the browser, as one).

The music, on two POKEYs, a song a field, builds as the pen fills: every 5
sheep another voice comes in, at the next bar line. See [docs/DESIGN.md](docs/DESIGN.md)
for the decisions, the frame budget and the open questions.

## Why the math unit

Each sheep steers by its neighbours:
- a divide for the middle of the neighbours it counts, and for their way;
- the trig block's angle and length for the dog, how far and which way to
  run;
- a turn for the flight;
- a length, angle and turn to hold it to its top speed.

That's dozens of divides and vector operations a frame, which a stock 6502
can't do. See [docs/MATHUNIT.md](docs/MATHUNIT.md), a copy of the
AstroCart's
[definition](https://github.com/jasonfrowe/Atari_AstroCart_v4/blob/main/docs/MATHUNIT.md).

## Building

Needs [wasmtime](https://wasmtime.dev) (7800basic is vendored in
`tools/7800basic` as WebAssembly) and Python 3 (standard library only):

```sh
tools/build.sh       # -> build/sheepdog.a78 (math unit header set)
tools/test_flock.sh  # the flock in set scenes, headless (the a7800 fork)
tools/test_game.sh   # the game's flow: title, fields, play, penned, time up, reset
tools/test_hazards.sh  # the hiker, the wolf, the crow, the rams; the pen safe
tools/test_save.sh   # the best times on a SaveKey, over a power cycle
tools/play.sh        # run it in the a7800 fork
tools/make_manual.py [--shots]  # the manual's images (--shots: the screenshots again) and its PDF
```

`tools/play.sh` runs `~/Software/a7800/mame64` (set `A7800` for another
path): the [a7800 fork](https://github.com/jasonfrowe/a7800)'s `cordic`
branch has the math unit and its trig block.

| Path | |
|---|---|
| `src/sheepdog.bas` | The game (7800basic): the title and the fields, the clock, the music's stages, the effects |
| `src/asm/flock.asm` | The flock (steering, moving, the fences, the drift back from behind the pen, the pen's count), the dog, the flock's plotter, the status line's and title's text |
| `src/asm/hazard.asm` | The fields' hazards: the hiker, the wolf, the crow; the rams |
| `src/asm/save.asm`, `src/asm/savekey.asm` | The best times on a SaveKey (the driver from Cosmic Arc II) |
| `src/asm/sound.asm` | The POKEY music player (from Sonar), in bank 7 |
| `src/asm/game.asm` | The game's calls into bank 7's music |
| `src/gfx/` | Graphics, made by `tools/gfx.py` (committed) |
| `src/gen/` | The songs, made by `tools/music.py` |
| `tools/gfx.py` | The sheep, the dog, the font and the fence's pieces, drawn in code |
| `tools/music.py`, `tools/musicgen/` | The songs: generated, a seed and a style each |
| `tools/test_flock.sh`, `tools/emu/flocktest.lua` | Headless test: the flock in set scenes; the frame rate and budget |
| `tools/test_game.sh`, `tools/emu/gametest.lua` | Headless test: the game's flow and its music |
| `tools/test_hazards.sh`, `tools/emu/hazardtest.lua` | Headless test: the hazards, the rams, the pen safe from them |
| `tools/test_save.sh`, `tools/emu/savetest.lua` | Headless test: the best times saved and loaded (a SaveKey in port 2) |
| `docs/DESIGN.md` | The design: the decisions, how it draws, the open questions |
| `docs/manual/` | The manual: `manual.html` (a 5 x 7 inch booklet), its images (`img/`) and its PDF |
| `tools/make_manual.py`, `tools/emu/manualshots.lua` | The manual's screenshots (headless, each scene set up in RAM), its images and its PDF (Google Chrome prints it) |
| `docs/MATHUNIT.md` | The AstroCart math unit (version 2), for reference |
| `tools/build.sh`, `tools/play.sh` | Build and run |
| `tools/a78header.py` | Finishes the .a78 header: the math unit, two POKEYs |
| `tools/7800basic/` | 7800basic (Mike Saarna), vendored |
| `web/game.json`, `.github/workflows/web.yml` | The browser player on GitHub Pages (js7800_astrocart's shared workflow) |

## Hardware

- Atari 7800, joystick (two buttons)
- A SaveKey (or AtariVox) in port 2 for the best times (optional)
- The AstroCart V4 with its math unit (version 2, with the trig block)
- Tested in the a7800 fork; real hardware to come

## License

GPL-3.0 (see LICENSE). 7800basic is Mike Saarna's, under its own license
(`tools/7800basic/LICENSE.txt`).
