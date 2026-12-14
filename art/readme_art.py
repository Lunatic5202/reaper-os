#!/usr/bin/env python3
"""The README's animated pictures: docs/banner.gif (the hill at night with the
title) and docs/moods.gif (the reaper's moods).

    python3 art/readme_art.py moods
    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/readme_art.py banner   # needs PySide6

The banner renders Scene.qml through art/preview-scene.py, one tick at a time."""
import json, os, subprocess, sys, tempfile
from pathlib import Path
from PIL import Image
import numpy as np

root = Path(__file__).resolve().parent.parent
pkg = root / "packages/reaper-os-desktop"
CH = " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:'-?!/"


def gif(frames, path, colors):
    pal = frames[0].quantize(colors=colors)
    q = [f.quantize(palette=pal, dither=Image.Dither.NONE) for f in frames]
    q[0].save(path, save_all=True, append_images=q[1:], duration=83, loop=0, optimize=True)
    print(f"{path.name}: {path.stat().st_size // 1024} KB")


def moods():
    info = json.loads((pkg / "companion/reaper.json").read_text())
    names = ["idle", "curious", "working", "listening", "excited", "concerned", "alert", "sleeping", "rain", "snow"]
    sheets = {m: Image.open(pkg / f"companion/reaper-{m}.png").convert("RGBA") for m in names}
    cw, ch = info["cell"]
    k = 3
    frames = []
    for t in range(96):                      # 8 s at 12 fps
        im = Image.new("RGBA", (len(names) * cw * k, ch * k), (19, 18, 23, 255))
        for i, m in enumerate(names):
            a = info["moods"][m]
            f = int(t / 12 * a["fps"]) % a["frames"]
            cell = sheets[m].crop((f * cw, 0, f * cw + cw, ch)).resize((cw * k, ch * k), Image.NEAREST)
            im.alpha_composite(cell, (i * cw * k, 0))
        frames.append(im.convert("RGB"))
    gif(frames, root / "docs/moods.gif", 64)


def text(s, row, k):
    font = Image.open(pkg / "lock/font.png").convert("RGBA")
    im = Image.new("RGBA", (len(s) * 4 * k, 6 * k))
    for i, c in enumerate(s):
        a = CH.index(c)
        im.alpha_composite(font.crop((a * 4, row * 6, a * 4 + 4, row * 6 + 6)).resize((4 * k, 6 * k), Image.NEAREST), (i * 4 * k, 0))
    return im


def inked(im):
    px = np.array(im)
    px[..., :3] = (11, 10, 13)
    return Image.fromarray(px)


def banner():
    title, sub = text("REAPER OS", 0, 8), text("A REAPER WHO LIVES ON YOUR HILL", 3, 3)
    env = dict(os.environ, SNOW="1", LANTERN="1", KEEPSAKES="5 6 3")
    frames = []
    with tempfile.TemporaryDirectory() as tmp:
        for t in range(48):
            subprocess.run([sys.executable, str(root / "art/preview-scene.py"), tmp, "960", "540", "0", str(t), "idle", "scene"],
                           env=env, check=True, capture_output=True)
            im = Image.open(Path(tmp) / "scene.png").convert("RGBA").crop((0, 40, 960, 440))
            x, y = (960 - title.width) // 2, 40
            im.alpha_composite(inked(title), (x, y + 8))
            im.alpha_composite(title, (x, y))
            sx = (960 - sub.width) // 2
            im.alpha_composite(inked(sub), (sx, y + title.height + 22))
            im.alpha_composite(sub, (sx, y + title.height + 19))
            frames.append(im.convert("RGB"))
    gif(frames, root / "docs/banner.gif", 128)


if __name__ == "__main__":
    (root / "docs").mkdir(exist_ok=True)
    {"moods": moods, "banner": banner}[sys.argv[1] if len(sys.argv) > 1 else "moods"]()
