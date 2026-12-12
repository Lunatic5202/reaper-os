#!/usr/bin/env python3
"""The installers' banner: the reaper's hooded head under his blade, in truecolor half-blocks,
one terminal cell for two art pixels, read by reaper-install and
install-rice.sh when the terminal can show 24-bit colour.

    python3 art/installer_art.py
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pixkit import CLEAR, PALETTE, text_mask, C  # noqa: E402
import os_art  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "profile/airootfs/usr/local/share/reaper-os/install/banner.ans"


def crop(c):
    ys, xs = np.nonzero(c != CLEAR)
    return c[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def halfblocks(c, indent=2):
    if c.shape[0] % 2:
        c = np.vstack([c, np.full((1, c.shape[1]), CLEAR, np.uint8)])
    lines = []
    for y in range(0, c.shape[0], 2):
        out = [" " * indent]
        for x in range(c.shape[1]):
            top, bot = c[y, x], c[y + 1, x]
            if top == CLEAR and bot == CLEAR:
                out.append("\x1b[0m ")
            elif bot == CLEAR:
                r, g, b = PALETTE[top]
                out.append(f"\x1b[0m\x1b[38;2;{r};{g};{b}m▀")
            elif top == CLEAR:
                r, g, b = PALETTE[bot]
                out.append(f"\x1b[0m\x1b[38;2;{r};{g};{b}m▄")
            else:
                r, g, b = PALETTE[top]
                r2, g2, b2 = PALETTE[bot]
                out.append(f"\x1b[38;2;{r};{g};{b};48;2;{r2};{g2};{b2}m▀")
        out.append("\x1b[0m")
        lines.append("".join(out).rstrip())
    return lines


def main():
    reaper = crop(os_art.icon(32, raw=True))
    title = text_mask("REAPER OS", 1)
    t = np.full(title.shape, CLEAR, np.uint8)
    t[title] = C("cr1")
    gap = 4
    h = max(reaper.shape[0], t.shape[0])
    canvas = np.full((h, reaper.shape[1] + gap + t.shape[1]), CLEAR, np.uint8)
    canvas[h - reaper.shape[0]:, :reaper.shape[1]] = reaper
    ty = (h - t.shape[0]) // 2
    canvas[ty:ty + t.shape[0], reaper.shape[1] + gap:] = t
    OUT.write_text("\n".join(halfblocks(canvas)) + "\n")
    from pixkit import to_rgb, up
    up(to_rgb(np.where(canvas == CLEAR, C("ink1"), canvas)), 6).save("/tmp/banner.png")
    print(OUT.relative_to(ROOT), canvas.shape)


if __name__ == "__main__":
    main()
