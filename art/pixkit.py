"""Shared pixel-art kit for Reaper OS: one limited palette taken from the
moodboard, ordered dithering, and small raster helpers. Every picture in the
OS is drawn at its native pixel size with these colours and only ever scaled
up by whole numbers."""
from __future__ import annotations

import numpy as np
from PIL import Image, ImageDraw

# -- the palette (37 colours) ------------------------------------------------------
# Warm charcoal night, slate fog, taupe and cream for the moon and bone, ochre
# grass, rust leaves and eyes. No purple anywhere.
PAL_HEX = {
    "clear": "#000000",
    # night and ink, darkest first
    "ink0": "#0b0a0d", "ink1": "#131217", "ink2": "#1b1b21", "ink3": "#24262d",
    # slate and fog
    "sl0": "#2f3641", "sl1": "#3d4450", "sl2": "#4d535d", "sl3": "#5f636b", "sl4": "#7a7c81",
    "sl5": "#9a9a9c",
    # taupe and cream (moon, bone, blade)
    "tp0": "#5d534f", "tp1": "#87776d", "tp2": "#ab9a8c", "cr0": "#cdb89c", "cr1": "#ebcfb1",
    "cr2": "#f7e6cc",
    # cloak: cool in the shadows, warm in the light (hue-shifted, no purple)
    "ck0": "#181a20", "ck1": "#25262a", "ck2": "#3b3533", "ck3": "#514741",
    # ochre grass and wood
    "oc0": "#3b2f22", "oc1": "#5e4a32", "oc2": "#8a6c45", "oc3": "#bd8e59", "oc4": "#dcb57e",
    # rust, leaves and eyes
    "ru0": "#5a2a20", "ru1": "#8f3c29", "ru2": "#c7582e", "ru3": "#e8803f", "ru4": "#f6b46a",
    # stone
    "st0": "#2a2b30",
    # olive: spring and summer grass and leaves, muted like old moss (added last
    # so every index before it stays the same)
    "ol0": "#2b2c1f", "ol1": "#444628", "ol2": "#5f6337", "ol3": "#7d8250", "ol4": "#a9ae74",
}
NAMES = list(PAL_HEX)
IDX = {n: i for i, n in enumerate(NAMES)}
PALETTE = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in PAL_HEX.values()], np.uint8)
CLEAR = IDX["clear"]


def C(name):
    return IDX[name]


BAYER4 = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) + 0.5) / 16


def bayer(h, w, ox=0, oy=0):
    """Bayer threshold map, anchored to absolute pixel coordinates."""
    b = np.tile(BAYER4, (h // 4 + 2, w // 4 + 2))
    return b[oy % 4:oy % 4 + h, ox % 4:ox % 4 + w]


def ramp(value, colors, sharp=2.4, ox=0, oy=0):
    """0..1 to a colour ramp: flat bands, each seam a short band of ordered dither."""
    value = np.asarray(value, np.float32)
    v = np.clip(value, 0, 1) * (len(colors) - 1)
    base = np.floor(v).astype(int)
    frac = np.clip((v - base - 0.5) * sharp + 0.5, 0, 1)
    base = base + (frac > bayer(*value.shape, ox, oy)).astype(int)
    return np.array(colors)[np.clip(base, 0, len(colors) - 1)]


def put(canvas, mask, idx):
    if np.isscalar(idx):
        canvas[mask] = idx
    else:
        canvas[mask] = idx[mask]


def poly(points, w, h):
    im = Image.new("L", (w, h), 0)
    if len(points) >= 3:
        ImageDraw.Draw(im).polygon([(round(x), round(y)) for x, y in points], fill=1)
    return np.asarray(im, bool)


def line(points, w, h, width=1):
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).line([(round(x), round(y)) for x, y in points], fill=1, width=width)
    return np.asarray(im, bool)


def ellipse(cx, cy, rx, ry, w, h):
    yy, xx = np.mgrid[0:h, 0:w]
    return ((xx + 0.5 - cx) / max(rx, 0.1)) ** 2 + ((yy + 0.5 - cy) / max(ry, 0.1)) ** 2 <= 1


def shift(mask, dx, dy):
    out = np.zeros_like(mask)
    h, w = mask.shape
    ys = slice(max(dy, 0), h + min(dy, 0))
    yd = slice(max(-dy, 0), h + min(-dy, 0))
    xs = slice(max(dx, 0), w + min(dx, 0))
    xd = slice(max(-dx, 0), w + min(-dx, 0))
    out[ys, xs] = mask[yd, xd]
    return out


def neighbours4(mask):
    return shift(mask, 1, 0) | shift(mask, -1, 0) | shift(mask, 0, 1) | shift(mask, 0, -1)


def despeckle(mask):
    """Drop lone pixels and fill one-pixel pinholes, the marks of a sloppy raster."""
    n = sum(shift(mask, dx, dy).astype(int) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
    return (mask & (n >= 1)) | (~mask & (n >= 4))


def smooth_pts(pts, n=6):
    """Catmull-Rom through points."""
    pts = [pts[0]] + list(pts) + [pts[-1]]
    out = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = (np.array(pts[j], float) for j in (i - 1, i, i + 1, i + 2))
        for k in range(n):
            t = k / n
            out.append(tuple(0.5 * (2 * p1 + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                                    + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3)))
    out.append(tuple(pts[-2]))
    return out


def to_rgb(c, alpha=False):
    rgb = PALETTE[c]
    if not alpha:
        return Image.fromarray(rgb, "RGB")
    a = np.where(c == CLEAR, 0, 255).astype(np.uint8)
    return Image.fromarray(np.dstack([rgb, a]), "RGBA")


def to_png(c):
    """Indexed colours as a paletted PNG, CLEAR transparent: the same pixels as
    to_rgb(c, alpha=True), at about half the bytes."""
    im = Image.fromarray(np.ascontiguousarray(c, np.uint8), "P")
    im.putpalette(PALETTE.flatten().tolist())
    im.info["transparency"] = CLEAR
    return im


def up(im, k):
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


def stamp(canvas, sprite, x, y):
    """Paste a palette sprite (CLEAR is transparent) at x, y, clipped."""
    h, w = sprite.shape
    H, W = canvas.shape
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(W, x + w), min(H, y + h)
    if x1 <= x0 or y1 <= y0:
        return
    s = sprite[y0 - y:y1 - y, x0 - x:x1 - x]
    region = canvas[y0:y1, x0:x1]
    region[s != CLEAR] = s[s != CLEAR]


# A 3x5 pixel font for the few words the OS draws itself.
FONT = {
    "A": ["010", "101", "111", "101", "101"], "B": ["110", "101", "110", "101", "110"],
    "C": ["011", "100", "100", "100", "011"], "D": ["110", "101", "101", "101", "110"],
    "E": ["111", "100", "110", "100", "111"], "F": ["111", "100", "110", "100", "100"],
    "G": ["011", "100", "101", "101", "011"], "H": ["101", "101", "111", "101", "101"],
    "I": ["111", "010", "010", "010", "111"], "K": ["101", "101", "110", "101", "101"],
    "L": ["100", "100", "100", "100", "111"], "M": ["101", "111", "111", "101", "101"],
    "N": ["110", "101", "101", "101", "101"], "O": ["010", "101", "101", "101", "010"],
    "P": ["110", "101", "110", "100", "100"], "R": ["110", "101", "110", "101", "101"],
    "S": ["011", "100", "010", "001", "110"], "T": ["111", "010", "010", "010", "010"],
    "U": ["101", "101", "101", "101", "011"], "W": ["101", "101", "111", "111", "101"],
    "Y": ["101", "101", "010", "010", "010"], " ": ["0", "0", "0", "0", "0"],
}


def text_mask(text, scale=1):
    cols = []
    for ch in text.upper():
        g = FONT.get(ch, FONT[" "])
        cols.append(np.array([[c == "1" for c in row] for row in g], bool))
        cols.append(np.zeros((5, 1), bool))
    m = np.hstack(cols[:-1])
    return np.kron(m, np.ones((scale, scale), bool))
