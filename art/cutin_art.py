#!/usr/bin/env python3
"""The unlock cut-ins' pixel pieces. Each time the lock screen opens, one short
scene plays, a nod to a kind of game, all drawn here in the OS's own palette
(LockCutIn.qml plays them at 24 held frames a second):

    mid.png          a 5x7 capitals font, 6x8 cells, a drop shadow under each glyph;
                     one row per tone: 0 bone, 1 ink, 2 ember, 3 gold, 4 stone
    big.png          the same letters twice as large (13x17 cells), chamfered, with a
                     lit top and an ink outline; rows 0 bone, 1 ember, 2 gold
    huge.png         the letters four times as large (28x36 cells) for the words that
                     slam in, joined diagonals, a 2px outline and a 3px drop; rows
                     0 bone, 1 ember, 2 gold, 3 ink on rust
    portrait.png     the reaper's hood up close, eyes narrowed, blade behind (148x128)
    eyes.png         his eyes and brows filling a 480x96 band, narrowed then open
    cutline.png      the bone line the screen splits along (480x270)
    padlock.png      the lock as a foe, 64x72 a frame: standing, struck, broken
    padlock-big.png  the same at twice the size for the VS screen
    vs.png           a VS backdrop, rust against slate, split by a jagged bolt
    platform.png     a battle platform, 112x22
    streak.png       a slash streak, 3 frames of 64x48
    sparks.png       a 4-frame spark, 7x7
    band.png         a dark banner with dithered edges, tiled along x (8x56)
    speed.png        horizontal speed streaks in ember and bone, 480x40
    arrow.png        a small blinking dialog arrow, 7x5

    python3 art/cutin_art.py         # sheets into packages/reaper-os-desktop/lock/cutin
    art/preview-cutins.py            # renders every scene frame by frame to look at
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pixkit import CLEAR, C, bayer, ellipse, line, poly, shift, to_rgb  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "packages/reaper-os-desktop/lock/cutin"
W, H = 480, 270

# 5x7 capitals, drawn for this OS.
G5 = {
    "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
    "C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
    "D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
    "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
    "F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
    "G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".####"],
    "H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "I": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "#####"],
    "J": ["..###", "...#.", "...#.", "...#.", "...#.", "#..#.", ".##.."],
    "K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
    "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
    "M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
    "N": ["#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#"],
    "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
    "Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
    "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
    "S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
    "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
    "U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
    "W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "##.##", "#...#"],
    "X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
    "Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
    "Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
    "0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
    "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
    "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
    "3": ["####.", "....#", "....#", ".###.", "....#", "....#", "####."],
    "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
    "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
    "6": [".###.", "#....", "#....", "####.", "#...#", "#...#", ".###."],
    "7": ["#####", "....#", "...#.", "..#..", "..#..", "..#..", "..#.."],
    "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
    "9": [".###.", "#...#", "#...#", ".####", "....#", "....#", ".###."],
    "!": ["..#..", "..#..", "..#..", "..#..", "..#..", ".....", "..#.."],
    "?": [".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."],
    ".": [".....", ".....", ".....", ".....", ".....", ".....", "..#.."],
    ",": [".....", ".....", ".....", ".....", ".....", "..#..", ".#..."],
    ":": [".....", "..#..", ".....", ".....", ".....", "..#..", "....."],
    "'": ["..#..", "..#..", ".....", ".....", ".....", ".....", "....."],
    "-": [".....", ".....", ".....", ".###.", ".....", ".....", "....."],
    "+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "....."],
    " ": ["....."] * 7,
}
CHARS = " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!?.,:'-+"

MID_TONES = [("cr1", "ink0"), ("ink0", "ru1"), ("ru3", "ink0"), ("oc4", "ink0"), ("sl4", "ink0")]
# top, face, underside, outline, drop shadow
BIG_TONES = [("cr2", "cr1", "tp2", "ink0", "ru1"),
             ("ru4", "ru3", "ru2", "ink0", "ru0"),
             ("oc4", "oc3", "oc2", "ink0", "oc0")]


def g5(ch):
    rows = G5.get(ch, G5[" "])
    return np.array([[v == "#" for v in r] for r in rows], bool)


def mid_sheet():
    cw, chh = 6, 8
    sheet = np.full((chh * len(MID_TONES), cw * len(CHARS)), CLEAR, np.uint8)
    for t, (face_c, shadow_c) in enumerate(MID_TONES):
        for i, c in enumerate(CHARS):
            face = np.zeros((chh, cw), bool)
            face[0:7, 0:5] = g5(c)
            cell = np.full((chh, cw), CLEAR, np.uint8)
            cell[shift(face, 1, 1) & ~face] = C(shadow_c)
            cell[face] = C(face_c)
            sheet[t * chh:(t + 1) * chh, i * cw:(i + 1) * cw] = cell
    return sheet


def big_glyph(ch):
    """The 5x7 glyph at twice the size, its outer corners chamfered."""
    g = g5(ch)
    m = np.repeat(np.repeat(g, 2, 0), 2, 1)
    pad = np.pad(g, 1)
    for y in range(7):
        for x in range(5):
            if not g[y, x]:
                continue
            p = pad[y:y + 3, x:x + 3]          # p[1,1] is this pixel
            if not (p[0, 1] or p[2, 1] or p[1, 0] or p[1, 2]):
                continue                        # a lone dot stays a square
            for dy, dx, sy, sx in ((-1, -1, 0, 0), (-1, 1, 0, 1), (1, -1, 1, 0), (1, 1, 1, 1)):
                if not p[1 + dy, 1] and not p[1, 1 + dx] and not p[1 + dy, 1 + dx]:
                    m[2 * y + sy, 2 * x + sx] = False
    return m


def big_sheet():
    cw, chh = 13, 17
    sheet = np.full((chh * len(BIG_TONES), cw * len(CHARS)), CLEAR, np.uint8)
    for t, (top, face_c, under, ink, drop) in enumerate(BIG_TONES):
        for i, c in enumerate(CHARS):
            face = np.zeros((chh, cw), bool)
            face[1:15, 1:11] = big_glyph(c)
            outline = (shift(face, 1, 0) | shift(face, -1, 0) | shift(face, 0, 1) | shift(face, 0, -1)) & ~face
            shadow = shift(face | outline, 1, 1) & ~face & ~outline
            cell = np.full((chh, cw), CLEAR, np.uint8)
            cell[shadow] = C(drop)
            cell[outline] = C(ink)
            yy = np.arange(chh)[:, None] * np.ones((1, cw))
            lower = (yy - 6) / 9 > bayer(chh, cw)
            cell[face] = C(face_c)
            cell[face & lower] = C(under)
            cell[face & ~shift(face, 0, 1)] = C(top)          # the lit top edge
            sheet[t * chh:(t + 1) * chh, i * cw:(i + 1) * cw] = cell
    return sheet


def stamp_text(canvas, text, x, y, tone=0, skew=0):
    """Big text into a canvas; skew lifts each column one pixel per `skew` pixels of
    absolute x, so separate calls stay on one slanted line."""
    sheet = big_sheet()
    cw, chh = 13, 17
    for n, c in enumerate(text):
        i = CHARS.index(c)
        cell = sheet[tone * chh:(tone + 1) * chh, i * cw:(i + 1) * cw]
        for cx in range(cw):
            gx = x + n * (cw - 1) + cx
            lift = gx // skew if skew else 0
            col = cell[:, cx]
            for cy in range(chh):
                if col[cy] != CLEAR:
                    yy = y + cy - lift
                    if 0 <= yy < canvas.shape[0] and 0 <= gx < canvas.shape[1]:
                        canvas[yy, gx] = col[cy]


def portrait():
    """The reaper's hood up close, turned a little left, eyes narrowed, his
    blade behind his head, cut off at the shoulders by the screen's bottom
    edge. 148x128, light from the moon on the left."""
    S = 1.32
    pw, ph = 148, 128
    p = np.full((ph, pw), CLEAR, np.uint8)
    yy, xx = np.mgrid[0:ph, 0:pw]

    def P(pts):
        return poly([(x * S, y * S) for x, y in pts], pw, ph)

    def E(cx, cy, rx, ry):
        return ellipse(cx * S, cy * S, rx * S, ry * S, pw, ph)

    # the blade, a pale crescent behind the hood
    blade = E(70, 54, 50, 46) & ~E(78, 62, 48, 46) & (yy < 40 * S) & (xx > 20 * S)
    p[blade] = C("tp2")
    p[blade & ~shift(blade, 0, 1)] = C("cr2")
    p[blade & ~shift(blade, 0, -1)] = C("tp0")
    p[blade & ~shift(blade, 0, 2) & shift(blade, 0, 1)] = C("cr0")
    # the snath, wood, rising behind
    snath = line([(96 * S, ph), (101 * S, 20 * S)], pw, ph, width=5)
    p[snath] = C("oc1")
    p[snath & ~shift(snath, 1, 0)] = C("oc2")
    p[snath & ~shift(snath, -1, 0)] = C("oc0")
    # the hood: a pointed dome over shoulders
    hood = P([(58, 4), (66, 9), (80, 26), (86, 46), (88, 62), (98, 72), (110, 82), (112, 97),
              (2, 97), (6, 82), (20, 70), (30, 60), (32, 40), (38, 20), (48, 8)])
    shade = np.clip((xx / S - 26) / 70 + (yy / S - 20) / 220, 0, 1)
    v = shade * 3
    base = np.floor(v).astype(int) + ((v % 1) > 0.5 + 0.45 * (bayer(ph, pw) - 0.5) * 2).astype(int)
    cloak = np.array([C("ck3"), C("ck2"), C("ck1"), C("ck0")])[np.clip(base, 0, 3)]
    p[hood] = cloak[hood]
    # folds: dark creases falling from the crown and the shoulders
    for pts in ([(58, 10), (68, 30), (74, 52), (78, 70)], [(46, 14), (40, 30), (36, 44)],
                [(26, 74), (34, 86), (36, 97)], [(84, 66), (88, 82), (86, 97)],
                [(62, 74), (66, 88), (64, 97)]):
        fold = line([(x * S, y * S) for x, y in pts], pw, ph) & hood
        p[fold] = C("ck0")
        p[shift(fold, -1, 0) & hood & ~fold & (xx < 70 * S)] = C("ck3")
    # moonlight on the hood's left rim
    rim = hood & ~shift(hood, 1, 0) & (xx < 60 * S)
    p[rim] = C("tp1")
    p[hood & ~shift(hood, 0, 1) & (xx < 62 * S)] = C("tp0")
    # the opening: dark, deep
    face = (E(48, 48, 15, 19) & (yy > 30 * S)) | P([(34, 46), (62, 46), (58, 72), (40, 74)])
    face &= hood
    p[face] = C("ink0")
    lip = shift(face, 1, 0) & ~face & hood
    p[lip & (xx < 50 * S)] = C("ck3")
    p[shift(face, 0, 1) & ~face & hood] = C("ck0")
    # eyes: narrowed slits, ember with a bright core, the left one lower
    for ex, ey, flip in ((40, 49, 1), (54, 48, -1)):
        x0, y0 = round(ex * S), round(ey * S)
        for i, row in enumerate(["#######..", ".########", "..######.", "....##..."]):
            for j, c in enumerate(row):
                x = x0 + (j if flip > 0 else 8 - j)
                if c == "#":
                    p[y0 + i, x] = C("ru3")
        p[y0 + 1, x0 + 3:x0 + 6] = C("ru4")
        p[y0 - 1, x0 + (1 if flip > 0 else 2):x0 + (7 if flip > 0 else 8)] = C("ink1")
    # a tattered hem, a bone clasp with a rust stone
    clasp = E(48, 84, 4, 4) & ~E(48, 84, 2, 2)
    p[clasp] = C("cr0")
    p[clasp & ~shift(clasp, 0, 1)] = C("cr2")
    cx, cy = round(48 * S), round(84 * S)
    p[cy - 1:cy + 2, cx - 1:cx + 2] = C("ru2")
    p[cy - 1, cx - 1] = C("ru4")
    # an ink outline so it sits on anything, except along the bottom edge
    body = p != CLEAR
    out = (shift(body, 1, 0) | shift(body, -1, 0) | shift(body, 0, 1) | shift(body, 0, -1)) & ~body
    p[out] = C("ink0")
    return p


def band():
    bw, bh = 8, 56
    b = np.full((bh, bw), CLEAR, np.uint8)
    yy = np.arange(bh)[:, None] * np.ones((1, bw))
    d = 1 - np.abs((yy + 0.5) / bh - 0.5) * 2           # 0 at the edges, 1 in the middle
    b[(d * 2.6) ** 1.4 > bayer(bh, bw)] = C("ink0")
    return b


def speed():
    sw, sh = W, 40
    s = np.full((sh, sw), CLEAR, np.uint8)
    rng = np.random.default_rng(7)
    for _ in range(46):
        y = int(rng.integers(0, sh))
        x = int(rng.integers(-60, sw))
        n = int(rng.integers(14, 80))
        c = C("ru2") if rng.random() < 0.6 else C("cr1") if rng.random() < 0.5 else C("ru0")
        s[y, max(0, x):max(0, min(sw, x + n))] = c
        s[y, max(0, x):max(0, min(sw, x + 3))] = C("ru3") if c != C("ru0") else c
    return s


def arrow():
    a = np.full((5, 7), CLEAR, np.uint8)
    for y, row in enumerate(["#######", ".#####.", "..###..", "...#...", "......."]):
        for x, v in enumerate(row):
            if v == "#":
                a[y, x] = C("cr1")
    a[4, 1:6] = C("ink0")
    a[4, 1:6] = CLEAR
    return a


# -- the huge display font: the 5x7 letters at four times the size --------------
HUGE_TONES = [  # top, face, under, inner shine, outline, drop
    ("cr2", "cr1", "tp1", "cr2", "ink0", "ru1"),
    ("ru4", "ru3", "ru1", "ru4", "ink0", "ru0"),
    ("oc4", "oc3", "oc1", "cr1", "ink0", "oc0"),
    ("ink3", "ink1", "ink0", "ink3", "cr1", "ru2"),     # ink letters, bone outline, on red
]
HW, HH = 28, 36          # cell: 20x28 glyph, 2px outline, 3px drop


def huge_glyph(ch, n=4):
    """Four times the 5x7 letter: square blocks, with every diagonal step
    joined into a solid slanted stroke and outer corners clipped."""
    from PIL import Image, ImageDraw
    g = g5(ch)
    m = np.repeat(np.repeat(g, n, 0), n, 1)
    im = Image.fromarray((m * 255).astype(np.uint8))
    dr = ImageDraw.Draw(im)
    for y in range(7):
        for x in range(5):
            if not g[y, x]:
                continue
            for dx in (-1, 1):
                ny, nx = y + 1, x + dx
                if 0 <= nx < 5 and ny < 7 and g[ny, nx] and not g[y, nx] and not g[ny, x]:
                    # a diagonal step: lay a polygon across the joint
                    x0, y0 = x * n, y * n
                    if dx > 0:
                        dr.polygon([(x0 + n - 1, y0), (x0 + n * 2 - 1, y0 + n), (x0 + n, y0 + n * 2 - 1), (x0, y0 + n - 1)], fill=255)
                    else:
                        dr.polygon([(x0, y0), (x0 + n - 1, y0 + n - 1), (x0 - 1, y0 + n * 2 - 1), (x0 - n, y0 + n)], fill=255)
    m = np.asarray(im) > 0
    pad = np.pad(g, 1)
    cut = n // 2
    tri = np.array([[i + j < cut for j in range(n)] for i in range(n)], bool)
    for y in range(7):
        for x in range(5):
            if not g[y, x]:
                continue
            p = pad[y:y + 3, x:x + 3]
            for dy, dx in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
                if not p[1 + dy, 1] and not p[1, 1 + dx] and not p[1 + dy, 1 + dx]:
                    t = tri
                    if dy > 0:
                        t = t[::-1, :]
                    if dx > 0:
                        t = t[:, ::-1]
                    blk = m[y * n:(y + 1) * n, x * n:(x + 1) * n]
                    blk[t] = False
    return m


def grow(mask, r=1):
    out = mask.copy()
    for _ in range(r):
        out = out | shift(out, 1, 0) | shift(out, -1, 0) | shift(out, 0, 1) | shift(out, 0, -1)
    return out


def huge_sheet():
    sheet = np.full((HH * len(HUGE_TONES), HW * len(CHARS)), CLEAR, np.uint8)
    yy = np.arange(HH)[:, None] * np.ones((1, HW))
    for t, (top, face_c, under, shine, ink, drop) in enumerate(HUGE_TONES):
        for i, c in enumerate(CHARS):
            face = np.zeros((HH, HW), bool)
            face[2:30, 2:22] = huge_glyph(c)
            out = grow(face, 2) & ~face
            shadow = shift(face | out, 3, 3) & ~face & ~out
            cell = np.full((HH, HW), CLEAR, np.uint8)
            cell[shadow] = C(drop)
            cell[out] = C(ink)
            lower = ((yy - 12) / 18) > bayer(HH, HW)
            cell[face] = C(face_c)
            cell[face & lower] = C(under)
            edge_top = face & ~shift(face, 0, 1)
            cell[edge_top | (shift(edge_top, 0, 1) & face)] = C(top)
            # a one-pixel shine just under the lit top, on the outer left only
            outer_left = face & ~shift(face, 1, 0) & ~shift(face, 2, 0) & ~shift(face, 3, 0) & ~shift(face, 4, 0)
            cell[outer_left & (yy < 14) & (yy > 4)] = C(shine)
            # the bottom edge sinks into the dark
            cell[face & ~shift(face, 0, -1)] = C(under)
            sheet[t * HH:(t + 1) * HH, i * HW:(i + 1) * HW] = cell
    return sheet


def eyes():
    """His eyes up close across a strip of the screen, as in a cut-in: the
    hood's rim above, the dark inside, two ember eyes. Two frames stacked:
    0 narrowed, 1 open and fierce. 480x96 each."""
    ew, eh = W, 96
    S, cy = 1.45, 52
    frames = []
    yy, xx = np.mgrid[0:eh, 0:ew]
    for f in range(2):
        e = np.full((eh, ew), C("ink0"), np.uint8)
        # the rim of the hood, a curve of cloak across the top
        rim_y = 10 + ((xx - 240) / 240) ** 2 * 16
        rim = yy < rim_y
        e[rim] = C("ck1")
        e[rim & (yy >= rim_y - 2)] = C("ck3")
        e[rim & (yy < rim_y - 6)] = C("ck0")
        # dark inside, a little lighter toward the bottom, dithered
        e[~rim & (((yy - 44) / 52) > bayer(eh, ew)) & ((xx + yy) % 2 == 0)] = C("ink1")
        for cx, flip in ((158, 1), (322, -1)):
            if f == 0:
                pts = [(-46, 2), (-10, -6), (40, -2), (46, 3), (10, 5), (-30, 6)]
            else:
                pts = [(-48, -2), (-16, -14), (30, -12), (48, 4), (14, 12), (-28, 9)]
            pts = [(x * S, y * S) for x, y in pts]
            P = [(cx + flip * x, cy + y) for x, y in pts]
            eye = poly(P, ew, eh)
            e[grow(eye, 2) & ~eye] = C("ru0")
            e[eye] = C("ru2")
            inner = poly([(cx + flip * x * 0.7, cy + y * 0.6 + 1) for x, y in pts], ew, eh)
            e[inner] = C("ru3")
            core = poly([(cx + flip * x * 0.32, cy + y * 0.3 + 1) for x, y in pts], ew, eh)
            e[core] = C("ru4")
            # the pupil: a hard vertical slit
            px = cx + flip * (6 if f else 2)
            e[(xx >= px - 1) & (xx <= px + 1) & eye & (np.abs(yy - cy) < (13 if f else 4))] = C("ink0")
            # a single glint
            gx, gy = cx - flip * 20, cy - (9 if f else 1)
            e[gy, gx] = C("cr2")
            e[gy, gx + 1] = C("cr1")
            # the brow of the hood cuts down over the eye
            brow = poly([(cx + flip * x, y) for x, y in ((-90, 20), (84, 12 if f else 26), (90, 40 if f == 0 else 32), (-90, 44 if f == 0 else 34))], ew, eh)
            e[brow & ~rim & (yy < cy - (17 if f else 5))] = C("ink0")
        frames.append(e)
    return np.vstack(frames)


def cutline():
    """The first strike: a thin bone line across the screen, falling left to
    right, with a rust edge under it. 480x270, revealed from the left."""
    c = np.full((H, W), CLEAR, np.uint8)
    yy, xx = np.mgrid[0:H, 0:W]
    yline = 40 + xx * (190 / W)
    d = yy - yline
    c[(d >= 0) & (d < 2)] = C("cr2")
    c[(d >= 2) & (d < 3)] = C("ru3")
    c[(d >= -1) & (d < 0)] = C("cr0")
    return c


def padlock(S=1):
    """The lock as an opponent: a stone padlock with a keyhole face and angry
    rust eyes. Three frames side by side: 0 standing, 1 hit (bone), 2 broken.
    S=1 is 64x72 a frame; S=2 draws it again at twice the size, natively."""
    lw, lh = 64 * S, 72 * S
    frames = []
    yy, xx = np.mgrid[0:lh, 0:lw]

    def P(pts):
        return poly([(x * S, y * S) for x, y in pts], lw, lh)

    def E(cx, cy, rx, ry):
        return ellipse(cx * S, cy * S, rx * S, ry * S, lw, lh)

    for f in range(3):
        l = np.full((lh, lw), CLEAR, np.uint8)
        body = P([(8, 30), (56, 30), (60, 34), (60, 66), (56, 70), (8, 70), (4, 66), (4, 34)])
        shackle = (E(32, 30, 20, 24) & ~E(32, 30, 13, 17)) & (yy < 32 * S)
        if f == 2:
            # the shackle snapped open and tilted away, the body split
            shackle = shift(shackle & (xx < 32 * S), -3 * S, -6 * S) | shift(shackle & (xx >= 32 * S), 6 * S, -12 * S)
            body &= ~P([(30, 30), (38, 30), (34, 46), (40, 58), (30, 70), (28, 70), (34, 56), (28, 44)])
        l[shackle] = C("sl3") if f != 1 else C("cr1")
        l[shackle & ~shift(shackle, 1, 0)] = C("sl5") if f != 1 else C("cr2")
        l[shackle & ~shift(shackle, -1, 0)] = C("sl1")
        shade = np.clip((xx / S - 4) / 56 + (yy / S - 30) / 120, 0, 1)
        jit = (bayer(lh, lw) - 0.5) * 0.3
        stone = np.where(shade + jit < 0.35, C("sl2"), np.where(shade + jit < 0.7, C("sl1"), C("sl0")))
        if f == 1:
            stone = np.where(shade < 0.5, C("cr2"), C("cr0"))
        l[body] = stone[body]
        l[body & ~shift(body, 0, 1)] = C("sl4") if f != 1 else C("cr2")
        if S > 1:
            l[body & ~shift(body, 0, 2) & shift(body, 0, 1)] = C("sl3") if f != 1 else C("cr1")
        if f != 1:
            for pts in ([(10, 40), (16, 44), (14, 52)], [(54, 60), (48, 62), (46, 68)], [(40, 34), (44, 38)]):
                k = line([(x * S, y * S) for x, y in pts], lw, lh) & body
                l[k] = C("ink2")
                l[shift(k, 1, 0) & body & ~k] = C("sl3") if f != 1 else l[shift(k, 1, 0) & body & ~k]
        # the face: angry slanted eyes over a keyhole mouth
        for ex, flip in ((22, 1), (42, -1)):
            eye = P([(ex - 5 * flip, 42), (ex + 4 * flip, 45), (ex + 4 * flip, 47), (ex - 4 * flip, 46)])
            l[eye] = C("ru3") if f != 2 else C("ink1")
            if S > 1 and f != 2:
                l[eye & ~shift(eye, 0, 1)] = C("ru4")
            brow = P([(ex - 6 * flip, 39), (ex + 5 * flip, 43), (ex + 5 * flip, 44), (ex - 6 * flip, 40)])
            l[brow & body] = C("ink1")
        hole = E(32, 55, 3.5, 3.5) | P([(30, 56), (34, 56), (36, 65), (28, 65)])
        l[hole & body] = C("ink0")
        b = l != CLEAR
        l[grow(b, S) & ~b] = C("ink0")
        frames.append(l)
    return np.hstack(frames)


def vs():
    """The VS screen: rust on his side, slate on the lock's, split by a jagged
    bolt, with streaks running toward the middle. 480x270."""
    v = np.full((H, W), C("ink0"), np.uint8)
    yy, xx = np.mgrid[0:H, 0:W]
    # the dividing bolt: a zigzag line down the middle
    zig = 240 + ((yy // 18) % 2 * 2 - 1) * ((yy % 18) - 9) * 1.4 + (yy - 135) * 0.25
    left = xx < zig
    v[left] = C("ru0")
    v[left & (((zig - xx) / 240) > bayer(H, W) + 0.15) & ((xx + yy) % 2 == 0)] = C("ru1")
    v[~left] = C("sl0")
    v[~left & (((xx - zig) / 240) > bayer(H, W) + 0.15) & ((xx + yy) % 2 == 0)] = C("ink2")
    # streaks toward the middle
    rng = np.random.default_rng(3)
    for _ in range(40):
        y = int(rng.integers(0, H))
        n = int(rng.integers(30, 120))
        if rng.random() < 0.5:
            x = int(rng.integers(0, 200))
            v[y, x:x + n] = C("ru2")
        else:
            x = int(rng.integers(280, W))
            v[y, max(0, x - n):x] = C("sl2")
    edge = (np.abs(xx - zig) < 2)
    v[edge] = C("cr1")
    v[np.abs(xx - zig) < 0.6] = C("cr2")
    return v


def platform():
    """An RPG battle stand: a flat dithered oval of stone, 112x22."""
    pw, ph = 112, 22
    p = np.full((ph, pw), CLEAR, np.uint8)
    o = ellipse(56, 11, 55, 10, pw, ph)
    i = ellipse(56, 10, 46, 7, pw, ph)
    p[o] = C("sl0")
    p[o & ~shift(o, 0, -1)] = C("ink2")
    p[i] = C("sl1")
    p[i & (bayer(ph, pw) > 0.5)] = C("sl0")
    p[o & ~shift(o, 0, 1)] = C("sl2")
    return p


def streak():
    """A slash across a target: a bone crescent with a rust trail, 3 frames of
    64x48: drawing, full, fading."""
    sw, sh = 64, 48
    out = []
    yy, xx = np.mgrid[0:sh, 0:sw]
    for f in range(3):
        st = np.full((sh, sw), CLEAR, np.uint8)
        outer = ellipse(20, 52, 52, 48, sw, sh)
        inner = ellipse(26, 58, 50, 48, sw, sh)
        arc = outer & ~inner
        reach = [0.55, 1.0, 1.0][f]
        arc &= xx < sw * reach
        if f == 2:
            arc &= (bayer(sh, sw) > 0.5)
        st[arc] = C("cr2") if f < 2 else C("ru3")
        trail = shift(arc, -2, 2) & ~arc
        st[trail] = C("ru3") if f < 2 else C("ru1")
        st[shift(trail, -2, 2) & ~arc & ~trail] = C("ru1") if f < 2 else CLEAR
        out.append(st)
    return np.hstack(out)


def sparks():
    """Ember sparks, 4 frames of 7x7: a star that flares and dies."""
    shapes = [
        ["...#...", "...#...", "..###..", "#######", "..###..", "...#...", "...#..."],
        ["...#...", "..#.#..", ".#.#.#.", "#.###.#", ".#.#.#.", "..#.#..", "...#..."],
        [".......", "...#...", "..#.#..", ".#...#.", "..#.#..", "...#...", "......."],
        [".......", ".......", "...#...", "..#.#..", "...#...", ".......", "......."],
    ]
    cols = ["cr2", "ru4", "ru3", "ru1"]
    sp = np.full((7, 28), CLEAR, np.uint8)
    for f, rows in enumerate(shapes):
        for y, r in enumerate(rows):
            for x, v in enumerate(r):
                if v == "#":
                    sp[y, f * 7 + x] = C(cols[f])
        if f == 0:
            sp[3, f * 7 + 3] = C("cr2")
    return sp


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    pieces = {"mid": mid_sheet(), "big": big_sheet(), "portrait": portrait(),
              "band": band(), "speed": speed(), "arrow": arrow(), "huge": huge_sheet(),
              "eyes": eyes(), "cutline": cutline(), "padlock": padlock(), "padlock-big": padlock(2),
              "sparks": sparks(), "vs": vs(), "platform": platform(), "streak": streak()}
    for name, im in pieces.items():
        to_rgb(im, alpha=True).save(OUT / f"{name}.png", optimize=True)
    (OUT / "cutin.json").write_text(json.dumps({
        "chars": CHARS, "mid": [6, 8], "big": [13, 17],
        "mid_tones": ["bone", "ink", "ember", "gold", "stone"], "big_tones": ["bone", "ember", "gold"],
        "scenes": ["slash", "stage", "banner", "fight", "battle"],
    }, indent=1) + "\n")
    print("cut-in art")


if __name__ == "__main__":
    main()
