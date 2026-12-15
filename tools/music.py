#!/usr/bin/env python3
"""Sheepdog's music: writes src/gen/music.asm (the songs) and src/gen/sfx.asm
(the driver's effect tables), for asm/sound.asm (the POKEY player from Sonar,
Man Yells at Cloud and Cosmic Arc II, the same stream format). Six voices:
lead and bass on POKEY 1, harmony, pad, drums and hats on POKEY 2. With one
POKEY the driver plays the lead, the bass (an octave up) and the drums.

The songs are generated (tools/musicgen, from Cosmic Arc II): a seed and a
style each (musicgen/compose.py STYLE_NAMES); change one and rebuild to
hear another. All of it lives in bank 7 with the player (sheepdog.bas).

  MUS_TITLE  the theme: the title screen
  MUS_WON    all penned: the gate shut
  MUS_OVER   the time's up
  MUS_FIELD  the fields' songs, one each from here (MUS_FIELD + the field,
             0-4): their voices open, and they lift a key, as the pen
             fills (sheepdog.bas: fieldmask, fieldkey)

The effects, on the TIA: the bark, and the hazards' calls (asm/hazard.asm:
coming, and sent off), and the gate shutting.
"""

from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GEN = ROOT / "src" / "gen"

NAMES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
BASE = 24          # note 0 = C1


def midi(s):
    s = s.strip()
    name, octv = s[:-1], int(s[-1])
    return 12 * (octv + 1) + NAMES[name]


def note(s):
    return midi(s) - BASE


def parse(text):
    """'E5:2 A5:2 r:4' -> [(note or None, sixteenths)]"""
    out = []
    for tok in text.split():
        n, d = tok.split(":")
        out.append((None if n == "r" else note(n), int(d)))
    return out


# ---------------------------------------------------------------------------
# Instruments: envelope (volumes a frame, last held), arpeggio (offsets a frame, looped)
INSTR = [
    ("lead", [12, 13, 12, 11, 10, 10, 9, 9, 9, 8, 8, 8, 8, 7], None),
    ("bass", [13, 12, 11, 10, 9, 8, 7, 7, 6], None),
    ("arpmin", [7, 7, 6, 6, 6, 5, 5, 5, 5, 4], [0, 0, 3, 3, 7, 7, 12, 12]),
    ("arpmaj", [7, 7, 6, 6, 6, 5, 5, 5, 5, 4], [0, 0, 4, 4, 7, 7, 12, 12]),
    ("pluck", [13, 11, 9, 7, 6, 5, 4, 3, 2, 0], None),
    ("pad", [3, 4, 5, 6, 6, 6, 6, 5], None),
    ("stab", [14, 12, 9, 7, 5, 4, 3, 2, 1, 0], None),
    # the generated songs' (the composer writes its own arpeggios)
    ("glead", [11, 12, 11, 10, 10, 9, 9, 9, 8, 8, 8, 8, 8, 7], None),
    ("gbass", [13, 12, 11, 10, 10, 9, 9, 8, 8, 8, 7], None),
    ("garp", [9, 8, 7, 6, 5, 5, 4, 4, 3], None),
    ("gpad", [2, 3, 4, 5, 6, 6, 6, 6, 6, 5], None),
]
INS = {n: i for i, (n, _, _) in enumerate(INSTR)}

# Drums on POKEY 2 channels 3 (kick, snare, tom) and 4 (hats), at the 64 kHz
# clock: (AUDC, AUDF) a frame. AUDC: $A_ pure tone, $C_ poly4 (a low buzz),
# $8_ noise; AUDF: the pitch, 64 kHz / 2 / (AUDF + 1). The kick: a poly4
# thump, then a tone falling to 125 Hz.
DRUMS = [
    ("kick", [(0xCF, 50), (0xAE, 150), (0xAC, 185), (0xAA, 215), (0xA8, 240), (0xA6, 255), (0xA4, 255), (0xA2, 255)]),
    ("snare", [(0x8F, 5), (0x8D, 7), (0x8B, 9), (0x89, 10), (0x87, 11), (0x85, 12), (0x83, 13), (0x82, 14), (0x81, 15)]),
    ("hat", [(0x85, 0), (0x83, 0), (0x81, 0)]),
    ("ohat", [(0x85, 0), (0x84, 0), (0x84, 0), (0x83, 0), (0x83, 0), (0x82, 0), (0x82, 0), (0x81, 0)]),
    ("tom", [(0xAD, 100), (0xAB, 120), (0xA9, 140), (0xA7, 160), (0xA5, 180), (0xA3, 200)]),
]
HATS = {"hat", "ohat"}
DR = {n: i for i, (n, _) in enumerate(DRUMS)}


def drum_parse(text):
    out = []
    for tok in text.split():
        n, d = tok.split(":")
        out.append((None if n == "r" else DR[n], int(d)))
    return out


SPEED = [7]       # the song being written's frames a sixteenth (Stream.notes)


class Stream:
    def __init__(self, label):
        self.label = label
        self.lines = []
        self.marks = {}

    def mark(self, name):
        self.lines.append(f"{self.label}_{name}")

    def ins(self, name):
        self.lines.append(f"    .byte $81,{INS[name]}")

    def trans(self, t):
        self.lines.append(f"    .byte $85,{t & 255}")

    def notes(self, seq, maxd=None):
        """notes (n, sixteenths): the stream holds frames (sixteenths * the
        song's speed, SPEED[0]), at most 255 a byte"""
        sp = SPEED[0]
        maxd = 255 // sp
        for n, d in seq:
            while d > 0:
                dd = min(d, maxd)
                if n is None:
                    self.lines.append(f"    .byte $80,{dd * sp}")
                else:
                    self.lines.append(f"    .byte {n},{dd * sp}")
                d -= dd

    def call(self, label):
        self.lines.append(f"    .byte $83,<{label},>{label}")

    def jump(self, name):
        self.lines.append(f"    .byte $82,<{self.label}_{name},>{self.label}_{name}")

    def end(self):
        self.lines.append("    .byte $86")

    def ret(self):
        self.lines.append("    .byte $84")




# ---------------------------------------------------------------------------
# Generated songs (tools/musicgen). Each: its label prefix, the seed, the
# style (musicgen/compose.py STYLE_NAMES: 1 kraftwerk, 7 synthwave, 11
# eurobeat, 12 chiparcade, ...), its mood.
# skip_intro: start at the first section with all its parts but one, and
# loop back there (no build-up, no fade-out): for a song that has to come
# in strong (the composer's intro brings one part in at a time).
GENERATED = {
    # the theme (the title): chip arcade, G major, an easy amble: a morning
    # on the hill
    "title": dict(pre="mt", seed=1707, style=12, skip_intro=True,
                  mood=dict(key_root=7, scale="major", bpm=100, intensity=0.25, target_seconds=60)),
    # the field: Kraftwerk, D mixolydian, a steady trot. One song for the
    # whole field: sheepdog.bas opens its voices as the pen fills
    # (fieldmask), from a pulse to the whole band, and lifts it a tone for
    # the last few (fieldkey). It starts with everyone playing, so the
    # count alone says who's heard
    "field": dict(pre="mf", seed=2412, style=1, skip_intro=True,
                  mood=dict(key_root=2, scale="mixolydian", bpm=112, intensity=0.45, target_seconds=80)),
    # the other fields', as the first: the footpath (the hiker), chip
    # arcade, A major, bouncy
    "field2": dict(pre="mf2", seed=3101, style=12, skip_intro=True,
                   mood=dict(key_root=9, scale="major", bpm=116, intensity=0.45, target_seconds=80)),
    # the hillside (the wolf): fusion, E dorian, wary
    "field3": dict(pre="mf3", seed=3202, style=13, skip_intro=True,
                   mood=dict(key_root=4, scale="dorian", bpm=120, intensity=0.5, target_seconds=80)),
    # the moor (the crow): airwolf, B minor, wide and windy
    "field4": dict(pre="mf4", seed=3303, style=14, skip_intro=True,
                   mood=dict(key_root=11, scale="minor", bpm=124, intensity=0.55, target_seconds=80)),
    # the storm (everything): FM rock, D minor, driving
    "field5": dict(pre="mf5", seed=3404, style=10, skip_intro=True,
                   mood=dict(key_root=2, scale="minor", bpm=140, intensity=0.65, target_seconds=80)),
    # all penned: eurobeat, D major, quick and bright
    "won": dict(pre="mw", seed=2424, style=11, skip_intro=True,
                mood=dict(key_root=2, scale="major", bpm=132, intensity=0.6, target_seconds=30)),
    # the time's up: synthwave, D minor, slow: the light going
    "over": dict(pre="mo", seed=500, style=7, skip_intro=True,
                 mood=dict(key_root=2, scale="minor", bpm=80, intensity=0.2, target_seconds=30)),
}


def _composer():
    sys.path.insert(0, str(ROOT / "tools"))
    from musicgen import compose
    from musicgen.tracks import MoodPreset
    from musicgen.furwriter import FurInstrument, FurOp, NOTE_OFF
    # the composer picks OPL2 patches from a bank; the POKEY has none, so a
    # stand-in (only the picks' random draws matter, to keep a seed's song)
    bank = [FurInstrument(name=str(i), alg=0, fb=0, op0=FurOp(mult=1), op1=FurOp(mult=1)) for i in range(256)]
    return compose, MoodPreset, NOTE_OFF, bank


def _fold(n, lo, hi):
    """our note (0 = C1) into lo..hi by octaves"""
    while n > hi:
        n -= 12
    while n < lo:
        n += 12
    return n


def song_generated(name):
    g = GENERATED[name]
    compose, MoodPreset, NOTE_OFF, bank = _composer()
    song, _ = compose.generate_track(name, MoodPreset(**g["mood"]), g["seed"], bank, style=g["style"])
    pre, plen = g["pre"], song.pattern_len
    SPEED[0] = song.speed
    if g.get("skip_intro"):
        # the sections with all their parts, or all but one
        empty = max(p for (_, p) in song.patterns)
        roles = compose.ROLE_TO_CHANNEL.values()
        active = [sum(1 for c in roles if song.orders[c][k] != empty and song.patterns[(c, song.orders[c][k])])
                  for k in range(len(song.orders[0]))]
        full = [k for k, a in enumerate(active) if a >= max(active) - 1]
        a, b = full[0], full[-1] + 1
        song.orders = [o[a:b] for o in song.orders]
    maxd = max(1, 255 // song.speed)          # the player's wait: sixteenths * speed < 256
    ch = compose.ROLE_TO_CHANNEL
    # Furnace note values: C-4 (MIDI 60) is 108; ours: C1 (MIDI 24) is 0
    conv = lambda v: v - 72
    ranges = {"lead": (0, 95), "bass": (0, 95), "arp": (24, 57), "pad": (24, 57)}   # 8-bit: C3-A5
    subs = []

    def events(cells):
        """a pattern's cells -> [(note or None, sixteenths)]"""
        out, cur, start = [], None, 0
        for row in sorted(cells):
            c = cells[row]
            if c.note is None:
                continue
            if row > start:
                out.append((cur, row - start))
            cur = None if c.note >= NOTE_OFF else c.note
            start = row
        out.append((cur, plen - start))
        merged = []
        for n, d in out:
            if merged and n is None and merged[-1][0] is None:
                merged[-1] = (None, merged[-1][1] + d)
            elif d > 0:
                merged.append((n, d))
        return merged

    def sub_label(voice, key):
        return f"{pre}_s{voice}_{key}"

    made = set()

    def melodic(voice, role, ins):
        st = Stream(f"{pre}_v{voice}")
        st.ins(ins)
        st.mark("loop")
        c = ch[role]
        lo, hi = ranges[role]
        for pidx in song.orders[c]:
            lab = sub_label(voice, pidx)
            if lab not in made:
                made.add(lab)
                sub = Stream(lab)
                sub.lines.append(lab)
                seq = [(None if n is None else _fold(conv(n), lo, hi), d) for n, d in events(song.patterns[(c, pidx)])]
                sub.notes(seq, maxd)
                sub.ret()
                subs.append(sub)
            st.call(lab)
        st.jump("loop")
        return st

    def drums(voice, roles):
        st = Stream(f"{pre}_v{voice}")
        st.mark("loop")
        for k in range(len(song.orders[ch[roles[0]]])):
            pids = tuple(song.orders[ch[r]][k] for r in roles)
            lab = sub_label(voice, "_".join(str(p) for p in pids))
            if lab not in made:
                made.add(lab)
                hits = {}
                for r, p in zip(roles, pids):
                    for row, cell in song.patterns[(ch[r], p)].items():
                        if cell.note is not None and cell.note < NOTE_OFF:
                            if r == "snare" or row not in hits:
                                hits[row] = r
                rows = sorted(hits)
                seq = []
                if not rows or rows[0] > 0:
                    seq.append((None, rows[0] if rows else plen))
                for i, row in enumerate(rows):
                    gap = (rows[i + 1] if i + 1 < len(rows) else plen) - row
                    r = hits[row]
                    if r == "hat":
                        r = "ohat" if gap >= 4 else "hat"       # a long gap: let it ring
                    seq.append((DR[r], gap))
                sub = Stream(lab)
                sub.lines.append(lab)
                sub.notes(seq, maxd)
                sub.ret()
                subs.append(sub)
            st.call(lab)
        st.jump("loop")
        return st

    voices = [melodic(0, "lead", "glead"), melodic(1, "bass", "gbass"),
              melodic(2, "arp", "garp"), melodic(3, "pad", "gpad"),
              drums(4, ("kick", "snare")), drums(5, ("hat",))]
    return voices, subs, song.speed


# ---------------------------------------------------------------------------
# TIA effects: (AUDC, AUDF, AUDV) a frame; channel; priority
def notes_fx(c, fs, each, v):
    out = []
    for f in fs:
        out += [(c, f, v)] * each
    return out


def sweep(c, f0, f1, v0, v1, n):
    return [(c, round(f0 + (f1 - f0) * i / (n - 1)), round(v0 + (v1 - v0) * i / (n - 1))) for i in range(n)]


def gap(n):
    return [(0, 0, 0)] * n


# (name, TIA channel, priority, frames). AUDC 7 and 4 tones, 12 a lower
# one, 3 a rasp, 8 noise; a lower AUDF is a higher note
SFX = [
    # the bark: a yelp, channel 0 (the rest on 1)
    ("BARK", 0, 2, [(7, 4 + b // 2, 8) for b in range(15, -1, -1)]),
    # the hiker: "hey!", a whistle up; sent off, a whistle down
    ("HIKER", 1, 1, notes_fx(4, [12], 8, 6) + gap(2) + notes_fx(4, [9], 12, 6)),
    ("HIKER_OFF", 1, 2, sweep(4, 9, 20, 6, 2, 14)),
    # the wolf: a howl, up and falling away; sent off, a yelp
    ("WOLF", 1, 1, sweep(12, 22, 14, 2, 7, 25) + sweep(12, 14, 24, 7, 1, 35)),
    ("WOLF_OFF", 1, 2, sweep(4, 6, 14, 8, 3, 10)),
    # the crow: caw caw; sent off, a flutter of wings
    ("CROW", 1, 1, notes_fx(3, [10], 6, 7) + gap(5) + notes_fx(3, [12], 8, 6)),
    ("CROW_OFF", 1, 2, [(8, 2, 5 if i % 2 else 0) for i in range(14)]),
    # the gate shut: a clang
    ("GATE", 1, 3, sweep(12, 8, 9, 10, 0, 24)),
]


def f8(n):
    """the 8-bit voices: POKEY's 64 kHz clock (1.79 MHz / 28)"""
    f = 440.0 * 2 ** ((n + BASE - 69) / 12)
    v = round(1789773 / 28 / (2 * f) - 1)
    return max(0, min(255, v))


def f16(n):
    f = 440.0 * 2 ** ((n + BASE - 69) / 12)
    v = round(1789773 / (2 * f) - 7)
    return max(0, min(65535, v))


def main():
    out = ["; Generated by tools/music.py. Do not edit. The songs (the fixed bank).", ""]
    sfx = ["; Generated by tools/music.py. Do not edit. The effects (the fixed bank).", ""]
    hand = []
    gen = ["title", "won", "over", "field", "field2", "field3", "field4", "field5"]
    # the songs' numbers (MUS_*) stay put, however each is made
    names = [h[0] for h in hand] + gen
    for i, nm in enumerate(names):
        sfx.append(f"MUS_{nm.upper()} = {i}")
    out.append("song_lo .byte " + ",".join(f"<song_{i}" for i in range(len(names))))
    out.append("song_hi .byte " + ",".join(f">song_{i}" for i in range(len(names))))
    streams = []
    for i, (nm, speed, p, fn) in enumerate(hand):
        out.append(f"song_{i} .byte {speed},$3F")
        out.append("    .word " + ",".join(f"{p}_v{k}" for k in range(6)))
        SPEED[0] = speed
        streams += fn()
    for nm in gen:
        voices, subs, speed = song_generated(nm)
        out.append(f"song_{names.index(nm)} .byte {speed},$3F")
        out.append("    .word " + ",".join(f"{GENERATED[nm]['pre']}_v{k}" for k in range(6)))
        streams += voices + subs
    for st in streams:
        if not (st.lines and st.lines[0] == st.label):
            out.append(st.label)
        out += st.lines
    for i, (nm, env, arp) in enumerate(INSTR):
        out.append(f"ins_env_{i} .byte " + ",".join(str(v) for v in env) + ",$FF")
        if arp:
            out.append(f"ins_arp_{i} .byte " + ",".join(str(v) for v in arp) + ",$FF")
    out.append("ins_env_lo .byte " + ",".join(f"<ins_env_{i}" for i in range(len(INSTR))))
    out.append("ins_env_hi .byte " + ",".join(f">ins_env_{i}" for i in range(len(INSTR))))
    out.append("ins_arp_lo .byte " + ",".join(f"<ins_arp_{i}" if a else "0" for i, (_, _, a) in enumerate(INSTR)))
    out.append("ins_arp_hi .byte " + ",".join(f">ins_arp_{i}" if a else "0" for i, (_, _, a) in enumerate(INSTR)))
    for i, (nm, mac) in enumerate(DRUMS):
        out.append(f"drum_{i} .byte " + ",".join(f"${c:02X},{f}" for c, f in mac) + ",0")
    out.append("drum_lo .byte " + ",".join(f"<drum_{i}" for i in range(len(DRUMS))))
    out.append("drum_hi .byte " + ",".join(f">drum_{i}" for i in range(len(DRUMS))))
    fr = [f16(n) for n in range(108)]
    out.append("f16lo")
    for i in range(0, 108, 12):
        out.append("    .byte " + ",".join(str(v & 255) for v in fr[i:i + 12]))
    out.append("f16hi")
    for i in range(0, 108, 12):
        out.append("    .byte " + ",".join(str(v >> 8) for v in fr[i:i + 12]))
    out.append("f8tab")
    for i in range(0, 108, 12):
        out.append("    .byte " + ",".join(str(f8(n)) for n in range(i, i + 12)))
    for i, (nm, ch, pri, data) in enumerate(SFX):
        sfx.append(f"SFX_{nm} = {i + 1}")
        sfx.append(f"sfxd_{i + 1}")
        for k in range(0, len(data), 12):
            sfx.append("    .byte " + ",".join(f"{c},{f},{v}" for c, f, v in data[k:k + 12]))
        sfx.append("    .byte $FF")
    ids = range(len(SFX) + 1)
    sfx.append("sfx_chan .byte 0," + ",".join(str(s[1]) for s in SFX))
    sfx.append("sfx_pri .byte 0," + ",".join(str(s[2]) for s in SFX))
    sfx.append("sfx_dlo .byte 0," + ",".join(f"<sfxd_{i}" for i in ids if i))
    sfx.append("sfx_dhi .byte 0," + ",".join(f">sfxd_{i}" for i in ids if i))
    GEN.mkdir(parents=True, exist_ok=True)
    (GEN / "music.asm").write_text("\n".join(out) + "\n")
    (GEN / "sfx.asm").write_text("\n".join(sfx) + "\n")
    size = sum(len(l.split(",")) for l in out if ".byte" in l)
    print(f"music: about {size} bytes; {len(names)} songs, {len(SFX)} effects")


if __name__ == "__main__":
    main()
