#!/usr/bin/env python3
"""The unlock cut-ins' pixel pieces. Each time the lock screen opens, one short
scene plays, a nod to a kind of game, all drawn here in the OS's own palette
(LockCutIn.qml plays them):

    mid.png       a 5x7 capitals font, 6x8 cells, a drop shadow under each glyph;
                  one row per tone: 0 bone, 1 ink, 2 ember, 3 gold, 4 stone
    big.png       the same letters drawn twice as large (13x17 cells), with
                  chamfered corners, a lit top, a dithered underside and an ink
                  outline; one row per tone: 0 bone, 1 ember, 2 gold
    slash.png     a JRPG cut-in: a black band torn across the screen with rust
                  edges and a dithered stipple, WELCOME BACK skewed along it (480x270)
    portrait.png  the reaper's hood up close, eyes narrowed, blade behind (148x128)
    band.png      a dark banner with dithered top and bottom edges, tiled along x (8x56)
    speed.png     horizontal speed streaks in ember and bone, 480x40
    arrow.png     a small blinking dialog arrow, 7x5

    python3 art/cutin_art.py             # sheets into packages/reaper-os-desktop/lock/cutin
    python3 art/cutin_art.py preview     # /tmp/cutin-preview.png at 3x
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pixkit import CLEAR, C, bayer, ellipse, line, poly, shift, to_rgb, up  # noqa: E402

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


def slash():
    """A black band torn across the screen, rising left to right, its edges in
    rust, a stipple of dithered rust along it and the words skewed with it."""
    s = np.full((H, W), CLEAR, np.uint8)
    yy, xx = np.mgrid[0:H, 0:W]
    slope = 1 / 6
    top = 150 - xx * slope
    bot = 214 - xx * slope
    band = (yy >= top) & (yy < bot)
    # torn ends: the band's edge jitters in short steps
    jag = ((xx // 7) * 37 % 5 - 2)
    band &= (yy >= top + jag * (xx % 3 == 0)) & (yy < bot + jag * (xx % 4 == 0))
    s[band] = C("ink0")
    # a halftone-like stipple of rust, denser toward the lower edge
    depth = np.clip((yy - top) / (bot - top), 0, 1)
    stip = band & (((depth - 0.55) * 2.2) > bayer(H, W)) & ((xx + yy) % 2 == 0)
    s[stip] = C("ru0")
    edge_t = (yy >= top - 3) & (yy < top) & ~band
    edge_b = (yy >= bot) & (yy < bot + 4) & ~band
    s[edge_t] = C("ru2")
    s[edge_b] = C("ru1")
    s[(yy >= top - 3) & (yy < top - 2)] = C("ru3")
    # a thin second cut crossing above it
    thin = (np.abs(yy - (120 - xx * slope * 1.6)) < 1.0) & (xx > 210)
    s[thin] = C("cr1")
    # the words, skewed along the band
    stamp_text(s, "WELCOME", 40, 172, tone=0, skew=6)
    stamp_text(s, "BACK", 40 + 8 * 12, 172, tone=1, skew=6)
    return s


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


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    pieces = {"mid": mid_sheet(), "big": big_sheet(), "slash": slash(), "portrait": portrait(),
              "band": band(), "speed": speed(), "arrow": arrow()}
    for name, im in pieces.items():
        to_rgb(im, alpha=True).save(OUT / f"{name}.png", optimize=True)
    (OUT / "cutin.json").write_text(json.dumps({
        "chars": CHARS, "mid": [6, 8], "big": [13, 17],
        "mid_tones": ["bone", "ink", "ember", "gold", "stone"], "big_tones": ["bone", "ember", "gold"],
        "scenes": ["slash", "stage", "banner", "fight", "dialog"],
    }, indent=1) + "\n")
    if "preview" in sys.argv:
        from PIL import Image
        sheet = Image.new("RGBA", (W * 3, (H + 120) * 3), (40, 40, 46, 255))
        bg = Image.new("RGBA", (W, H), (60, 66, 80, 255))
        bg.alpha_composite(to_rgb(pieces["slash"], alpha=True))
        bg.alpha_composite(to_rgb(pieces["portrait"], alpha=True), (W - 148 - 16, H - 128))
        sheet.paste(up(bg, 3), (0, 0))
        sheet.alpha_composite(up(to_rgb(pieces["big"], alpha=True), 1).resize((pieces["big"].shape[1] * 2, pieces["big"].shape[0] * 2), 0), (0, H * 3 + 10))
        sheet.alpha_composite(up(to_rgb(pieces["mid"], alpha=True), 1).resize((pieces["mid"].shape[1] * 3, pieces["mid"].shape[0] * 3), 0), (0, H * 3 + 130))
        sheet.save("/tmp/cutin-preview.png")
        print("/tmp/cutin-preview.png")
    print("cut-in art")


if __name__ == "__main__":
    main()
