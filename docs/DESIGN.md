# Sheepdog 7800: design

You're a border collie herding a flock across hill farms into pens, past
hikers, crows and wolves. Every sheep runs the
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

## Decisions (prototype, step 3)

| | |
|---|---|
| **The field** | One screen, 160A (three colours a sprite), 16-line zones. The pen stands in the field (drawn as characters), its gate a gap halfway down its left side, a lane behind it. Step 3 swapped it for a paddock down the whole field; that made it far too easy (penned in 10 s: just push right), so step 4 put the pen back. The RP6502 version's worn patch in front of the gate (a weak pull in) was tried too: too easy again, so it's out. |
| **The drift back** | A sheep still out that's got past the gate (above, below or behind the pen) drifts back left, K_BACK, and out of the lane behind the pen toward its nearer end, K_LANE. No more fishing them out from behind. |
| **Five fields** | Picked on the title with the stick, each its own colour, song and best time: 1 meadow (the flock alone), 2 footpath (+ the hiker), 3 hillside (+ the wolf), 4 moor (+ the crow), 5 storm (all, sooner, a faster wolf, and two rams). One new thing a field, so each is learned alone (from the RP6502 version's hazards). |
| **The hazards** | asm/hazard.asm. Each in the flock's arrays after the dog (mv_hold holds it), away, then coming, staying, leaving. The **hiker** walks to the gate and stands in front of it (6 s); the sheep run from it (28 pixels), so none get in. The **wolf** comes from the left and hunts the middle of the flock still out (this side of the fence) for 12 s: they bolt from it (56 pixels) and bunch. The **crow** flies down and circles 20 pixels round the flock's middle: those under it scatter (24 pixels). A bark within 64 sends one off, or the dog running (not crouched) within 16. The **rams** (sheep 0 and 1, tan) notice the dog only within 14 pixels till it barks, and take no alarm from the others. Each hazard calls as it comes and when it's sent off. |
| **The pen's safe** | Nothing gets a penned sheep out: the hazards don't frighten it, the fences hide the dog from it when the dog's beside or behind the pen, and it counts only penned sheep as its neighbours, so the flock outside can't draw it (or its alarm) back out through the gate. (The RP6502 version's crow flushed the pen; that undid the player's work, so it's gone.) |
| **The best times** | One a field, on a SaveKey (asm/save.asm, savekey.asm from Cosmic Arc II): 13 bytes at $7A00, checksummed. No SaveKey: kept till the power's off. The web player keeps them in the browser. |
| **The flock** | 24 sheep, 8 x 8 sprites: walking, or grazing (head down) when slow; facing their way. |
| **The dog** | The stick runs (1.25 pixels a frame, eased). Button 1 barks: for 40 frames its reach is 72 pixels, not 40. Button 2 held crouches: slow (0.375), and its reach drops to 24, so it can creep up without scattering them. (7800basic's joy0fire1 is button 1.) |
| **A sheep's rules** | Neighbours: those within 24 pixels each way, 6 at most. Alarmed (the dog within reach, or a neighbour alarmed: the alarm spreads, a little weaker each time), it wants the middle of its neighbours x 8 (a frightened flock bunches), their velocity, a push out from under their feet (8 - distance, x 24), half its offset to the middle of the flock still out (a straggler comes back), and to run from the dog ((reach - distance) x 8), up to 0.875 pixels a frame. Calm, a quarter of all that, now and then a slow wander, up to 0.19 pixels a frame: it grazes. Within 12 pixels of the field's edge it's pushed off it, as sheep keep off a hedge. |
| **Penned** | A sheep whose middle is inside the pen's fences. A penned sheep is drawn to the pen's middle, not the flock's: it settles. Until all 24 are in at once the gate stays open, and a sheep can walk back out; then it shuts behind them. |
| **The game** | The title: the flock grazing, the dog lying by, the field chosen and its best time. Fire starts it. The clock counts up (not down) and stops when the gate shuts: the score is the time, the field's best saved. At 5:00 (LIMIT, sheepdog.bas) it stops anyway: time up. Fire goes back to the title; Reset starts the field again, from anywhere. |
| **The music** | Two POKEYs (or one), the player from Sonar (asm/sound.asm), the songs generated (tools/music.py): the theme on the title; a song for each field, whose voices open a stage every 5 sheep penned (bass and hats, then drums, pad, harmony, and the lead for the last few, a tone higher), each change at the next bar line; a bright one when all are penned; a slow one when time's up. The effects on the TIA through the player: the bark, the hazards' calls, the gate's clang. |
| **Steering** | 2 sheep a frame, in turn (each every 12 frames), turning halfway to what it wants each time; 1 a frame after a frame that ran long. Every sheep moves every frame. |
| **The fence** | A sheep's (or the dog's, or a hazard's) middle can't come within 4 pixels of it, but in the open gate (only checked near it). It stops, and its velocity across turns back, halved. |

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
- **The fence loop for every sheep near the pen** took 50%. Now it runs
  only for a sheep that's changed pixel and is in a fence's 9-pixel band.
- **A zone too full** (21 or so sheep on a line; 19 with the pen's rails)
  runs out of MARIA's time and drops the last objects in its list. The
  dog and the hazards are plotted first, and the flock from a different
  sheep each frame (5 on), so the ones dropped change: they flicker, not
  vanish.
- **The pen's uprights** are drawn a character each, not with blanks
  between (each blank character costs DMA on every line of its zone).

The adaptive steering count keeps it at 60. The bot test sees about 12
slow frames in 90 seconds.

## Tests

- `tools/test_flock.sh`: the flock in set scenes, headless.
  - **calm:** the dog parked away, 20 s; the flock's middle mustn't drift
    (under 8 pixels).
  - **flee:** the dog runs at the flock from the right; its middle goes
    left.
  - **lane:** 6 calm in the lane behind the pen; none still there after
    15 s (all of them without the drift).
  - **drive:** the flock gathered in front of the gate, the dog driving
    from behind; 20 or more penned in 12 s.
  - **speed:** all through, under a second's slowdown.

  It prints the frame budget, section by section.
- `tools/test_game.sh`: the flow. It checks:
  - the title and its song;
  - the stick picking the field (and wrapping round);
  - fire to play (the field's song, bass and hats);
  - 12 penned (the song opens up, at a bar line);
  - all 24 (the gate shuts, the clock stops, the best time is kept, and
    none gets out with the dog among them);
  - back to the title;
  - time up at 5:00, and its song;
  - Reset (a new field).
- `tools/test_hazards.sh`: each hazard on its field, called in at once:
  - the hiker reaches the gate and stands there, calling as it comes; a
    bark sends it off (and is heard), and it's away till the next;
  - the wolf: the flock alarmed as it comes; the dog running at it sends
    it off the field;
  - the crow circles the flock (alarmed under it); a bark sends it off;
  - the rams: a sheep 20 pixels from the dog is alarmed, a ram isn't; a
    bark, and it is;
  - the pen safe: 12 penned, every hazard about for 10 s, none gets out;
  - the frame rate.
- `tools/test_save.sh`: two runs on one SaveKey: no best times on a blank
  one; a field won, its best saved; powered on again, it's loaded and on
  the title.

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

- **The hazards' feel.** How soon and how often they come (hz_first,
  hz_next), how long they stay, how far the sheep run from them, how
  near a bark sends them off. All tables in asm/hazard.asm.
- **Speed with everything about.** The storm field with all three hazards
  out loses about 5% of its frames (the adaptive steering holds it: it
  steers one sheep, not two, after a frame over BUSY, 24, of the RIOT's
  29 ticks). The
  hazards' fear (a trig call each, for each steered sheep) and their three
  plotsprites are the cost.

- **The feel.** Are the flee strength, the reach and the alarm's spread
  right? Does the crouch earn its button? Is the bark too strong?
- **The time limit.** 5 minutes: right for every field?
- **The SaveKey address.** $7A00-$7A0C, still to be reserved in AtariAge's
  list.
- **More fields.** Gates to drive through on the way, a bridge, a cliff,
  wind that drifts the flock, lambs that wander.
- **Sound.** A bleat that spreads with the alarm. Do the generated songs
  suit, or should they be other seeds or styles?

## Plan

1. **Prototype, step 1:** the field, the pen, the flock, the dog.
2. **Step 2:** the drift fixed; the title, the clock and the best
   time, the gate shutting, time up, Reset; the music.
3. **Step 3:** the paddock (no lane behind the pen); five fields
   picked on the title, with the hiker, the wolf, the crow and the rams
   (from the RP6502 version); best times saved on a SaveKey; a song for
   each field; the effects.
4. **Step 4** (this): the pen back (the paddock was too easy), with the
   drift back out from behind it (from the RP6502 version); the flock's
   plotting order turned each frame, so a zone too full for MARIA flickers
   rather than losing the same sheep.
5. Then tuning the hazards by playing, and the open questions.
