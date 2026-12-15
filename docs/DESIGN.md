# Sheepdog 7800: design

You're a border collie herding a flock across hill farms into pens:
through gates, over bridges, away from cliffs. Every sheep runs the
flocking rules each frame. It stays near the others, goes their way, keeps
out from under their feet, and runs from the dog. The flock behaves
differently every time; it's readable at a glance, and gentle and funny.
From the brainstorm (`GAME_IDEAS.md`, 2026-12-05): nobody's done it on the
7800, and a stock 6502 can't keep up with the arithmetic.

## The math unit's part

For each sheep it steers, the game:

- **divides** the sums of its neighbours' offsets and velocities by how many
  it counted (the middle of its neighbours, and their way);
- **multiplies** the separation pushes by their strength;
- takes the **angle and length** of the vector to the dog (the trig block):
  how far, and which way to run;
- **turns** a flight of the right strength to the opposite angle, and a
  wander to a random one;
- takes the **length and angle** of its velocity and, when it's over its
  top speed, turns that speed back onto the angle (a normalisation);
- and, every 4 frames, **divides** the flock's summed positions for the
  middle of those not yet penned.

## Decisions (prototype, step 2)

| | |
|---|---|
| **The field** | One screen, 160A (three colours a sprite), 16-line zones. The pen is fences drawn as characters, standing in open field with a lane on its right so the flock can be worked round it. Its gate is a gap in the left fence. |
| **The flock** | 24 sheep, 8 x 8 sprites: walking, or grazing (head down) when slow; facing their way. |
| **The dog** | The stick runs (1.25 pixels a frame, eased). Button 1 barks: for 40 frames its reach is 72 pixels, not 40. Button 2 held crouches: slow (0.375), and its reach drops to 24, so it can creep up without scattering them. (7800basic's joy0fire1 is button 1.) |
| **A sheep's rules** | Neighbours: those within 24 pixels each way, 6 at most. Alarmed (the dog within reach, or a neighbour alarmed: the alarm spreads, a little weaker each time), it wants the middle of its neighbours x 8 (a frightened flock bunches), their velocity, a push out from under their feet (8 - distance, x 24), half its offset to the middle of the flock still out (a straggler comes back), and to run from the dog ((reach - distance) x 8), up to 0.875 pixels a frame. Calm, a quarter of all that, now and then a slow wander, up to 0.19 pixels a frame: it grazes. Within 12 pixels of the field's edge it's pushed off it, as sheep keep off a hedge. |
| **Penned** | A sheep whose middle is inside the pen's fences. A penned sheep is drawn to the pen's middle, not the flock's: it settles. Until all 24 are in at once the gate stays open, and a sheep can walk back out; then it shuts behind them. |
| **The game** | The title: the flock grazing, the dog lying by, the best time. Fire starts a field. The clock counts up (not down) and stops when the gate shuts: the score is the time, the best kept (till the power's off). At 5:00 (LIMIT, sheepdog.bas) it stops anyway: time up. Fire goes back to the title; Reset starts a new field, from anywhere. |
| **The music** | Two POKEYs (or one), the player from Sonar (asm/sound.asm), the songs generated (tools/music.py): the theme on the title; the field, whose voices open a stage every 5 sheep penned (bass and hats, then drums, pad, harmony, and the lead for the last few, a tone higher), each change at the next bar line; a bright one when all are penned; a slow one when time's up. |
| **Steering** | 2 sheep a frame, in turn (each every 12 frames), turning halfway to what it wants each time; 1 a frame after a frame that ran long. Every sheep moves every frame. |
| **Fences** | A sheep's (or the dog's) middle can't come within 4 pixels of a fence (only checked near the pen, and not well inside it). It stops, and its velocity on that axis turns back, halved. |

## How it draws

- **Display lists in cart RAM.** `set dlmemory $4000 $5FFF`: 67 objects a
  zone, room for the whole flock bunched in one.
- **Double buffered.** The game logic can take most of a frame, and a
  frame never shows a half-plotted flock.
- **The flock's own plotter** (`fl_plot`): 4-byte headers, and a sheep
  reaches the next zone only when it starts on line 9 or later of its own
  (an 8-line sprite in a 16-line zone). 7800basic's plotsprite always
  plots both and costs about three times as much.
- **Text and fences** are doublewide characters (8 pixels, 16 lines: the
  menufont's glyphs drawn twice as tall).

### The frame budget

Measured headless (the RIOT timer, `tools/emu/flocktest.lua`), in % of a
60 Hz frame, with the flock on screen:

| | |
|---|---|
| Steering 2 sheep | 27-30 |
| Moving all 24 (the fences) | 13-26 |
| Plotting them | 26-31 |
| The rest | about 8 |

MARIA's DMA is the hidden cost. A zone with the flock bunched in it spends
most of each line reading their headers, so the 6502 runs at about half
speed there. Every routine takes about twice its cycle count once the
flock's on screen. What I measured as I built it:

- **8 steered a frame took 220%.** The game ran at 20 frames a second.
- **The fence loop for every sheep near the pen** took 50%.

The adaptive steering count keeps it at 60. The bot test sees about 12
slow frames in 90 seconds.

## Tests

- `tools/test_flock.sh`: the flock in set scenes, headless.
  - **calm:** the dog parked away, 20 s; the flock's middle mustn't drift
    (under 8 pixels).
  - **flee:** the dog runs at the flock from the right; its middle goes
    left.
  - **drive:** the flock gathered in front of the gate, the dog driving
    from behind; 20 or more penned in 12 s.
  - **speed:** all through, under a second's slowdown.

  It prints the frame budget, section by section.
- `tools/test_game.sh`: the flow. It checks:
  - the title and its song;
  - fire to play (the field's song, bass and hats);
  - 12 penned (the song opens up, at a bar line);
  - all 24 (the gate shuts, the clock stops, the best time is kept, and
    none gets out with the dog among them);
  - back to the title;
  - time up at 5:00, and its song;
  - Reset (a new field).

How well a person can herd, and how fast, is for playing to judge. An
earlier bot herder was more trouble than it told.

### A bug worth remembering

The flock drifted right and down, steadily, to the bottom right corner. In
the separation push, `fo_abs` (|A|) branched on the flags of the last
`lda`, but an `ldx` came between and cleared them. So a neighbour on the
left or above pushed about four times as hard as one on the right or
below.

Found by switching the steering's terms off one at a time: the drift went
with either cohesion or separation off. `fo_abs` now sets its own flags.
The steering's halvings also round toward 0, not down, so there's no
creep up and left either.

## Open questions

- **The feel.** Are the flee strength, the reach and the alarm's spread
  right? Does the crouch earn its button? Is the bark too strong?
- **The time limit.** 5 minutes: right? And should the best time be saved
  (the AstroCart's save, or a High Score Cart)?
- **The fields.** Gates to drive through on the way, a bridge, a cliff, wind
  that drifts the flock, a stubborn ram, lambs that wander, wolves at
  dusk. Which come first?
- **Sound.** A bleat that spreads with the alarm; the bark on a POKEY.
  Do the generated songs suit, or should they be other seeds or styles?

## Plan

1. **Prototype, step 1:** the field, the pen, the flock, the dog.
2. **Step 2** (this): the drift fixed; the title, the clock and the best
   time, the gate shutting, time up, Reset; the music.
3. Then a second field, and the open questions.
