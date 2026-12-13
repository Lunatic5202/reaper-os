"""Turn the boot test's screen dumps into PNGs and one contact sheet.

    python3 .github/boot-shots.py boot-test

Each dump is named by the second it was taken. Frames that look the same as
the one before are dropped, so the sheet shows each stage once: the boot
menu, the splash as it plays, and whatever came after.
"""
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageStat

work = Path(sys.argv[1])
dumps = sorted((work / "shots").glob("*.ppm"))
kept = []
last = None
for p in dumps:
    try:
        im = Image.open(p).convert("RGB")
    except Exception:
        continue
    im.save(p.with_suffix(".png"), optimize=True)
    p.unlink()
    small = im.resize((160, 120))
    if last is None or sum(ImageStat.Stat(ImageChops.difference(small, last)).mean) > 6:
        kept.append((int(p.stem), im))
        last = small
print(f"{len(dumps)} pictures, {len(kept)} distinct")
# The last picture at full size: by then Super+I has opened the installer window.
if dumps and dumps[-1].with_suffix(".png").exists():
    Image.open(dumps[-1].with_suffix(".png")).save(work / "last-frame.png", optimize=True)
# At 136 s the Settings window is open on its screens page.
if (work / "shots/136.png").exists():
    Image.open(work / "shots/136.png").save(work / "settings-frame.png", optimize=True)
# The tour: one picture of each panel the test opened, on one sheet.
tour = [(72, "launcher"), (78, "key sheet"), (84, "quick settings"), (90, "power menu"),
        (96, "dashboard"), (102, "overview"), (108, "clipboard"), (114, "emoji"), (120, "capture"),
        (136, "settings"), (int(dumps[-1].stem) if dumps else 0, "installer")]
tour = [(sec, name, Image.open(work / f"shots/{sec:03d}.png")) for sec, name in tour
        if (work / f"shots/{sec:03d}.png").exists()]
if tour:
    tw, cols = 640, 2
    th = round(tw * tour[0][2].height / tour[0][2].width)
    rows = (len(tour) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (tw + 8) + 8, rows * (th + 26) + 8), (17, 17, 21))
    d = ImageDraw.Draw(sheet)
    for i, (sec, name, im) in enumerate(tour):
        x = 8 + (i % cols) * (tw + 8)
        y = 8 + (i // cols) * (th + 26)
        sheet.paste(im.resize((tw, th), Image.BOX), (x, y))
        d.text((x, y + th + 4), f"{name}, {sec} s", fill=(199, 88, 46))
    sheet.save(work / "tour-sheet.png", optimize=True)
    print("tour:", ", ".join(name for _, name, _ in tour))
if not kept:
    sys.exit(0)
# At most twelve on the sheet, spread over the whole boot.
if len(kept) > 12:
    step = (len(kept) - 1) / 11
    kept = [kept[round(i * step)] for i in range(12)]
tw = 480
th = round(tw * kept[0][1].height / kept[0][1].width)
cols = 3
rows = (len(kept) + cols - 1) // cols
sheet = Image.new("RGB", (cols * (tw + 8) + 8, rows * (th + 26) + 8), (17, 17, 21))
d = ImageDraw.Draw(sheet)
for i, (sec, im) in enumerate(kept):
    x = 8 + (i % cols) * (tw + 8)
    y = 8 + (i // cols) * (th + 26)
    sheet.paste(im.resize((tw, th), Image.BOX), (x, y))
    d.text((x, y + th + 4), f"{sec} s", fill=(199, 88, 46))
sheet.save(work / "boot-sheet.png", optimize=True)
print("sheet:", work / "boot-sheet.png")
