"""The Reaper pointer theme: bone-coloured pixel cursors with an ink outline,
so they read on the dark desktop and on white web pages alike, drawn on a
16 pixel grid and scaled by whole pixels (24 = 1x, 48 = 2x, 64 = 3x, 96 = 4x),
so they stay sharp at every size Settings > Access offers.

    python3 art/cursor_art.py            writes packages/reaper-os-desktop/cursors/
    python3 art/cursor_art.py preview    writes /tmp/cursors.png

XCursor files are written by hand (the format is a small header, a table of
contents and ARGB images), so nothing extra is needed to build them.
"""
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop/cursors"
SIZES = [(24, 1), (48, 2), (64, 3), (96, 4)]

# Palette letters: ink outline, bone fill, bone light, bone shade, ember, deep ember, sand.
COL = {"K": "0b0a0d", "B": "ebcfb1", "L": "f7e6cc", "S": "ab9a8c", "E": "c7582e", "D": "8f3c29",
       "O": "dcb57e", "G": "5d534f"}

ARROW = """
K...........
KK..........
KLK.........
KLBK........
KLBBK.......
KLBBBK......
KLBBBBK.....
KLBBBBBK....
KLBBBBBBK...
KLBBBBBBBK..
KLBBBBBSSSK.
KLBBSBBKKKKK
KLBSKKBSK...
KLSK.KSBK...
KSK...KSBK..
KK....KBSK..
K......KK...
"""

HAND = """
.....KK.........
....KLBK........
....KLBK........
....KLBK........
....KLBKKK......
....KLBKBBKKK...
..KKKLBKBBKBBKK.
.KLBKLBBBBKBBKBK
.KLBKBBBBBBBBKBK
..KBBBBBBBBBBBBK
..KBBBBBBBBBBBSK
...KBBBBBBBBBBSK
...KBBBBBBBBBSK.
....KBBBBBBBBSK.
....KEEEEEEEEDK.
....KKKKKKKKKKK.
"""

GRAB = """
................
................
....KK.KK.KK....
...KLBKLBKLBKK..
...KLBKLBKLBKBK.
.KKKLBKLBKLBKBK.
KLBKLBBBBBBBKBK.
KLBKBBBBBBBBBBK.
.KBBBBBBBBBBBBK.
.KBBBBBBBBBBBSK.
..KBBBBBBBBBBSK.
..KBBBBBBBBBSK..
...KBBBBBBBBSK..
...KEEEEEEEEDK..
...KKKKKKKKKKK..
................
"""

FIST = """
................
................
................
................
.....KKKKKKK....
....KLBKLBKBKK..
...KKLBKLBKBKBK.
..KLBKBBBBBBBBK.
..KLBBBBBBBBBBK.
..KBBBBBBBBBBSK.
...KBBBBBBBBBSK.
...KBBBBBBBBSK..
...KBBBBBBBBSK..
...KEEEEEEEEDK..
...KKKKKKKKKKK..
................
"""

IBEAM = """
KKK.KKK
KBBKBBK
KKKBKKK
..KBK..
..KBK..
..KBK..
..KBK..
..KBK..
..KBK..
..KBK..
..KBK..
..KBK..
KKKBKKK
KBBKBBK
KKK.KKK
"""

CROSS = """
......KKK......
......KBK......
......KBK......
......KBK......
......KBK......
......KKK......
KKKKKK...KKKKKK
KBBBBK.E.KBBBBK
KKKKKK...KKKKKK
......KKK......
......KBK......
......KBK......
......KBK......
......KBK......
......KKK......
"""

NOT = """
....KKKKKK....
..KKEEEEEEKK..
.KEEDKKKKEEEK.
.KEDK....KEEK.
KEEK....KEEDEK
KEK....KEEDKEK
KEK...KEEDK.KEK
KEK..KEEDK..KEK
KEK.KEEDK...KEK
KEDKEEDK....KEK
.KEEEDK....KEK.
.KEEEKKKKDEEK..
..KKEEEEEEKK...
....KKKKKK.....
"""

EW = """
....K..........K....
...KK..........KK...
..KBK..........KBK..
.KBBKKKKKKKKKKKKBBK.
KBBBBBBBBBBBBBBBBBBK
.KBSKKKKKKKKKKKKSBK.
..KSK..........KSK..
...KK..........KK...
....K..........K....
"""

DIAG = """
KKKKKKK.........
KBBBBBK.........
KBBBBK..........
KBBBBBK.........
KBBKBBBK........
KBK.KBBBK.......
KK...KBBBK......
......KBBBK.....
.......KBBBK....
........KBBBK...
.........KBBBK.KK
..........KBBBKSK
...........KBBKSK
..........KSSSSSK
.........KSSSSSSK
.........KKKKKKKK
"""

MOVE = """
.......KK.......
......KBBK......
.....KBBBBK.....
....KKKBBKKK....
.......BB.......
...K...BB...K...
..KK...BB...KK..
.KBKKKKBBKKKKBK.
KBBBBBBBBBBBBBBK
.KSKKKKBBKKKKSK.
..KK...BB...KK..
...K...BB...K...
.......BB.......
....KKKBBKKK....
.....KSSSSK.....
......KSSK......
.......KK.......
"""

QMARK = """
.KKKK.
KBBBBK
KBKKBK
KK.KBK
..KBK.
..KBK.
..KKK.
..KBK.
..KKK.
"""

GLASS = [
"""
KKKKKKKK
KSSSSSSK
.KOOOOK.
.KOOOOK.
..KOOK..
...KK...
..K..K..
.K....K.
.K....K.
KSSSSSSK
KKKKKKKK
""", """
KKKKKKKK
KSSSSSSK
.K....K.
.KOOOOK.
..KOOK..
...KO...
..K..K..
.K....K.
.K.OO.K.
KSSSSSSK
KKKKKKKK
""", """
KKKKKKKK
KSSSSSSK
.K....K.
.K....K.
..KOOK..
...KO...
..KO.K..
.K.OO.K.
.KOOOOK.
KSSSSSSK
KKKKKKKK
""", """
KKKKKKKK
KSSSSSSK
.K....K.
.K....K.
..K..K..
...KK...
..KOOK..
.KOOOOK.
.KOOOOK.
KSSSSSSK
KKKKKKKK
"""]


def grid(art):
    rows = [r for r in art.strip("\n").split("\n")]
    w = max(len(r) for r in rows)
    a = np.zeros((len(rows), w, 4), np.uint8)
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in COL:
                h = COL[ch]
                a[y, x] = [int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255]
    return a


def paste(base, art, x, y):
    h, w = art.shape[:2]
    H, W = base.shape[:2]
    for yy in range(h):
        for xx in range(w):
            if art[yy, xx, 3] and 0 <= y + yy < H and 0 <= x + xx < W:
                base[y + yy, x + xx] = art[yy, xx]
    return base


def canvas(n=16):
    return np.zeros((n, n, 4), np.uint8)


def rot90(a):
    return np.ascontiguousarray(np.rot90(a, -1))


def flipx(a):
    return np.ascontiguousarray(a[:, ::-1])


def no_entry(n=15):
    """An ember ring with a bar across it, ink round the outside."""
    yy, xx = np.mgrid[0:n, 0:n] + 0.5
    c = n / 2
    r = np.hypot(xx - c, yy - c)
    bar = (np.abs((xx - c) - (yy - c)) < 1.2) & (r < 5.4)
    ring = (r >= 5.0) & (r < 6.6)
    shape = ring | bar
    grown = shape.copy()
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        grown |= np.roll(np.roll(shape, dy, 0), dx, 1)
    outline = grown & ~shape
    a = np.zeros((n, n, 4), np.uint8)
    a[outline] = [11, 10, 13, 255]
    a[shape] = [199, 88, 46, 255]
    a[shape & ((xx - c) + (yy - c) > 2.5)] = [143, 60, 41, 255]
    return a


def make():
    """name: (frames, hotspot in art pixels, centred?, delay ms)"""
    c = {}
    c["default"] = ([paste(canvas(), grid(ARROW), 0, 0)], (0, 0), False, 0)
    c["pointer"] = ([paste(canvas(), grid(HAND), 0, 0)], (5, 0), False, 0)
    c["grab"] = ([paste(canvas(), grid(GRAB), 0, 0)], (7, 7), True, 0)
    c["grabbing"] = ([paste(canvas(), grid(FIST), 0, 0)], (7, 8), True, 0)
    c["text"] = ([paste(canvas(), grid(IBEAM), 4, 0)], (7, 7), True, 0)
    c["crosshair"] = ([paste(canvas(), grid(CROSS), 0, 0)], (7, 7), True, 0)
    c["not-allowed"] = ([no_entry()], (7, 7), True, 0)
    ew = paste(canvas(20), grid(EW), 0, 5)
    c["ew-resize"] = ([ew], (10, 9), True, 0)
    c["ns-resize"] = ([rot90(ew)], (10, 10), True, 0)
    d = paste(canvas(17), grid(DIAG), 0, 0)
    c["nwse-resize"] = ([d], (8, 8), True, 0)
    c["nesw-resize"] = ([flipx(d)], (8, 8), True, 0)
    c["move"] = ([paste(canvas(17), grid(MOVE), 0, 0)], (8, 8), True, 0)
    c["help"] = ([paste(paste(canvas(), grid(ARROW), 0, 0), grid(QMARK), 10, 7)], (0, 0), False, 0)
    c["wait"] = ([paste(canvas(), grid(g), 4, 2) for g in GLASS], (8, 7), True, 260)
    c["progress"] = ([paste(paste(canvas(), grid(ARROW), 0, 0), grid(g), 8, 5) for g in GLASS], (0, 0), False, 260)
    return c


# Every other name apps ask for, and which drawing it gets.
ALIASES = {
    "default": "left_ptr arrow top_left_arrow context-menu",
    "pointer": "hand1 hand2 pointing_hand hand9d3a1ec4e1a9f3ee9e4e8e4ae6c6e3",
    "grab": "openhand fleur",
    "grabbing": "closedhand dnd-move dnd-none",
    "text": "xterm ibeam vertical-text",
    "crosshair": "cross tcross cell plus",
    "not-allowed": "circle crossed_circle no-drop forbidden dnd-no-drop",
    "ew-resize": "col-resize e-resize w-resize left_side right_side sb_h_double_arrow size_hor h_double_arrow split_h",
    "ns-resize": "row-resize n-resize s-resize top_side bottom_side sb_v_double_arrow size_ver v_double_arrow split_v",
    "nwse-resize": "nw-resize se-resize top_left_corner bottom_right_corner size_fdiag bd_double_arrow",
    "nesw-resize": "ne-resize sw-resize top_right_corner bottom_left_corner size_bdiag fd_double_arrow",
    "move": "all-scroll size_all",
    "help": "question_arrow whats_this left_ptr_help",
    "wait": "watch",
    "progress": "left_ptr_watch half-busy",
}


def frame_at(art, scale, n, hot, centred):
    h, w = art.shape[:2]
    big = np.repeat(np.repeat(art, scale, 0), scale, 1)
    img = np.zeros((n, n, 4), np.uint8)
    ox = (n - w * scale) // 2 if centred else 0
    oy = (n - h * scale) // 2 if centred else 0
    ox, oy = max(0, ox), max(0, oy)
    hh, ww = min(n - oy, big.shape[0]), min(n - ox, big.shape[1])
    img[oy:oy + hh, ox:ox + ww] = big[:hh, :ww]
    hx = min(n - 1, ox + hot[0] * scale + scale // 2)
    hy = min(n - 1, oy + hot[1] * scale + scale // 2)
    if hot == (0, 0) and not centred:
        hx = hy = 0
    return img, hx, hy


def xcursor(frames, hot, centred, delay):
    images = []
    for n, s in SIZES:
        for f in frames:
            img, hx, hy = frame_at(f, s, n, hot, centred)
            argb = (img[..., 3].astype(np.uint32) << 24 | img[..., 0].astype(np.uint32) << 16
                    | img[..., 1].astype(np.uint32) << 8 | img[..., 2].astype(np.uint32))
            images.append((n, n, n, hx, hy, delay, argb.astype("<u4").tobytes()))
    ntoc = len(images)
    out = struct.pack("<4sIII", b"Xcur", 16, 0x10000, ntoc)
    pos = 16 + ntoc * 12
    toc, body = b"", b""
    for nominal, w, h, hx, hy, dl, px in images:
        toc += struct.pack("<III", 0xFFFD0002, nominal, pos + len(body))
        body += struct.pack("<IIIIIIIII", 36, 0xFFFD0002, nominal, 1, w, h, hx, hy, dl) + px
    return out + toc + body


def main():
    c = make()
    if sys.argv[1:] == ["preview"]:
        tiles = []
        for name, (frames, hot, centred, _) in c.items():
            img, hx, hy = frame_at(frames[0], 3, 64, hot, centred)
            bg = np.zeros((72, 144, 4), np.uint8)
            bg[:, :72] = [19, 18, 23, 255]
            bg[:, 72:] = [240, 240, 236, 255]
            for x0 in (4, 76):
                a = img[..., 3:4] / 255
                bg[4:68, x0:x0 + 64] = (img * a + bg[4:68, x0:x0 + 64] * (1 - a)).astype(np.uint8)
                bg[4 + hy, x0 + hx] = [255, 0, 255, 255]
            tiles.append(bg)
        rows = [np.concatenate(tiles[i:i + 4] + [np.zeros_like(tiles[0])] * (4 - len(tiles[i:i + 4])), 1)
                for i in range(0, len(tiles), 4)]
        Image.fromarray(np.concatenate(rows, 0)).save("/tmp/cursors.png")
        return
    d = OUT / "Reaper/cursors"
    d.mkdir(parents=True, exist_ok=True)
    for name, spec in c.items():
        (d / name).write_bytes(xcursor(*spec))
    (OUT / "Reaper/index.theme").write_text(
        "[Icon Theme]\nName=Reaper\nComment=Bone pixel pointers for Reaper OS\nInherits=Adwaita\n")
    (OUT / "aliases").write_text("".join(f"{a} {k}\n" for k, v in ALIASES.items() for a in v.split()))
    print("cursors:", ", ".join(c))


if __name__ == "__main__":
    main()
