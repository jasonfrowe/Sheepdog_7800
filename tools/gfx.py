#!/usr/bin/env python3
"""Sheepdog's graphics, drawn in code: writes src/gfx/*.png (160A: a 2-bit
palette PNG, index 0 clear, 1-3 the sprite palette's three colours).
Standard library only, so the build needs nothing installed.

Art is ASCII: '.' clear, 'a' 'b' 'c' colours 1, 2, 3. A 160A pixel is
about twice as wide as it is tall, so a sheep 8 pixels wide is 16 on the
screen.

  sheep0-3.png  a sheep, 8 x 8: 0 walking right, 1 grazing right (its head
                down), 2 and 3 the same facing left. a wool, b face and
                legs, c the wool's shadow. Consecutive: plotsprite's frames
  dog0-3.png    the dog, a border collie, 8 x 8: 0 and 1 running right
                (its legs), 2 and 3 left. a black, b white, c tongue
  dog4-5.png    crouched, right and left
  ram0-3.png    a ram (the storm field's), as the sheep: a horns, b face
                and legs, c tan wool. Right after sheep3 (asm/flock.asm's
                plotter takes a ram's frame as sheep0's + 4)
  wolf0-3.png   the wolf, 8 x 8: 0 and 1 running right, 2 and 3 left. a
                grey, b dark, c pale
  crow0-3.png   the crow, 8 x 8: 0 and 1 its wings up and down, right; 2
                and 3 left. a black, b grey, c its beak
  hiker0-4.png  the hiker, 8 x 12, from the front: 0 1 (and 2 3) walking,
                4 standing. a red jacket and hat, b face and hands, c jeans
  font.png      the font, for doublewide characters (8 pixels each, 16
                lines: menufont.png's 8 x 8 glyphs drawn twice as tall),
                ' ' to 'Z' in colour 1 (alphachars, sheepdog.bas: '"' and
                "'" are '~'), then the fence's pieces (FENCE), the letters
                a-h in alphachars, in colours 1-3: a b rails (horizontal),
                c a post with a rail (vertical), d e f g the corners (top
                left, top right, bottom left, bottom right), h a gatepost
                (the end of a rail); then i j k l, the worn patch in front
                of the gate (top left, top right, bottom left, bottom right)
"""

from __future__ import annotations

import random
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GFX = ROOT / "src" / "gfx"

# only for looking at the files: 7800basic takes the indices
PALETTE = [(0, 0, 0), (240, 240, 230), (30, 30, 30), (170, 170, 160)]


def png(name, rows):
    """ASCII art (.abc) to a 2-bit palette PNG"""
    w = len(rows[0])
    assert w % 4 == 0, f"{name}: width {w} not a multiple of 4"
    raw = b""
    for y, r in enumerate(rows):
        assert len(r) == w, f"{name} row {y}: {len(r)} != {w}"
        px = [".abc".index(ch) for ch in r]
        raw += b"\0" + bytes((px[i] << 6) | (px[i + 1] << 4) | (px[i + 2] << 2) | px[i + 3] for i in range(0, w, 4))

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    (GFX / f"{name}.png").write_bytes(
        b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, len(rows), 2, 3, 0, 0, 0))
        + chunk(b"PLTE", bytes(v for c in PALETTE for v in c)) + chunk(b"IDAT", zlib.compress(raw, 9))
        + chunk(b"IEND", b""))


def art(text):
    return [ln.strip() for ln in text.strip().splitlines()]


def mirror(rows):
    return [r[::-1] for r in rows]


SHEEP_WALK = art("""
    ........
    ..caac..
    .caaaac.
    caaaaabb
    aaaaaabb
    .aaaaa..
    .b...b..
    .b...b..
""")
SHEEP_GRAZE = art("""
    ........
    ..caac..
    .caaaac.
    caaaaac.
    aaaaaabb
    .aaaaabb
    .b...b..
    .b...b..
""")
DOG_RUN1 = art("""
    ........
    ......a.
    ......aa
    aaaaaaab
    .aabbaa.
    .aaaaa..
    .b...b..
    b.....b.
""")
DOG_RUN2 = art("""
    ........
    ......a.
    ......aa
    aaaaaaab
    .aabbaa.
    .aaaaa..
    ..b.b...
    ..b.b...
""")
DOG_CROUCH = art("""
    ........
    ........
    ........
    ......a.
    ......aa
    aaaaaaab
    .aabbaac
    bbaaaabb
""")


RAM_WALK = art("""
    ........
    ..cccc.a
    .cccccaa
    ccccccbb
    cccccabb
    .ccccc..
    .b...b..
    .b...b..
""")
RAM_GRAZE = art("""
    ........
    ..cccc..
    .cccccc.
    cccccca.
    ccccccab
    .cccccbb
    .b...b..
    .b...b..
""")
WOLF_RUN1 = art("""
    ........
    ......b.
    .....aab
    a.aaaaaa
    .aaaaacc
    .acccc..
    .b...b..
    b.....b.
""")
WOLF_RUN2 = art("""
    ........
    ......b.
    .....aab
    a.aaaaaa
    .aaaaacc
    .acccc..
    ..b.b...
    ..b.b...
""")
CROW_UP = art("""
    b......b
    .ba..ab.
    ..aaaa..
    ..aaaaac
    ...aa...
    ........
    ........
    ........
""")
CROW_DOWN = art("""
    ........
    ........
    ..aaaa..
    ..aaaaac
    .ba..ab.
    b......b
    ........
    ........
""")
HIKER_TOP = art("""
    ...aa...
    ..aaaa..
    ...bb...
    ..aaaa..
    .aaaaaa.
    .baaaab.
    ..aaaa..
    ..cccc..
    ..c..c..
    ..c..c..
""")
HIKER_WALK1 = HIKER_TOP + art("""
    .c....c.
    .c....c.
""")
HIKER_WALK2 = HIKER_TOP + art("""
    ..c..c..
    .cc..cc.
""")
HIKER_STAND = HIKER_TOP + art("""
    ..c..c..
    ..c..c..
""")


def font():
    """menufont.png (1-bit, 8 x 8 glyphs, glyph k at x = 8k): ' ' to 'Z',
    each line twice, then FENCE"""
    d = (GFX / "menufont.png").read_bytes()
    i, idat = 8, b""
    while i < len(d):
        n = struct.unpack(">I", d[i:i + 4])[0]
        t, c = d[i + 4:i + 8], d[i + 8:i + 8 + n]
        if t == b"IHDR":
            w, h = struct.unpack(">II", c[:8])
        elif t == b"IDAT":
            idat += c
        i += 12 + n
    raw, stride = zlib.decompress(idat), (w + 7) // 8
    bits = [[(raw[y * (stride + 1) + 1 + x // 8] >> (7 - x % 8)) & 1 for x in range(w)] for y in range(h)]
    rows = [""] * 16
    for k in range(32, 91):
        for y in range(16):
            rows[y] += "".join("a" if bits[y // 2][k * 8 + x] else "." for x in range(8))
    for g in FENCE:
        for y in range(16):
            rows[y] += g[y]
    png("font", rows)


# the fence's pieces, 8 x 16: a rail's top, b its shadow, c a post
RAIL = ["........"] * 5 + ["aaaaaaaa", "bbbbbbbb"] + ["........"] * 2 + ["aaaaaaaa", "bbbbbbbb"] + ["........"] * 5
POST = ["...cc..."] * 16


def corner(left, top):
    """a corner post where a rail (to the left or right) meets the upright
    one (up or down)"""
    rows = []
    for y in range(16):
        r = list(RAIL[y]) if RAIL[y] != "........" else list("........")
        if left:
            r = [c if x <= 4 else "." for x, c in enumerate(r)]
        else:
            r = [c if x >= 3 else "." for x, c in enumerate(r)]
        if (top and y >= 4) or (not top and y <= 11):
            r[3] = r[4] = "c"
        rows.append("".join(r))
    return rows


GATEPOST = ["........"] * 3 + ["..cccc.."] * 10 + ["........"] * 3


def patch():
    """the worn patch in front of the gate, 16 x 32 (two characters by two
    rows): bare earth, c, flecked b darker and a paler, rounded off but on
    its right, where it runs into the gateway"""
    rows, rnd = [], random.Random(5)
    for y in range(32):
        d = abs(y - 15.5)
        x0 = int(max(0, (d - 9) * 1.6)) + (1 if y % 5 == 2 else 0)
        r = ""
        for x in range(16):
            k = rnd.randrange(16)
            if x < x0 or d > 15:
                r += "."
            else:
                r += "b" if k < 3 else ("a" if k == 3 else "c")
        rows.append(r)
    return [[r[0:8] for r in rows[0:16]], [r[8:16] for r in rows[0:16]],
            [r[0:8] for r in rows[16:32]], [r[8:16] for r in rows[16:32]]]


FENCE = [RAIL, RAIL, POST, corner(False, True), corner(True, True), corner(False, False), corner(True, False), GATEPOST] + patch()


def main():
    GFX.mkdir(parents=True, exist_ok=True)
    for k, rows in enumerate((SHEEP_WALK, SHEEP_GRAZE, mirror(SHEEP_WALK), mirror(SHEEP_GRAZE))):
        png(f"sheep{k}", rows)
    for k, rows in enumerate((DOG_RUN1, DOG_RUN2, mirror(DOG_RUN1), mirror(DOG_RUN2), DOG_CROUCH, mirror(DOG_CROUCH))):
        png(f"dog{k}", rows)
    for k, rows in enumerate((RAM_WALK, RAM_GRAZE, mirror(RAM_WALK), mirror(RAM_GRAZE))):
        png(f"ram{k}", rows)
    for k, rows in enumerate((WOLF_RUN1, WOLF_RUN2, mirror(WOLF_RUN1), mirror(WOLF_RUN2))):
        png(f"wolf{k}", rows)
    for k, rows in enumerate((CROW_UP, CROW_DOWN, mirror(CROW_UP), mirror(CROW_DOWN))):
        png(f"crow{k}", rows)
    for k, rows in enumerate((HIKER_WALK1, HIKER_WALK2, HIKER_WALK1, HIKER_WALK2, HIKER_STAND)):
        png(f"hiker{k}", rows)
    font()


if __name__ == "__main__":
    main()
