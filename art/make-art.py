#!/usr/bin/env python3
"""Draw Reaper OS's boot and desktop art: a hooded reaper with ember eyes.

Everything is drawn from code so it can be redrawn at any size and changed in
one place. Needs Pillow. Writes:
  profile/syslinux/splash.png                       640x480 BIOS boot menu
  packages/reaper-os-plymouth/reaper/*.png          boot splash theme images
  packages/reaper-os-desktop/wallpaper.png          1920x1080 desktop
Run from anywhere:  python3 art/make-art.py [--font PATH]
"""
import argparse
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OBSIDIAN = (13, 11, 12)
ASH = (58, 49, 51)
BONE = (232, 220, 200)
EMBER = (255, 122, 47)
EMBER_CORE = (255, 217, 168)
GOLD = (201, 162, 74)
FONTS = ("/usr/share/fonts/TTF/DejaVuSerif-Bold.ttf",
         "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf",
         "/usr/share/fonts/noto/NotoSerif-Bold.ttf")


def font(size, path=None):
    for candidate in ([path] if path else []) + list(FONTS):
        if candidate and Path(candidate).exists():
            return ImageFont.truetype(candidate, size)
    return ImageFont.load_default(size)


def background(w, h, lift=0.18):
    """Obsidian with a faint warm glow low in the middle, like embers behind smoke."""
    img = Image.new("RGB", (w, h), OBSIDIAN)
    glow = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(glow)
    r = int(min(w, h) * 0.55)
    d.ellipse((w // 2 - r, int(h * 0.62) - r, w // 2 + r, int(h * 0.62) + r), fill=int(255 * lift))
    glow = glow.filter(ImageFilter.GaussianBlur(r * 0.45))
    warm = Image.new("RGB", (w, h), (70, 28, 14))
    return Image.composite(warm, img, glow)


def hood_outline(cx, top, size):
    """A pointed hood falling into a robe, as a closed polygon (left side then right)."""
    left = []
    steps = 120
    for i in range(steps + 1):
        y = i / steps
        half = 0.30 * math.sqrt(y) * (0.4 + 0.6 * min(1.0, y / 0.08))
        if y > 0.5:
            half += 0.32 * ((y - 0.5) / 0.5) ** 1.6  # shoulders and robe
        lean = 0.03 * (1 - y) ** 3  # the peak tips a little to one side
        left.append((cx - half * size + lean * size, top + y * size))
    right = [(2 * cx - x + 2 * (0.03 * (1 - (yy - top) / size) ** 3) * size, yy)
             for x, yy in reversed(left)]
    return left + right


def face_outline(cx, top, width, height):
    """The opening of the hood: a pointed arch, widest a little below the middle."""
    left = []
    steps = 60
    for i in range(steps + 1):
        t = i / steps
        u = 1 - t  # pointed at the top, following the peak; round below
        half = width / 2 * math.sin(math.pi * min(1.0, u ** 0.75 * 1.02)) ** 0.7
        left.append((cx - half, top + t * height))
    right = [(2 * cx - x, y) for x, y in reversed(left)]
    return left + right


def eye(cx, cy, length, height, tilt):
    """An almond eye, tilted (radians), as a polygon."""
    pts = []
    for i in range(48):
        a = 2 * math.pi * i / 48
        x, y = math.cos(a) * length / 2, math.sin(a) * height / 2 * (1 - 0.35 * math.cos(a))
        pts.append((cx + x * math.cos(tilt) - y * math.sin(tilt),
                    cy + x * math.sin(tilt) + y * math.cos(tilt)))
    return pts


def reaper(size, eyes=1.0, scale_glow=1.0):
    """RGBA image of the hooded reaper, `size` pixels tall."""
    w, h = int(size * 1.4), int(size * 1.08)
    cx, top = w / 2, size * 0.04
    # Hood mask, faded out toward the bottom so the robe melts into the dark.
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).polygon(hood_outline(cx, top, size), fill=255)
    fade = Image.new("L", (w, h), 0)
    fd = ImageDraw.Draw(fade)
    for y in range(h):
        k = (y - top) / size
        fd.line((0, y, w, y), fill=int(255 * max(0.0, min(1.0, (1.0 - k) / 0.4))))
    mask = Image.composite(mask, Image.new("L", (w, h), 0), fade)
    # Cloth: lit from the upper left, darker at the folds.
    cloth = Image.new("RGB", (w, h), ASH)
    light = Image.new("L", (w, h), 0)
    ImageDraw.Draw(light).ellipse((cx - size * 0.45, top + size * 0.05,
                                   cx + size * 0.05, top + size * 0.6), fill=110)
    light = light.filter(ImageFilter.GaussianBlur(size * 0.12))
    cloth = Image.composite(Image.new("RGB", (w, h), (92, 80, 82)), cloth, light)
    folds = Image.new("L", (w, h), 0)
    fdraw = ImageDraw.Draw(folds)
    for k in (-0.22, -0.08, 0.1, 0.25):
        fdraw.line((cx + k * size * 0.5, top + size * 0.55, cx + k * size * 1.4, h),
                   fill=120, width=max(1, int(size * 0.02)))
    folds = folds.filter(ImageFilter.GaussianBlur(size * 0.015))
    cloth = Image.composite(Image.new("RGB", (w, h), (30, 25, 27)), cloth, folds)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    img.paste(cloth, (0, 0), mask)
    # A thin gold seam along the hood's edge (kintsugi), fading with the robe.
    rim = Image.new("L", (w, h), 0)
    ImageDraw.Draw(rim).line(hood_outline(cx, top, size), fill=170, width=max(1, int(size * 0.006)))
    rim = Image.composite(rim, Image.new("L", (w, h), 0), fade)
    gold = Image.new("RGBA", (w, h), GOLD + (255,))
    gold.putalpha(rim)
    img = Image.alpha_composite(img, gold)
    # The dark opening of the hood.
    fw, fh, fy = size * 0.25, size * 0.36, top + size * 0.17
    face = Image.new("L", (w, h), 0)
    ImageDraw.Draw(face).polygon(face_outline(cx, fy, fw, fh), fill=255)
    face = face.filter(ImageFilter.GaussianBlur(size * 0.008))
    dark = Image.new("RGBA", (w, h), OBSIDIAN + (255,))
    dark.putalpha(face)
    img = Image.alpha_composite(img, dark)
    # Ember eyes with a soft glow, tilted inward like a frown.
    ey = fy + fh * 0.58
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for side in (-1, 1):
        ex = cx + side * fw * 0.2
        gd.polygon(eye(ex, ey, size * 0.12 * scale_glow, size * 0.06 * scale_glow, side * 0.22),
                   fill=EMBER + (int(170 * eyes),))
    glow = glow.filter(ImageFilter.GaussianBlur(size * 0.022))
    img = Image.alpha_composite(img, glow)
    core = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cd = ImageDraw.Draw(core)
    for side in (-1, 1):
        ex = cx + side * fw * 0.2
        cd.polygon(eye(ex, ey, size * 0.065, size * 0.02, side * 0.22),
                   fill=EMBER_CORE + (int(255 * eyes),))
    return Image.alpha_composite(img, core)


def spaced(draw, xy, text, fnt, fill, spacing):
    """Centred, letter-spaced text."""
    widths = [draw.textlength(ch, font=fnt) for ch in text]
    total = sum(widths) + spacing * (len(text) - 1)
    x, y = xy[0] - total / 2, xy[1]
    for ch, cw in zip(text, widths):
        draw.text((x, y), ch, font=fnt, fill=fill)
        x += cw + spacing


def splash(path, font_path):
    """BIOS boot menu background. syslinux draws its menu (titled Reaper OS)
    from about row 10 down, so the reaper stays in the top third."""
    w, h = 640, 480
    img = background(w, h, lift=0.14).convert("RGBA")
    fig = reaper(150)
    img.alpha_composite(fig, (int((w - fig.width) / 2), 2))
    shade = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(shade).rectangle((0, 150, w, h), fill=(0, 0, 0, 70))
    img = Image.alpha_composite(img, shade.filter(ImageFilter.GaussianBlur(12)))
    img.convert("RGB").save(path, optimize=True)


def wallpaper(path, font_path):
    w, h = 1920, 1080
    img = background(w, h, lift=0.12).convert("RGBA")
    fig = reaper(560, eyes=0.85)
    faint = fig.copy()
    faint.putalpha(fig.getchannel("A").point(lambda v: int(v * 0.65)))
    img.alpha_composite(faint, (int((w - fig.width) / 2), int(h * 0.16)))
    d = ImageDraw.Draw(img)
    spaced(d, (w / 2, int(h * 0.16) + 600), "REAPER OS", font(30, font_path), BONE + (140,), 14)
    img.convert("RGB").save(path, optimize=True)


def plymouth(folder, font_path):
    folder.mkdir(parents=True, exist_ok=True)
    # The script theme fades the eyes in and out between these two.
    reaper(360, eyes=1.0).save(folder / "reaper.png", optimize=True)
    reaper(360, eyes=0.0).save(folder / "reaper-dark.png", optimize=True)
    # Password prompt pieces.
    box = Image.new("RGBA", (360, 44), (0, 0, 0, 0))
    ImageDraw.Draw(box).rounded_rectangle((0, 0, 359, 43), radius=6, fill=OBSIDIAN + (230,),
                                          outline=GOLD + (200,), width=2)
    box.save(folder / "entry.png", optimize=True)
    bullet = Image.new("RGBA", (14, 14), (0, 0, 0, 0))
    ImageDraw.Draw(bullet).ellipse((1, 1, 12, 12), fill=EMBER + (255,))
    bullet.save(folder / "bullet.png", optimize=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--font", help="a bold serif TTF for the title")
    args = parser.parse_args()
    splash(ROOT / "profile/syslinux/splash.png", args.font)
    wallpaper(ROOT / "packages/reaper-os-desktop/wallpaper.png", args.font)
    plymouth(ROOT / "packages/reaper-os-plymouth/reaper", args.font)
    print("Art written.")


if __name__ == "__main__":
    main()
