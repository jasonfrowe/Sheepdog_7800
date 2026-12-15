#!/usr/bin/env python3
"""Build Sheepdog's manual: a 5 x 7 inch booklet (docs/manual/manual.html,
laid out like Sonar's and Cosmic Arc II's), its images and its PDF.

    tools/make_manual.py            # images from the shots, the PDF
    tools/make_manual.py --shots    # take the screenshots again first
    tools/make_manual.py --no-pdf   # images only

--shots runs the a7800 fork headless (A7800, as the tests) with
tools/emu/manualshots.lua, which sets each scene up in RAM: the emulation
is deterministic, so the shots are always the same pictures. The raw
snapshots go in build/manual/; the cropped ones in docs/manual/img/, with
the sprites drawn from src/gfx/*.png in the game's colours. Standard
library only (PNGs read and written here); the PDF needs Google Chrome.
"""

import argparse
import os
import struct
import subprocess
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ROM = ROOT / "build" / "sheepdog.a78"
GFX = ROOT / "src" / "gfx"
MAN = ROOT / "docs" / "manual"
IMG = MAN / "img"
RAW = ROOT / "build" / "manual"
A7800 = Path(os.environ.get("A7800", Path.home() / "Software" / "a7800" / "mame64"))
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

# a snapshot is 320 x 243: the display's 12 zones of 16 lines from line TOP
TOP = 27
# the game's colours, as the emulator shows them: P1 the sheep (wool, face,
# shadow), P2 the dog (coat, white, tongue)
WHITE, BLACK, GREY, TONGUE = (239, 239, 239), (0, 0, 0), (147, 147, 147), (147, 57, 0)
SHEEP, DOG = (WHITE, BLACK, GREY), (BLACK, WHITE, TONGUE)
GOLD, TAN = (219, 209, 98), (162, 109, 0)
RAM, CROW = (GOLD, BLACK, TAN), (BLACK, GREY, GOLD)
WOLF = ((118, 118, 118), (51, 51, 51), (175, 175, 175))
HIKER = ((147, 44, 71), (251, 180, 145), (45, 86, 189))
SHOTS = ["title", "field", "bark", "crouch", "drive", "won", "timeup", "hiker", "wolf", "crow", "storm"]


def png_read(path):
    """-> (width, height, rows of (r, g, b) tuples): 8-bit RGB, or a
    palette of 1-8 bits"""
    d = Path(path).read_bytes()
    i, idat, pal = 8, b"", None
    while i < len(d):
        n, t = struct.unpack(">I4s", d[i:i + 8])
        c = d[i + 8:i + 8 + n]
        if t == b"IHDR":
            w, h, depth, ctype = struct.unpack(">IIBB", c[:10])
        elif t == b"PLTE":
            pal = [tuple(c[k:k + 3]) for k in range(0, len(c), 3)]
        elif t == b"IDAT":
            idat += c
        i += 12 + n
    raw = zlib.decompress(idat)
    chans = 3 if ctype == 2 else 1
    bpp = max(1, chans * depth // 8)
    stride = (w * chans * depth + 7) // 8
    prev, o, rows = bytearray(stride), 0, []
    for _ in range(h):
        ft, line = raw[o], bytearray(raw[o + 1:o + 1 + stride])
        o += 1 + stride
        for x in range(stride):
            a = line[x - bpp] if x >= bpp else 0
            b = prev[x]
            c = prev[x - bpp] if x >= bpp else 0
            if ft == 1:
                line[x] = (line[x] + a) & 255
            elif ft == 2:
                line[x] = (line[x] + b) & 255
            elif ft == 3:
                line[x] = (line[x] + (a + b) // 2) & 255
            elif ft == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        prev = line
        if ctype == 2:
            rows.append([tuple(line[3 * x:3 * x + 3]) for x in range(w)])
        else:
            px = [(line[x * depth // 8] >> (8 - depth - (x * depth) % 8)) & ((1 << depth) - 1) for x in range(w)]
            rows.append(px if ctype == 0 and pal is None else px)
    return w, h, rows, pal


def png_write(path, rows, alpha=False):
    w, h = len(rows[0]), len(rows)
    n = 4 if alpha else 3
    raw = b"".join(b"\0" + bytes(v for p in r for v in p[:n]) for r in rows)

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    Path(path).write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6 if alpha else 2, 0, 0, 0))
                           + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def scale(rows, k):
    return [[p for p in r for _ in range(k)] for r in rows for _ in range(k)]


def crop(name, box=None, out=None, k=1):
    """a shot's display (or the box x0, y0, x1, y1 of it, in the display's
    pixels), scaled by k, into img/"""
    _, _, rows, _ = png_read(RAW / (name + ".png"))
    x0, y0, x1, y1 = box or (0, 0, 320, 192)
    png_write(IMG / ((out or name) + ".png"), scale([r[x0:x1] for r in rows[TOP + y0:TOP + y1]], k))


def sprite(out, src, colours, k=6):
    """a sprite's PNG (inks 1-3) in its palette's colours, clear round it,
    scaled by k (a 160A pixel twice as wide as it's tall)"""
    _, _, rows, _ = png_read(GFX / (src + ".png"))
    rows = [[p for p in r for _ in range(2)] for r in rows]
    png_write(IMG / (out + ".png"), scale([[colours[v - 1] + (255,) if v else (0, 0, 0, 0) for v in r] for r in rows], k), alpha=True)


def take_shots():
    RAW.mkdir(parents=True, exist_ok=True)
    for p in RAW.glob("*.png"):
        p.unlink()
    subprocess.run([str(A7800), "a7800", "-cart", str(ROM), "-video", "none", "-sound", "none", "-nothrottle",
                    "-seconds_to_run", "120", "-snapshot_directory", str(RAW),
                    "-autoboot_script", str(ROOT / "tools" / "emu" / "manualshots.lua"), "-skip_gameinfo", "-nomouse"],
                   cwd=str(A7800.parent), check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    missing = [s for s in SHOTS if not (RAW / (s + ".png")).exists()]
    if missing:
        raise SystemExit("no shot of " + ", ".join(missing))


def images():
    IMG.mkdir(parents=True, exist_ok=True)
    for n in SHOTS:
        crop(n)
    crop("field", (0, 0, 320, 16), "hud", 2)               # the status line
    crop("won", (150, 40, 300, 150), "pen_zoom", 2)         # the gate, shut
    crop("drive", (150, 40, 300, 150), "gate_zoom", 2)      # the gate, open
    sprite("spr_sheep", "sheep0", SHEEP)
    sprite("spr_graze", "sheep1", SHEEP)
    sprite("spr_dog", "dog0", DOG)
    sprite("spr_crouch", "dog4", DOG)
    sprite("spr_ram", "ram0", RAM)
    sprite("spr_wolf", "wolf0", WOLF)
    sprite("spr_crow", "crow0", CROW)
    sprite("spr_hiker", "hiker4", HIKER)


def pdf():
    out = MAN / "Sheepdog_Manual_5x7.pdf"
    subprocess.run([CHROME, "--headless", "--disable-gpu", "--no-pdf-header-footer",
                    "--print-to-pdf=" + str(out), (MAN / "manual.html").as_uri()],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    print("wrote", out.relative_to(ROOT))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--shots", action="store_true", help="take the screenshots again")
    ap.add_argument("--no-pdf", action="store_true")
    a = ap.parse_args()
    if a.shots or not (RAW / "title.png").exists():
        take_shots()
    images()
    if not a.no_pdf:
        pdf()


if __name__ == "__main__":
    main()
