# Sheepdog 7800

A game for the Atari 7800 and the
[AstroCart V4](https://github.com/jasonfrowe/Atari_AstroCart_v4)'s math unit
(an FPGA cart with a fixed-point and CORDIC co-processor). You're a border
collie herding a flock of 24 sheep into a pen. Every sheep follows the
flocking rules each frame: it stays near the others, goes their way, keeps
out from under their feet, and runs from the dog. Bark to scatter them;
crouch to creep up without a fuss.

[![The field: the flock, the dog and the pen. Click to play it in your browser](docs/sheepdog_field.png)](https://jasonfrowe.github.io/Sheepdog_7800/)

**[▶ Play it in your browser](https://jasonfrowe.github.io/Sheepdog_7800/)**
(keyboard or gamepad: the arrows, [Z] and [X]), from the main branch as it
grows. It runs in [js7800_astrocart](https://github.com/jasonfrowe/js7800_astrocart),
an Atari 7800 emulator with the AstroCart's math unit.

**[The manual](docs/manual/Sheepdog_Manual_5x7.pdf)** (a 5 x 7 inch booklet).

**Status:** prototype, step 2. The title, then one field and its pen: pen
all 24, against the clock. The gate shuts behind the last one and the clock
stops; your best time shows on the title. At 5:00 it's time up. Steer the
dog with the stick. Button 1 barks: they run from further off. Hold button
2 to crouch: slow, and they hardly notice you. Reset starts a new field.

The music, on two POKEYs, builds as the pen fills: every 5 sheep another
voice comes in, at the next bar line. See [docs/DESIGN.md](docs/DESIGN.md)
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
tools/test_game.sh   # the game's flow: title, play, penned, time up, reset
tools/play.sh        # run it in the a7800 fork
tools/make_manual.py [--shots]  # the manual's images (--shots: the screenshots again) and its PDF
```

`tools/play.sh` runs `~/Software/a7800/mame64` (set `A7800` for another
path): the [a7800 fork](https://github.com/jasonfrowe/a7800)'s `cordic`
branch has the math unit and its trig block.

| Path | |
|---|---|
| `src/sheepdog.bas` | The game (7800basic): the title, the field, the clock, the music's stages, the bark |
| `src/asm/flock.asm` | The flock (steering, moving, the fences, the pen's count), the dog, the flock's plotter, the status line's text |
| `src/asm/sound.asm` | The POKEY music player (from Sonar), in bank 7 |
| `src/asm/game.asm` | The game's calls into bank 7's music |
| `src/gfx/` | Graphics, made by `tools/gfx.py` (committed) |
| `src/gen/` | The songs, made by `tools/music.py` |
| `tools/gfx.py` | The sheep, the dog, the font and the fence's pieces, drawn in code |
| `tools/music.py`, `tools/musicgen/` | The songs: generated, a seed and a style each |
| `tools/test_flock.sh`, `tools/emu/flocktest.lua` | Headless test: the flock in set scenes; the frame rate and budget |
| `tools/test_game.sh`, `tools/emu/gametest.lua` | Headless test: the game's flow and its music |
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
- The AstroCart V4 with its math unit (version 2, with the trig block)
- Tested in the a7800 fork; real hardware to come

## License

GPL-3.0 (see LICENSE). 7800basic is Mike Saarna's, under its own license
(`tools/7800basic/LICENSE.txt`).
