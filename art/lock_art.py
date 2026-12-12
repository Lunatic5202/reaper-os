#!/usr/bin/env python3
"""The animated lock screen's pixel pieces (the lock itself is Quickshell,
LockView.qml, over the living graveyard):

    clock.png    digits 0-9 and a colon, 9x13 glyphs in 11x15 cells, bone with a rust shadow
    font.png     a 3x5 capitals font, 4x6 cells, one row per tone:
                 0 bone, 1 stone grey, 2 rust (a wrong password), 3 ochre
    entry.png    the notched password frame, 104x15
    bullet.png   a rust diamond for each typed character, 5x5
    shade.png    an ordered-dither fade from ink0 to clear, 8x48, tiled along x

    python3 art/lock_art.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pixkit import CLEAR, FONT, C, bayer, shift, to_rgb  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "packages/reaper-os-desktop/lock"

# Clock digits, 9 wide and 13 tall: two-pixel strokes with small notched
# serifs, so they read as carved rather than typed.
DIGITS = {
    "0": [".#######.", "##.....##", "##.....##", "##.....##", "##.....##", "##.....##", "##.....##",
          "##.....##", "##.....##", "##.....##", "##.....##", "##.....##", ".#######."],
    "1": ["...##....", "..###....", ".####....", "...##....", "...##....", "...##....", "...##....",
          "...##....", "...##....", "...##....", "...##....", "...##....", ".######.."],
    "2": [".#######.", "##.....##", ".......##", ".......##", ".......##", "......##.", ".#####...",
          "##.......", "##.......", "##.......", "##.......", "##.......", "#########"],
    "3": [".#######.", "##.....##", ".......##", ".......##", ".......##", ".......##", "..######.",
          ".......##", ".......##", ".......##", ".......##", "##.....##", ".#######."],
    "4": ["##.....##", "##.....##", "##.....##", "##.....##", "##.....##", "##.....##", ".########",
          ".......##", ".......##", ".......##", ".......##", ".......##", "......###"],
    "5": ["#########", "##.......", "##.......", "##.......", "##.......", "##.......", "########.",
          ".......##", ".......##", ".......##", ".......##", "##.....##", ".#######."],
    "6": [".#######.", "##.....##", "##.......", "##.......", "##.......", "##.......", "########.",
          "##.....##", "##.....##", "##.....##", "##.....##", "##.....##", ".#######."],
    "7": ["#########", ".......##", ".......##", "......##.", "......##.", ".....##..", ".....##..",
          "....##...", "....##...", "...##....", "...##....", "...##....", "..###...."],
    "8": [".#######.", "##.....##", "##.....##", "##.....##", "##.....##", "##.....##", ".#######.",
          "##.....##", "##.....##", "##.....##", "##.....##", "##.....##", ".#######."],
    "9": [".#######.", "##.....##", "##.....##", "##.....##", "##.....##", "##.....##", ".########",
          ".......##", ".......##", ".......##", ".......##", "##.....##", ".#######."],
    ":": [".........", ".........", ".........", "...##....", "...##....", ".........", ".........",
          ".........", ".........", "...##....", "...##....", ".........", "........."],
}
CLOCK_CHARS = "0123456789:"

MORE = {
    "J": ["001", "001", "001", "101", "010"], "Q": ["010", "101", "101", "110", "011"],
    "V": ["101", "101", "101", "101", "010"], "X": ["101", "101", "010", "101", "101"],
    "Z": ["111", "001", "010", "100", "111"],
    "0": ["111", "101", "101", "101", "111"], "1": ["010", "110", "010", "010", "111"],
    "2": ["110", "001", "010", "100", "111"], "3": ["110", "001", "010", "001", "110"],
    "4": ["101", "101", "111", "001", "001"], "5": ["111", "100", "110", "001", "110"],
    "6": ["011", "100", "110", "101", "010"], "7": ["111", "001", "010", "010", "010"],
    "8": ["010", "101", "010", "101", "010"], "9": ["010", "101", "011", "001", "110"],
    ".": ["000", "000", "000", "000", "010"], ",": ["000", "000", "000", "010", "100"],
    ":": ["000", "010", "000", "010", "000"], "'": ["010", "010", "000", "000", "000"],
    "-": ["000", "000", "111", "000", "000"], "?": ["110", "001", "010", "000", "010"],
    "!": ["010", "010", "010", "000", "010"], "/": ["001", "001", "010", "100", "100"],
}
FONT_CHARS = " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:'-?!/"
TONES = [("cr1", "ink0"), ("sl4", "ink0"), ("ru3", "ink0"), ("oc3", "ink0")]


def glyph3(ch):
    rows = MORE.get(ch) or FONT.get(ch) or FONT[" "]
    g = np.zeros((5, 3), bool)
    for y, row in enumerate(rows):
        for x, v in enumerate(row.ljust(3, "0")[:3]):
            g[y, x] = v == "1"
    return g


def clock():
    cw, ch = 11, 15
    sheet = np.full((ch, cw * len(CLOCK_CHARS)), CLEAR, np.uint8)
    for i, c in enumerate(CLOCK_CHARS):
        m = np.array([[v == "#" for v in row] for row in DIGITS[c]], bool)
        cell = np.full((ch, cw), CLEAR, np.uint8)
        face = np.zeros((ch, cw), bool)
        face[0:13, 0:9] = m
        drop = shift(face, 1, 1) & ~face
        cell[drop] = C("ru1")
        cell[face] = C("cr1")
        cell[face & ~shift(face, 0, 1)] = C("cr2")       # the lit top edge
        cell[face & ~shift(face, 0, -1) & shift(face, 0, 1)] = C("tp2")   # the underside
        sheet[:, i * cw:(i + 1) * cw] = cell
    to_rgb(sheet, alpha=True).save(OUT / "clock.png", optimize=True)


def font():
    cw, ch = 4, 6
    sheet = np.full((ch * len(TONES), cw * len(FONT_CHARS)), CLEAR, np.uint8)
    for t, (face_c, shadow_c) in enumerate(TONES):
        for i, c in enumerate(FONT_CHARS):
            face = np.zeros((ch, cw), bool)
            face[0:5, 0:3] = glyph3(c)
            cell = np.full((ch, cw), CLEAR, np.uint8)
            cell[shift(face, 1, 0) & ~face] = C(shadow_c)
            cell[face] = C(face_c)
            sheet[t * ch:(t + 1) * ch, i * cw:(i + 1) * cw] = cell
    to_rgb(sheet, alpha=True).save(OUT / "font.png", optimize=True)


def entry():
    w, h = 104, 15
    e = np.full((h, w), C("ink1"), np.uint8)
    e[0, :] = e[-1, :] = C("sl0")
    e[:, 0] = e[:, -1] = C("sl0")
    e[1, 1:-1] = C("ink0")                                # inner shadow under the top edge
    e[0, 1:20] = C("sl2")                                 # moonlight on the top left
    for (y, x) in ((0, 0), (0, w - 1), (h - 1, 0), (h - 1, w - 1)):
        e[y, x] = CLEAR                                   # notched corners
    e[1, 1] = e[1, w - 2] = e[h - 2, 1] = e[h - 2, w - 2] = C("sl0")
    e[h - 1, 40:64] = C("ru1")                            # a warm seam under it
    to_rgb(e, alpha=True).save(OUT / "entry.png", optimize=True)
    b = np.full((5, 5), CLEAR, np.uint8)
    for y, row in enumerate(["..a..", ".abc.", "abbbc", ".bcc.", "..c.."]):
        for x, v in enumerate(row):
            if v != ".":
                b[y, x] = C({"a": "ru4", "b": "ru3", "c": "ru1"}[v])
    to_rgb(b, alpha=True).save(OUT / "bullet.png", optimize=True)


def shade():
    w, h = 8, 48
    yy = np.arange(h)[:, None] * np.ones((1, w))
    dark = (yy + 0.5) / h                                  # clear at the top, solid at the bottom
    s = np.where(dark ** 1.3 > bayer(h, w), C("ink0"), CLEAR).astype(np.uint8)
    to_rgb(s, alpha=True).save(OUT / "shade.png", optimize=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    clock()
    font()
    entry()
    shade()
    (OUT / "lock.json").write_text(json.dumps({
        "clock": {"chars": CLOCK_CHARS, "cell": [11, 15]},
        "font": {"chars": FONT_CHARS, "cell": [4, 6], "tones": ["bone", "stone", "rust", "ochre"]},
    }, indent=1) + "\n")
    print("lock art")


if __name__ == "__main__":
    main()
