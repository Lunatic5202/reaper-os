#!/usr/bin/env python3
"""The reaper as a terminal logo: the 32 px app icon drawn with half blocks
in 24-bit colour, two art pixels to a character cell. fastfetch shows it
(packages/reaper-os-desktop/fastfetch/logo.txt).

    python3 art/term_logo.py
"""
from pathlib import Path

from PIL import Image

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
ESC = "\x1b"


def logo(src: Path) -> list[str]:
    im = Image.open(src).convert("RGBA")
    box = im.getbbox()
    im = im.crop(box)
    w, h = im.size
    if h % 2:
        pad = Image.new("RGBA", (w, h + 1))
        pad.paste(im, (0, 0))
        im, h = pad, h + 1
    px = im.load()
    lines = []
    for y in range(0, h, 2):
        out = []
        for x in range(w):
            a, b = px[x, y], px[x, y + 1]
            ta, tb = a[3] > 127, b[3] > 127
            if not ta and not tb:
                out.append(f"{ESC}[0m ")
            elif ta and not tb:
                out.append(f"{ESC}[0m{ESC}[38;2;{a[0]};{a[1]};{a[2]}m▀")
            elif tb and not ta:
                out.append(f"{ESC}[0m{ESC}[38;2;{b[0]};{b[1]};{b[2]}m▄")
            else:
                out.append(f"{ESC}[38;2;{a[0]};{a[1]};{a[2]};48;2;{b[0]};{b[1]};{b[2]}m▀")
        lines.append("".join(out) + f"{ESC}[0m")
    return lines, w, h // 2


if __name__ == "__main__":
    lines, w, h = logo(pkg / "icons/reaper-os-32.png")
    dest = pkg / "fastfetch/logo.txt"
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"terminal logo: {w} x {h} cells")
