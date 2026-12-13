#!/usr/bin/env python3
"""Reaper OS's world, after the moodboard: a warm charcoal night, a huge cream
moon behind gothic ruins on a misty hill, rows of dark pines in the fog, and a
graveyard slope of ochre grass under a dead tree dropping rust leaves. The
reaper stands in the grass with his scythe.

The scene is drawn at 512x270 (480 visible plus 16 pixels each side for
parallax) and cut into depth layers. The desktop stacks the layers and
shifts them by whole art pixels as you change workspace, so near things move
more than far ones. Only small pieces animate (grass, leaves, stars, fog,
the reaper), at a pixel-art frame rate, and nothing plays while a window
covers the desktop.

    python3 art/graveyard.py layers     # layers + scene.json for the desktop
    python3 art/graveyard.py still [T]  # /tmp/graveyard.png at 4x, T seconds into the loop
    python3 art/graveyard.py frames DIR [P]   # 192 composited frames (P = parallax -1..1)
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pixkit import (CLEAR, C, PALETTE, PAL_HEX, to_png, bayer, despeckle, ellipse, line, neighbours4, poly,  # noqa: E402
                    ramp, shift, smooth_pts, stamp, to_rgb, up)
import reaper_sprite  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
SW, SH = 512, 270        # scene canvas
VW = 480                 # visible width
MARGIN = (SW - VW) // 2
FPS = 12
LOOP = 192               # 16 s at 12 fps; every motion divides it
GRASS_FRAMES = 16        # grass sway: 16 frames at 8 fps = 2 s
TILE = 1024              # fog and cloud strips repeat every 1024 px

# Drift in art pixels per second (the desktop steps them a whole pixel at a time).
SCROLL = {"clouds": -1.5, "streak": -3.0, "scud": -6.0, "fog_far": -2.0, "fog_mid": -3.5}

MOON = (360.0, 104.0, 50.0)   # centre x, y, radius
SUN = (316.0, 84.0, 17.0)     # by day: smaller, low over the ruins
REAPER_X = 168                # reaper body centre in scene pixels

# Parallax depth: how many art pixels a layer slides from one end of the
# workspace row to the other (half each way).
DEPTH = {"sky": 0, "stars": 1, "clouds": 2, "moon": 3, "scud": 4, "ruins": 6, "fog_far": 8, "pines_far": 9,
         "fog_mid": 11, "pines_near": 13, "ground": 24, "reaper": 24, "tree": 28, "front": 32,
         "leaves": 32}


def slope(x):
    """The graveyard ridge line: high on the left by the tree, falling to the right."""
    x = np.asarray(x, np.float32)
    return 150 + 0.17 * (x - 20) + 3 * np.sin(x * 0.03 + 1) + 1.5 * np.sin(x * 0.11)


def periodic_noise(h, w, cells_x, cells_y, octaves, seed):
    """Smooth value noise that repeats every w pixels left to right."""
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        cx, cy = cells_x * 2 ** o, max(2, cells_y * 2 ** o)
        g = rng.random((cy, cx)).astype(np.float32)
        big = np.tile(g, (1, 3))
        im = Image.fromarray(big, "F").resize((w * 3, h), Image.BICUBIC)
        out += amp * np.asarray(im, np.float32)[:, w:2 * w]
        tot += amp
        amp *= 0.5
    out /= tot
    return (out - out.min()) / (out.max() - out.min() + 1e-6)


def outline(c, color="ink0", where=None):
    solid = c != CLEAR
    o = neighbours4(solid) & ~solid
    if where is not None:
        o &= where
    c[o] = C(color)


# Colour ramps, dark to light, for lifting night colours into day ones.
RAMPS = [["ink0", "ink1", "ink2", "ink3", "sl0", "sl1", "sl2", "sl3", "sl4", "sl5"],
         ["ck0", "ck1", "ck2", "ck3", "tp0", "tp1", "tp2", "cr0", "cr1", "cr2"],
         ["oc0", "oc1", "oc2", "oc3", "oc4", "cr1"],
         ["ru0", "ru1", "ru2", "ru3", "ru4"],
         ["ol0", "ol1", "ol2", "ol3", "ol4", "cr1"]]


def lift(arr, steps=1):
    """Move every colour `steps` along its ramp (clamped); CLEAR stays clear."""
    lut = np.arange(256, dtype=np.uint8)
    for r in RAMPS:
        idx = [C(n) for n in r]
        for i, c in enumerate(idx):
            lut[c] = idx[max(0, min(len(idx) - 1, i + steps))]
    return lut[arr]


# Dusk and dawn are the day scene in other light: each colour moves to its
# twilight counterpart, a step darker, warm (dusk) or cool and misty (dawn).
TWILIGHT = {
    "dusk": {"sl0": "ink2", "sl1": "ink3", "sl2": "sl0", "sl3": "tp0", "sl4": "tp1", "sl5": "tp2",
             "cr0": "oc3", "cr1": "oc4", "cr2": "ru4", "tp1": "tp0", "tp2": "tp1",
             "ck1": "ck0", "ck2": "ck1", "ck3": "ck2",
             "oc1": "oc0", "oc2": "oc1", "oc3": "oc2", "oc4": "ru3",
             "ol1": "ol0", "ol2": "ol1", "ol3": "ol2", "ol4": "oc3"},
    "dawn": {"sl0": "ink3", "sl1": "sl0", "sl2": "sl1", "sl3": "sl2", "sl4": "sl3", "sl5": "sl4",
             "cr0": "sl4", "cr1": "sl5", "cr2": "cr0", "tp0": "ck3", "tp1": "tp0", "tp2": "tp1",
             "oc2": "oc1", "oc3": "oc2", "oc4": "tp2", "ru3": "ru2", "ru4": "ru3",
             "ol2": "ol1", "ol3": "ol2", "ol4": "ol3"},
}
SUN_DUSK = (250.0, 124.0, 20.0)   # big and low, sinking toward the far fog
SUN_DAWN = (214.0, 132.0, 12.0)   # small and pale, just up over the hill


def twilight(arr, tod):
    """The day colours of `arr` in dusk or dawn light; CLEAR stays clear."""
    lut = np.arange(256, dtype=np.uint8)
    for a, b in TWILIGHT[tod].items():
        lut[C(a)] = C(b)
    return lut[arr]


# -- light ---------------------------------------------------------------------------
# Baked into the layers, so it costs nothing to draw: the moon catches the top
# edge of everything that faces it, and each candle warms the ground around it
# by one or two dithered steps along the palette. No blur, no new colours.

WARM = {"ink0": "ck0", "ink1": "ck1", "ink2": "ck2", "ink3": "ck3", "sl0": "tp0", "sl1": "tp1",
        "sl2": "tp1", "sl3": "tp2", "sl4": "cr0", "sl5": "cr1",
        "ck0": "ck1", "ck1": "ck2", "ck2": "ck3", "ck3": "tp0", "tp0": "tp1", "tp1": "tp2",
        "oc0": "oc1", "oc1": "oc2", "oc2": "oc3", "oc3": "oc4",
        "ru0": "ru1", "ru1": "ru2", "ru2": "ru3",
        "ol0": "ol1", "ol1": "oc2", "ol2": "oc3", "ol3": "oc4"}
# Candlelight is firelight, not daylight: it stops at the warm mid-tones and never
# whitens anything (the lightest grass and the cream stay as they are).


def warm(arr):
    lut = np.arange(256, dtype=np.uint8)
    for a, b in WARM.items():
        lut[C(a)] = C(b)
    return lut[arr]


def light_pools(flames, strength=1.0):
    """Where candlelight falls: an ellipse under each flame, wider than tall."""
    pools = []
    for f in flames:
        if f["kind"] == "candles":
            pools.append((f["x"] + 6.5, f["y"] + 11.0, 46.0 * strength, 19.0 * strength))
        elif f["kind"] == "candle":
            pools.append((f["x"] + 2.5, f["y"] + 8.0, 24.0 * strength, 10.0 * strength))
    return pools


def candlelight(arr, pools):
    """Warm the pixels of `arr` inside the pools: one step at the edge, two near the flame."""
    if not pools:
        return arr
    yy, xx = np.mgrid[0:arr.shape[0], 0:arr.shape[1]].astype(np.float32)
    f = np.zeros(arr.shape, np.float32)
    for cx, cy, rx, ry in pools:
        d = np.hypot((xx - cx) / rx, (yy - cy) / ry)
        f = np.maximum(f, np.clip(1 - d, 0, 1))
    B = bayer(*arr.shape)
    solid = arr != CLEAR
    one = warm(arr)
    out = arr.copy()
    # Stone takes the light in clean steps; grass and earth take it through
    # the dither, which reads as light caught on blades.
    stone = np.isin(arr, [C(n) for n in ("sl0", "sl1", "sl2", "sl3", "sl4", "sl5", "st0")])
    ink = np.isin(arr, [C(n) for n in ("ink0", "ink1", "ink2", "ink3")])
    hit1 = solid & ~stone & ~ink & (f * 1.9 > B)
    out[hit1] = one[hit1]
    out[stone & (f > 0.3)] = one[stone & (f > 0.3)]
    # Right by the flame the ground takes a third step, solid, no dither.
    hit3 = solid & ~stone & ~ink & (f > 0.72)
    out[hit3] = warm(warm(one))[hit3]
    dark = np.isin(arr, [C(n) for n in ("ink0", "ink1", "ink2", "ink3", "sl0", "sl1", "ck0", "ck1", "ck2", "oc0", "oc1", "ol0", "ol1")])
    hit2 = solid & dark & ~stone & ~ink & ((f - 0.5) * 2.4 > B)
    out[hit2] = warm(one)[hit2]
    return out


def moonlit(arr, moon=None, reach=1.0):
    """Moonlight on a layer, strong enough to see: every top edge that faces
    the moon (up and to the right) is lit two pixels deep, two steps on the
    side toward the moon and one on the far side; and the body of the layer
    sinks into shadow the further it lies from its lit edge and from the
    moon, so the light reads by contrast and not by glow."""
    solid = arr != CLEAR
    h, w = arr.shape
    above = np.zeros_like(solid)
    above[1:] = solid[:-1]
    up_right = np.zeros_like(solid)
    up_right[1:, :-1] = solid[:-1, 1:]
    edge = solid & ~above & ~up_right
    edge2 = solid & ~edge & np.vstack([np.zeros((1, w), bool), edge[:-1]])
    mx = (moon or MOON)[0]
    xx = np.broadcast_to(np.arange(w, dtype=np.float32)[None, :], arr.shape)
    near = np.clip(1 - np.abs(xx - mx) / (w * 0.75), 0, 1) * reach
    B = bayer(h, w)
    out = arr.copy()
    one, two, down = lift(arr, 1), lift(arr, 2), lift(arr, -1)
    # Depth below the lit surface, counted per column.
    depth = np.cumsum(solid, axis=0).astype(np.float32)
    stone = np.isin(arr, [C(n) for n in ("sl0", "sl1", "sl2", "sl3", "sl4", "sl5", "st0")])
    shade = solid & ~stone & (np.clip((depth - 6) / 40, 0, 1) * (1.15 - near) > B)
    out[shade] = down[shade]
    out[edge] = one[edge]
    strong = edge & (near > 0.35 + 0.4 * B)
    out[strong] = two[strong]
    out[edge2 & (near > B)] = one[edge2 & (near > B)]
    return out


class World:
    def __init__(self, seed=7, day=False):
        self.day = day
        self.rng = np.random.default_rng(seed)
        self.yy, self.xx = np.mgrid[0:SH, 0:SW].astype(np.float32)
        self.B = bayer(SH, SW)

    # -- sky ---------------------------------------------------------------------------
    def sky(self):
        if self.day:
            return self.day_sky()
        v = np.clip(self.yy / 175, 0, 1) ** 1.3
        c = ramp(v, [C("ink1"), C("ink2"), C("ink3"), C("sl0")], sharp=2.0)
        # The moon lifts the sky around it a single step, dithered: a hint, not a glow.
        mx, my, mr = MOON
        d = np.hypot(self.xx - mx, self.yy - my)
        halo = np.clip(1 - (d - mr) / 34, 0, 1) * (d > mr)
        lift = (halo * 0.9 > self.B) & (c == C("ink1"))
        c[lift] = C("ink2")
        lift = (halo * 0.7 > self.B) & (c == C("ink2"))
        c[lift] = C("ink3")
        return c.astype(np.uint8)

    def day_sky(self):
        """An autumn afternoon: pale slate overhead warming to cream at the
        horizon, lifted one dithered step around the low sun."""
        v = np.clip(self.yy / 180, 0, 1) ** 1.15
        c = ramp(v, [C("sl3"), C("sl4"), C("sl5"), C("cr0"), C("cr1")], sharp=2.0)
        mx, my, mr = SUN
        d = np.hypot(self.xx - mx, self.yy - my)
        halo = np.clip(1 - (d - mr) / 26, 0, 1) * (d > mr)
        up1 = {C("sl3"): C("sl4"), C("sl4"): C("sl5"), C("sl5"): C("cr0"), C("cr0"): C("cr1"), C("cr1"): C("cr2")}
        for strength in (0.85,):
            hit = halo * strength > self.B
            out = c.copy()
            for a, b in up1.items():
                out[hit & (c == a)] = b
            c = out
        return c.astype(np.uint8)

    def twilight_sky(self, tod):
        """Dusk: ink overhead through rust to ochre on the horizon. Dawn: slate
        paling to cream, a thin ochre line where the sun comes up."""
        v = np.clip(self.yy / 178, 0, 1) ** (1.25 if tod == "dusk" else 1.1)
        if tod == "dusk":
            cols = [C("ink2"), C("ink3"), C("tp0"), C("ru0"), C("ru1"), C("ru2"), C("ru3"), C("oc4")]
            mx, my, mr = SUN_DUSK
        else:
            cols = [C("sl1"), C("sl2"), C("sl3"), C("sl4"), C("sl5"), C("cr0"), C("cr1"), C("oc4")]
            mx, my, mr = SUN_DAWN
        c = ramp(v, cols, sharp=2.0)
        # One dithered step brighter around the sun, wider at dusk.
        d = np.hypot(self.xx - mx, self.yy - my)
        halo = np.clip(1 - (d - mr) / (40 if tod == "dusk" else 28), 0, 1) * (d > mr)
        hit = halo * 0.85 > self.B
        nxt = {a: b for a, b in zip(cols, cols[1:])}
        out = c.copy()
        for a, b in nxt.items():
            out[hit & (c == a)] = b
        return out.astype(np.uint8)

    def twilight_sun(self, tod):
        """Dusk: a big flat rust disc, banded by the haze. Dawn: a small pale one."""
        mx, my, mr = SUN_DUSK if tod == "dusk" else SUN_DAWN
        c = np.full((SH, SW), CLEAR, np.uint8)
        d = np.hypot(self.xx + 0.5 - mx, self.yy + 0.5 - my) / mr
        disc = d <= 1
        if tod == "dusk":
            c[disc] = C("ru4")
            c[disc & (d > 0.8) & (self.B < 0.5)] = C("ru3")
            # Haze lies across the lower half in thin bands.
            band = disc & (self.yy > my) & (((self.yy.astype(int) - int(my)) % 5) == 2)
            c[band] = C("ru3")
        else:
            c[disc] = C("cr1")
            c[disc & (d > 0.8) & (self.B < 0.5)] = C("cr0")
        return c

    def sun(self):
        """A pale low sun: a flat cream disc with a dithered rim, no glow."""
        mx, my, mr = SUN
        c = np.full((SH, SW), CLEAR, np.uint8)
        d = np.hypot(self.xx + 0.5 - mx, self.yy + 0.5 - my) / mr
        c[d <= 1] = C("cr2")
        rim = (d <= 1) & (d > 0.84)
        c[rim & (self.B < 0.5)] = C("cr1")
        return c

    def stars(self):
        """Fixed stars (single pixels) plus a few four-point sparkles that twinkle."""
        rng = np.random.default_rng(3)
        c = np.full((SH, SW), CLEAR, np.uint8)
        mx, my, mr = MOON
        for _ in range(260):
            x, y = int(rng.integers(0, SW)), int(rng.integers(0, 150))
            if math.hypot(x - mx, y - my) < mr + 8:
                continue
            c[y, x] = rng.choice([C("sl3"), C("sl4"), C("sl4"), C("sl5"), C("cr0")])
        sparkles = []
        for (x, y) in ((262, 16), (410, 30), (474, 58), (312, 44), (200, 70), (448, 12)):
            sparkles.append({"x": x, "y": y, "phase": float(rng.random())})
        return c, sparkles

    @staticmethod
    def sparkle_sheet():
        """Five frames of a four-point star: dot, small, big, small, dot."""
        cells = []
        for size in (0, 1, 2, 1, 0):
            g = np.full((7, 7), CLEAR, np.uint8)
            g[3, 3] = C("cr1") if size else C("sl5")
            for k in range(1, size + 1):
                col = C("cr0") if k == 1 else C("sl4")
                g[3 - k, 3] = g[3 + k, 3] = g[3, 3 - k] = g[3, 3 + k] = col
            if size == 2:
                g[3, 3] = C("cr2")
            cells.append(g)
        return np.hstack(cells)

    # -- moon ---------------------------------------------------------------------------
    def moon(self):
        mx, my, mr = MOON
        rng = np.random.default_rng(5)
        c = np.full((SH, SW), CLEAR, np.uint8)
        d = np.hypot(self.xx + 0.5 - mx, self.yy + 0.5 - my) / mr
        disc = d <= 1
        # Maria: large soft grey seas from noise, plus crater rings.
        n = periodic_noise(SH, SW, 18, 10, 3, 9)
        maria = (n > 0.56).astype(np.float32) * 0.5 + (n > 0.66) * 0.35
        lit = np.clip(((self.xx - mx) * 0.55 - (self.yy - my) * 0.75) / mr, -1, 1)  # light from upper right
        v = 0.72 + 0.22 * lit - 0.35 * maria - 0.35 * np.clip(d - 0.82, 0, 1) / 0.18
        for _ in range(26):
            ang, rr = rng.uniform(0, 2 * math.pi), mr * math.sqrt(rng.uniform(0, 0.8))
            cx, cy = mx + math.cos(ang) * rr, my + math.sin(ang) * rr
            cr = rng.uniform(1.2, 4.5)
            dd = np.hypot(self.xx + 0.5 - cx, self.yy + 0.5 - cy)
            v = v - 0.28 * ((dd < cr) & (dd > cr - 1.2)) * (self.xx < cx) \
                + 0.12 * ((dd < cr) & (dd > cr - 1.2)) * (self.xx >= cx) - 0.12 * (dd < cr - 1.2)
        col = ramp(v, [C("tp0"), C("tp1"), C("tp2"), C("cr0"), C("cr1"), C("cr2")], sharp=4.0)
        c[disc] = col[disc]
        # A rough limb: the lower-left edge falls off in a dithered taupe band.
        limb = disc & (d > 0.93) & (lit < 0.2)
        c[limb] = C("tp1")
        return c

    def clouds(self, kind):
        """A horizontally repeating strip of dithered cloud streaks (TILE wide)."""
        h, w = SH, TILE
        yy = np.mgrid[0:h, 0:w][0].astype(np.float32)
        if kind == "high":
            n = periodic_noise(h, w, 10, 14, 4, 21)
            xx = np.mgrid[0:h, 0:w][1].astype(np.float32)
            gaps = 0.55 + 0.45 * np.sin(2 * math.pi * xx / w * 2 + 0.6) * np.sin(2 * math.pi * xx / w * 3 + 2.1)
            band = np.exp(-((yy - 58) / 26) ** 2) * 0.8 + np.exp(-((yy - 124) / 10) ** 2) * 0.55
            v = ((n - 0.5) * 2.4 + band * gaps) - 0.62
            cols = [CLEAR, C("ink3"), C("sl0"), C("sl1"), C("sl2")]
            if self.day:
                cols = [CLEAR, C("sl5"), C("cr0"), C("cr1"), C("cr2")]
        elif kind == "scud":
            # Low, torn storm cloud racing under the moon: the sky's fastest
            # layer, dark and ragged, so the night never sits still.
            n = periodic_noise(h, w, 32, 14, 5, 41)
            xx = np.mgrid[0:h, 0:w][1].astype(np.float32)
            gaps = np.clip(0.5 + 0.7 * np.sin(2 * math.pi * xx / w * 5 + 1.3) * np.sin(2 * math.pi * xx / w * 2 + 0.4), 0, 1)
            band = 0.8 * np.exp(-((yy - 114) / 8) ** 2) + 0.6 * np.exp(-((yy - 134) / 5) ** 2)
            v = (n - 0.5) * 3.4 + band * gaps - 0.78
            cols = [CLEAR, C("ink2"), C("ink3"), C("sl0"), C("sl1")]
            if self.day:
                cols = [CLEAR, C("sl3"), C("sl4"), C("sl5"), C("cr0")]
        else:  # the thin streak that crosses the moon
            n = periodic_noise(h, w, 14, 24, 4, 33)
            band = np.exp(-((yy - 92) / 5) ** 2) + 0.8 * np.exp(-((yy - 122) / 4) ** 2)
            v = (n - 0.45) * 2.2 + band - 0.75
            cols = [CLEAR, C("sl1"), C("sl2"), C("sl3"), C("sl4")]
            if self.day:
                cols = [CLEAR, C("sl4"), C("sl5"), C("cr0"), C("cr1")]
        v = np.clip(v, 0, 1)
        # Stretch the dither: clouds are made of horizontal dashes in the moodboard.
        Bw = np.tile(bayer(4, 4), (h // 4 + 1, w // 4 + 1))[:h, :w]
        x = v * (len(cols) - 1)
        base = np.floor(x).astype(int)
        frac = np.clip((x - base - 0.5) * 3.0 + 0.5, 0, 1)
        base = base + (frac > Bw).astype(int)
        c = np.array(cols, np.uint8)[np.clip(base, 0, len(cols) - 1)]
        if self.day and kind in ("high", "scud"):
            # By day a cloud is lit from above: bright where it rises out of the
            # sky, shaded slate along its belly, whatever its thickness.
            above = np.roll(v, 3, axis=0)
            below = np.roll(v, -3, axis=0)
            tone = np.clip(0.55 + (v - above) * 2.2 - (v - below) * 1.6 + (v - 0.5) * 0.3, 0, 1)
            shade = [C("sl3"), C("sl4"), C("sl5"), C("cr0"), C("cr1"), C("cr2")] if kind == "high" \
                else [C("sl2"), C("sl3"), C("sl4"), C("sl5"), C("cr0")]
            t = tone * (len(shade) - 1)
            tb = np.floor(t).astype(int)
            tb = tb + (np.clip((t - tb - 0.5) * 3.0 + 0.5, 0, 1) > Bw).astype(int)
            lit = np.array(shade, np.uint8)[np.clip(tb, 0, len(shade) - 1)]
            inside = c != CLEAR
            c[inside] = lit[inside]
        return c

    # -- ruins on the far hill -------------------------------------------------------------
    def ruins(self):
        c = np.full((SH, SW), CLEAR, np.uint8)
        x = np.arange(SW, dtype=np.float32)
        ridge = 150 - np.clip((x - 220) / 160, 0, 1) ** 0.8 * 22 + 2 * np.sin(x * 0.07)
        ridge = np.where(x > 470, ridge + (x - 470) * 1.6, ridge)       # the cliff
        hill = self.yy >= ridge[None, :]
        body, edge = (C("sl3"), C("sl4")) if self.day else (C("ink3"), C("sl0"))
        c[hill] = body
        # Lit ridge.
        c[hill & ~shift(hill, 0, 1)] = edge
        walls = np.zeros((SH, SW), bool)

        def rect(x0, y0, x1, y1):
            walls[int(y0):int(y1), int(x0):int(x1)] = True

        def arch(cx, top, half, bottom):
            """Cut a pointed gothic arch window."""
            for yy in range(int(top), int(bottom)):
                t = (yy - top) / max(1, (half * 1.6))
                wdt = half * min(1, math.sqrt(max(0, t)) * 1.1)
                walls[yy, int(round(cx - wdt)):int(round(cx + wdt)) + 1] = False

        base = lambda xx: float(ridge[int(xx)])  # noqa: E731
        # A cathedral's broken nave: two tall gables and a run of arches.
        rect(338, base(338) - 44, 352, base(338) + 2)
        rect(352, base(352) - 30, 404, base(352) + 2)
        rect(404, base(404) - 50, 414, base(404) + 2)
        rect(414, base(414) - 26, 432, base(414) + 2)
        rect(300, base(300) - 18, 322, base(300) + 2)
        rect(440, base(440) - 14, 452, base(440) + 2)
        rect(282, base(282) - 9, 288, base(282) + 2)
        # Broken tops.
        rng = np.random.default_rng(12)
        notch = 0
        for xx in range(282, 452):
            if walls[:, xx].any():
                y0 = np.argmax(walls[:, xx])
                if xx % 3 == 0:
                    notch = int(rng.choice([0, 0, 1, 2, 4]))
                walls[y0:y0 + notch, xx] = False
        for cx in (359, 371, 383, 395):
            arch(cx, base(cx) - 26, 3.2, base(cx) - 6)
        arch(345, base(345) - 38, 3, base(345) - 14)
        arch(409, base(409) - 42, 2.4, base(409) - 20)
        for cx in (419, 427):
            arch(cx, base(cx) - 20, 2.2, base(cx) - 5)
        arch(311, base(311) - 14, 4, base(311))
        # The aqueduct running down the hill.
        for i, cx in enumerate(range(232, 300, 9)):
            y = base(cx)
            rect(cx - 4, y - 9, cx + 5, y + 1)
            arch(cx, y - 7, 2.6, y + 1)
        walls &= ~hill | (self.yy < ridge[None, :] + 2)
        # By day the ruins stand against the sun, a shade darker than the hill.
        wall = C("sl2") if self.day else C("ink3")
        c[walls] = wall
        # The lit side of each wall is one step lighter.
        c[walls & shift(~walls, -1, 0) & (self.xx < 400)] = edge
        c[walls & ~shift(walls, 0, 1)] = edge
        if self.day:
            self.ruins_by_day(c, walls, hill, ridge)
        self.ruins_ridge = ridge
        return c

    def ruins_by_day(self, c, walls, hill, ridge):
        """In daylight the ruins are stone, not a cut-out: courses of masonry, the
        side toward the sun lit and the other in shade, the deep reveal of every
        window, moss at the foot, and the hill under them dappled with scrub."""
        yy, xx = self.yy.astype(int), self.xx.astype(int)
        sx = SUN[0]
        # Masonry: a course every 4 rows, joints staggered every 6 pixels.
        course = (yy % 4 == 3)
        joint = ((xx + (yy // 4 % 2) * 3) % 6 == 0) & ~course
        inner = walls & shift(walls, 0, 1) & shift(walls, 0, -1) & shift(walls, 1, 0) & shift(walls, -1, 0)
        c[inner & course & (self.B < 0.7)] = C("sl1")
        c[inner & joint & (self.B < 0.5)] = C("sl1")
        # Light from the sun's side, shade on the far side of each pier.
        open_left = walls & ~shift(walls, 1, 0)
        open_right = walls & ~shift(walls, -1, 0)
        sunward = np.where(xx < sx, open_right, open_left)
        shadow = np.where(xx < sx, open_left, open_right)
        c[sunward] = C("cr0")
        c[shadow] = C("sl1")
        # Window reveals: the inner jamb away from the sun is a deep shade.
        holes = ~walls & shift(walls, 1, 0) & shift(walls, -1, 0)
        jamb = walls & (shift(holes, 1, 0) | shift(holes, -1, 0))
        c[jamb & (xx < sx)] = C("sl1")
        # Moss and ivy at the foot of the walls, broken by the dither.
        foot = walls & (self.yy > ridge[None, :] - 7)
        n = periodic_noise(SH, SW, 40, 20, 3, 77)
        c[foot & (n > 0.5) & (self.B < 0.5)] = C("tp0")
        c[foot & (n > 0.6) & (self.B < 0.8)] = C("tp0")
        # The hill: shade gathering toward its foot, and scrub in dithered clumps.
        ground = hill & ~walls
        depth = np.clip((self.yy - ridge[None, :]) / 26, 0, 1)
        c[ground & (depth * 0.9 > self.B)] = C("sl2")
        scrub = periodic_noise(SH, SW, 64, 22, 3, 78)
        c[ground & (scrub > 0.56) & (self.B < 0.45) & (depth > 0.1)] = C("tp1")
        c[ground & (scrub > 0.64) & (self.B < 0.7) & (depth > 0.1)] = C("tp0")
        # Keep the lit ridge line.
        top = hill & ~shift(hill, 0, 1) & ~walls
        c[top] = C("sl5")

    def fog(self, y0, y1, seed, cols, density):
        """A repeating strip of layered, dithered fog between rows y0 and y1."""
        h, w = SH, TILE
        yy = np.mgrid[0:h, 0:w][0].astype(np.float32)
        n = periodic_noise(h, w, 16, 18, 4, seed)
        env = np.clip((yy - y0) / 10, 0, 1) * np.clip((y1 - yy) / 14, 0, 1)
        v = np.clip((n - (1 - density)) * 2.4 * env + env * 0.25, 0, 1)
        Bw = np.tile(bayer(4, 4), (h // 4 + 1, w // 4 + 1))[:h, :w]
        x = v * (len(cols) - 1)
        base = np.floor(x).astype(int)
        frac = np.clip((x - base - 0.5) * 2.2 + 0.5, 0, 1)
        base = base + (frac > Bw).astype(int)
        return np.array([CLEAR] + cols, np.uint8)[np.clip(base, 0, len(cols))]

    def pines(self, base_y, height, seed, col, lit, spread=1.0):
        """A row of conifer silhouettes standing in fog."""
        rng = np.random.default_rng(seed)
        c = np.full((SH, SW), CLEAR, np.uint8)
        m = np.zeros((SH, SW), bool)
        x = 180
        while x < SW + 10:
            hh = height * rng.uniform(0.55, 1.15)
            by = base_y + 6 * math.sin(x * 0.02 + seed) - (x - 180) * 0.03 * spread
            half = hh * 0.28
            pts = [(x, by - hh)]
            tiers = 5
            for k in range(1, tiers + 1):
                f = k / tiers
                pts.append((x + half * f + 1, by - hh + hh * f))
                if k < tiers:
                    pts.append((x + half * f * 0.55, by - hh + hh * f + 1))
            pts += [(x - p[0] + x, p[1]) for p in reversed(pts[1:])]
            m |= poly(pts, SW, SH)
            m[int(by):int(by) + 30, int(x - half):int(x + half + 1)] = True
            x += rng.uniform(5, 11) * spread
        m &= self.yy < base_y + 40
        c[m] = col
        c[m & ~shift(m, 0, 1) & (self.B < 0.6)] = lit
        return c

    # -- the tree -------------------------------------------------------------------------
    def tree(self):
        c = np.full((SH, SW), CLEAR, np.uint8)
        bark = np.zeros((SH, SW), bool)
        rng = np.random.default_rng(41)
        leaves_at = []

        def branch(x, y, ang, length, width, depth):
            pts = [(x, y)]
            cx, cy, a = x, y, ang
            steps = max(3, int(length / 6))
            for _ in range(steps):
                a += rng.uniform(-0.35, 0.35)
                cx += math.cos(a) * length / steps
                cy += math.sin(a) * length / steps
                pts.append((cx, cy))
            for k in range(len(pts) - 1):
                f = k / (len(pts) - 1)
                wdt = max(1, round(width * (1 - 0.6 * f)))
                bark[:] |= line([pts[k], pts[k + 1]], SW, SH, width=wdt)
            if depth == 0 or width <= 1:
                leaves_at.append((cx, cy))
                return
            n = 2
            for i in range(n):
                na = a + rng.uniform(-0.6, 0.6) + (0.35 if i else -0.35)
                branch(cx, cy, na, length * rng.uniform(0.5, 0.7), max(1, width * 0.7), depth - 1)
            leaves_at.append((cx, cy))

        # Trunk and three great limbs, laid out by hand; twigs grow from them.
        def limb(pts, w0, w1, twigs, tw_len):
            pts = smooth_pts(pts, 5)
            for k in range(len(pts) - 1):
                f = k / (len(pts) - 1)
                wdt = max(1, round(w0 + (w1 - w0) * f ** 0.7))
                seg = line([pts[k], pts[k + 1]], SW, SH, width=wdt)
                if wdt >= 3:   # round the joints so thick limbs don't step
                    seg |= ellipse(pts[k + 1][0], pts[k + 1][1], wdt / 2, wdt / 2, SW, SH)
                bark[:] |= seg
            for j in range(twigs):
                k = int(len(pts) * (0.35 + 0.65 * j / max(1, twigs - 1))) - 1
                x, y = pts[k]
                a0 = math.atan2(pts[min(k + 1, len(pts) - 1)][1] - y, pts[min(k + 1, len(pts) - 1)][0] - x)
                branch(x, y, a0 + rng.choice([-0.7, 0.6]) + rng.uniform(-0.2, 0.2), tw_len * rng.uniform(0.7, 1.2),
                       max(1, w1 * 0.8), 2)

        trunk = poly([(4, 206), (60, 206), (58, 196), (48, 186), (44, 160), (42, 130), (44, 104), (40, 84),
                      (30, 84), (28, 110), (22, 140), (14, 170), (4, 190)], SW, SH)
        trunk |= poly([(44, 196), (78, 204), (86, 202), (58, 188)], SW, SH)     # a root into the slope
        trunk |= poly([(14, 198), (0, 204), (0, 196)], SW, SH)
        bark |= trunk
        limb([(38, 92), (52, 70), (78, 56), (118, 46), (164, 42), (212, 46), (246, 54)], 8, 2, 5, 24)
        limb([(36, 98), (60, 98), (96, 90), (136, 94), (170, 106)], 6, 2, 3, 18)
        limb([(34, 88), (30, 60), (40, 34), (58, 14), (70, -4)], 8, 3, 3, 20)
        limb([(32, 90), (20, 66), (8, 44), (-4, 30)], 7, 3, 2, 16)
        limb([(40, 132), (60, 126), (80, 130)], 4, 2, 1, 12)
        bark &= ~(self.yy < 0)
        bark = despeckle(bark)
        c[bark] = C("ck1")
        # Bark: shadowed on the left, the moon side picks out the right edge and the ridges.
        c[bark & shift(~bark, 1, 0)] = C("ck0")
        edge_r = bark & shift(~bark, -1, 0)
        c[edge_r] = C("tp0")
        c[bark & shift(~bark, 0, 1) & ~edge_r] = C("ck2")
        ridges = bark & trunk & (np.sin(self.xx * 0.7 + self.yy * 0.05 + np.sin(self.yy * 0.2) * 1.5) > 0.75)
        c[ridges] = C("ck0")
        c[bark & trunk & shift(ridges, -1, 0) & ~ridges] = C("ck2")
        c[bark & trunk & shift(edge_r, 1, 0) & (self.B < 0.5)] = C("ck3")
        c[bark & neighbours4(~bark) & ~edge_r & (c == C("ck1"))] = C("ck0")
        # Rust leaves in clumps along the twigs.
        foliage = np.zeros((SH, SW), np.uint8)
        for (lx, ly) in leaves_at:
            if ly > 150:
                continue
            for _ in range(int(rng.integers(8, 18))):
                px, py = lx + rng.normal(0, 4), ly + rng.normal(0, 3) + 2
                if 0 <= px < SW - 2 and 0 <= py < SH - 2:
                    shade = rng.choice([1, 2, 2, 3])
                    xi, yi = int(px), int(py)
                    foliage[yi, xi] = shade
                    if rng.random() < 0.6:
                        foliage[yi, xi + 1] = max(1, shade - 1)
                    if rng.random() < 0.4:
                        foliage[yi + 1, xi] = 1
        leaf_cols = {1: C("ru0"), 2: C("ru1"), 3: C("ru2")}
        for k, col in leaf_cols.items():
            c[foliage == k] = col
        lit = (foliage > 0) & shift(foliage == 0, -1, 1)
        c[lit & (self.B < 0.5)] = C("ru3")
        self.leaf_spots = [(x, y) for x, y in leaves_at if 0 < x < 300 and 0 < y < 150]
        return c

    # -- the slope: ground, grass, graves ------------------------------------------------
    def stones(self):
        """Gravestones: (kind, x, base y, width, height, ivy). Sorted far to near."""
        out = []
        for x, kind, wdt, hgt in ((96, "cross", 14, 24), (214, "cross", 7, 11), (238, "round", 7, 9),
                                  (262, "slab", 9, 13), (300, "cross", 6, 10), (338, "round", 7, 8),
                                  (372, "cross", 5, 8), (404, "slab", 6, 9), (436, "cross", 5, 7),
                                  (470, "round", 6, 7), (492, "cross", 5, 7), (196, "round", 5, 6)):
            out.append((kind, x, float(slope(x)) + 2, wdt, hgt, kind != "round" or x < 300))
        # Near, large: below the ridge, in front of everything.
        out += [("round", 34, 262, 30, 40, True), ("slab", 74, 268, 26, 22, True),
                ("cross", 442, 266, 22, 44, False), ("slab", 486, 268, 24, 30, True)]
        return out

    def stone(self, c, kind, x, base, wdt, hgt, ivy, seed):
        rng = np.random.default_rng(seed)
        m = np.zeros((SH, SW), bool)
        x0, x1 = x - wdt / 2, x + wdt / 2
        if kind == "cross":
            arm = max(2, wdt // 5 + 1)
            m |= poly([(x - arm, base), (x - arm, base - hgt), (x + arm, base - hgt), (x + arm, base)], SW, SH)
            ay = base - hgt * 0.72
            m |= poly([(x0, ay - arm), (x1, ay - arm), (x1, ay + arm), (x0, ay + arm)], SW, SH)
        elif kind == "round":
            m |= poly([(x0, base), (x0, base - hgt + wdt / 2), (x1, base - hgt + wdt / 2), (x1, base)], SW, SH)
            m |= ellipse(x, base - hgt + wdt / 2, wdt / 2, wdt / 2, SW, SH)
        else:  # slab, leaning
            lean = wdt * 0.15
            m |= poly([(x0, base), (x0 + lean, base - hgt), (x1 + lean, base - hgt + 2), (x1, base)], SW, SH)
        # Chips and cracks.
        for _ in range(max(1, wdt // 6)):
            cx = rng.uniform(x0, x1)
            cy = base - hgt * rng.uniform(0.6, 1.0)
            m &= ~ellipse(cx, cy, 1.0, 1.0, SW, SH) if rng.random() < 0.5 else m
        m = despeckle(m)
        big = hgt > 20
        c[m] = C("sl1") if big else C("sl0")
        lit = m & (shift(~m, -1, 0) | shift(~m, 0, 1))
        c[lit] = C("sl3") if big else C("sl2")
        shade = m & (shift(~m, 1, 0) | shift(~m, 0, -1)) & ~lit
        c[shade] = C("ink3") if big else C("ink2")
        if big:
            body = m & ~lit & ~shade
            tex = periodic_noise(SH, SW, 40, 30, 2, seed)
            c[body & (tex > 0.62) & (self.B < 0.5)] = C("sl2")
            c[body & (tex < 0.3) & (self.B < 0.5)] = C("sl0")
            crack = line([(x - wdt * 0.1, base - hgt * 0.85), (x + 1, base - hgt * 0.6), (x - 2, base - hgt * 0.45)],
                         SW, SH) & body
            c[crack] = C("ink2")
        if ivy:
            # Autumn ivy climbing from the foot: rust and ochre leaves.
            for _ in range(int(wdt * hgt / 18) + 3):
                lx = rng.uniform(x0 - 1, x1 + 1)
                ly = base - abs(rng.normal(0, hgt * 0.35))
                xi, yi = int(lx), int(ly)
                if 0 <= xi < SW - 1 and 0 <= yi < SH - 1:
                    col = rng.choice([C("ru1"), C("ru2"), C("ru1"), C("oc2"), C("ru0")])
                    c[yi, xi] = col
                    if big and rng.random() < 0.7:
                        c[yi, xi + 1] = C("ru0") if col != C("ru0") else C("ru1")
                        c[yi + 1, xi] = C("ru0")
        return m

    def grass_blades(self):
        """Every blade of grass on the slope, far to near."""
        rng = np.random.default_rng(77)
        blades = []
        for x in np.arange(-4, SW + 4, 1.0):
            ridge = float(slope(max(0, min(SW - 1, x))))
            for k in range(int(rng.integers(2, 4))):
                depth = rng.uniform(0, 1) ** 1.6 * (SH - ridge + 4)
                base = ridge + depth
                near = min(1.0, depth / 60)
                hgt = rng.uniform(3, 9) * (1 + 1.2 * near) * (1.3 if depth < 6 else 1)
                blades.append(dict(x=x + rng.uniform(-0.5, 0.5), base=base, h=hgt, near=near, depth=depth,
                                   lean=rng.uniform(0.15, 0.6), ph=rng.uniform(0, 0.25),
                                   tone=int(rng.integers(0, 3))))
        blades.sort(key=lambda b: b["base"])
        return blades

    def ground_mask(self):
        return self.yy >= slope(self.xx)[0][None, :] if False else self.yy >= slope(np.arange(SW))[None, :]


# -- seasons -------------------------------------------------------------------------
# The scene as drawn is autumn: rust leaves, ochre grass. The other three are
# the same graveyard with the tree, the grass and what falls from the tree
# changed; everything else (stones, ruins, sky, fire) stays. Only the layers
# that change are written again, as tree-spring.png and so on.
SEASONS = ("autumn", "winter", "spring", "summer")
SEASON_LAYERS = ("tree", "ground", "front")
GRASS_SWAP = {
    "autumn": {},
    # Frost-bitten: the grass bleaches to taupe and bone.
    "winter": {"oc1": "ck2", "oc2": "tp0", "oc3": "tp1", "oc4": "tp2"},
    # New grass, olive like moss, no gold left.
    "spring": {"oc1": "ol1", "oc2": "ol2", "oc3": "ol3", "oc4": "ol4"},
    # Full and green, the tips already drying in the sun.
    "summer": {"oc1": "ol1", "oc2": "ol2", "oc3": "ol3", "oc4": "oc3"},
}
# What falls from the tree: (colours of the leaf sheet's two tones, how many).
FALLING = {"autumn": (("ru1", "ru2"), 9), "winter": (None, 0),
           "spring": (("cr0", "cr2"), 12), "summer": (("ol2", "ol3"), 4)}


def swap_lut(pairs):
    lut = np.arange(256, dtype=np.uint8)
    for a, b in pairs.items():
        lut[C(a)] = C(b)
    return lut


def season_tree(tree, season):
    """The autumn tree's rust foliage in another season's colours."""
    if season == "autumn":
        return tree
    out = tree.copy()
    leaf = np.isin(tree, [C(n) for n in ("ru0", "ru1", "ru2", "ru3")])
    h, w = tree.shape
    if season == "winter":
        # Bare, but for a few dead leaves that hang on into the cold.
        rng = np.random.default_rng(23)
        out[leaf & (rng.random((h, w)) > 0.015)] = CLEAR
        out[(out != CLEAR) & leaf] = C("ru0")
        return out
    if season == "summer":
        return swap_lut({"ru0": "ol0", "ru1": "ol1", "ru2": "ol2", "ru3": "ol3"})[tree]
    # Spring: blossom in clumps, among fresh leaves.
    n = periodic_noise(h, w, 24, 12, 2, 61)
    blossom = leaf & (n > 0.4)
    out[leaf] = swap_lut({"ru0": "ol0", "ru1": "ol1", "ru2": "ol2", "ru3": "ol3"})[tree][leaf]
    out[blossom] = swap_lut({"ru0": "tp1", "ru1": "cr0", "ru2": "cr1", "ru3": "cr2"})[tree][blossom]
    return out


# -- layer assembly -------------------------------------------------------------------

def grass_frame(world, blades, t, ymin, ymax, props=(), lut=None):
    """Draw the blades whose base lies in [ymin, ymax) for wind phase t (0..1),
    far to near, with props (base y, sprite) painted in their place."""
    c = np.full((SH, SW), CLEAR, np.uint8)
    cuts = sorted((p for p in props if ymin <= p[0] < ymax), key=lambda p: p[0])
    bands = [ymin] + [p[0] for p in cuts] + [ymax]
    for k in range(len(bands) - 1):
        im = Image.new("P", (SW, SH), CLEAR)
        d = ImageDraw.Draw(im)
        for b in blades:
            if not (bands[k] <= b["base"] < bands[k + 1]):
                continue
            draw_blade(d, b, t)
        g = np.asarray(im, np.uint8)
        if lut is not None:
            g = lut[g]
        c[g != CLEAR] = g[g != CLEAR]
        if k < len(cuts):
            spr = cuts[k][1]
            c[spr != CLEAR] = spr[spr != CLEAR]
    return c


def draw_blade(d, b, t):
    if True:
        x, y, hgt = b["x"], b["base"], b["h"]
        gust = 0.5 + 0.5 * math.sin(2 * math.pi * (t - x / 260 + b["ph"]))
        bend = (b["lean"] + 0.9 * gust) * hgt * 0.45
        mid = (x + bend * 0.35, y - hgt * 0.55)
        tip = (x + bend, y - hgt + abs(bend) * 0.25)
        near, tone, depth = b["near"], b["tone"], b["depth"]
        if depth < 7:              # the ridge catches the moon
            body, top = [C("oc1"), C("oc2"), C("oc2")][tone], [C("oc2"), C("oc3"), C("oc4")][tone]
        elif near < 0.5:           # the slope in shadow
            body, top = [C("ink3"), C("oc0"), C("oc0")][tone], [C("oc0"), C("oc1"), C("oc2")][tone]
        else:                      # tall near grass, lit tips
            body, top = [C("oc0"), C("oc0"), C("oc1")][tone], [C("oc1"), C("oc2"), C("oc3")][tone]
        d.line([(round(x), round(y)), (round(mid[0]), round(mid[1]))], fill=int(body), width=1)
        d.line([(round(mid[0]), round(mid[1])), (round(tip[0]), round(tip[1]))], fill=int(top), width=1)


def ground_fill(world, ymin, ymax):
    """The dark earth under the grass, with a dithered ochre sheen near the ridge."""
    c = np.full((SH, SW), CLEAR, np.uint8)
    ridge = slope(np.arange(SW))[None, :]
    g = (world.yy >= ridge) & (world.yy >= ymin) & (world.yy < ymax)
    depth = world.yy - ridge
    v = np.clip(1 - depth / 26, 0, 1)
    col = ramp(v, [C("ink2"), C("oc0"), C("oc1")], sharp=1.6)
    c[g] = col[g]
    return c


def build_layers(day=False, tod=None, season="autumn"):
    tod = tod or ("day" if day else "night")
    if tod in ("dusk", "dawn"):
        lay = build_layers(True, season=season)
        w = World(day=True)
        L = {k: (twilight(v, tod) if v is not None else v) for k, v in lay["L"].items()}
        L["sky"] = w.twilight_sky(tod)
        L["moon"] = w.twilight_sun(tod)
        if tod == "dusk":
            # The first stars, high up where the sky has gone dark.
            st, _ = World().stars()
            st[int(SH * 0.22):] = CLEAR
            L["stars"] = st
        lay["L"] = L
        lay["ground"] = [twilight(g, tod) for g in lay["ground"]]
        lay["front"] = [twilight(g, tod) for g in lay["front"]]
        # The candles burn through both; at dusk the ruins' windows light up too.
        w.ruins()
        lay["flames"], lay["embers"] = lights(w, lay["stones"], tod == "dawn")
        # Candlelight shows once the sun is low: full at dusk, faint at dawn.
        pools = light_pools(lay["flames"], 1.0 if tod == "dusk" else 0.6)
        lay["ground"] = [candlelight(g, pools) for g in lay["ground"]]
        lay["front"] = [candlelight(g, pools) for g in lay["front"]]
        return lay
    day = tod == "day"
    w = World(day=day)
    L = {}
    L["sky"] = w.sky()
    if day:
        L["stars"], sparkles = np.full((SH, SW), CLEAR, np.uint8), []
        L["moon"] = w.sun()
        L["ruins"] = w.ruins()
        L["fog_far"] = w.fog(138, 182, 51, [C("sl5"), C("cr0"), C("cr0"), C("cr1")], 0.62)
        L["pines_far"] = w.pines(186, 22, 3, C("sl3"), C("sl4"))
        L["fog_mid"] = w.fog(166, 212, 52, [C("sl4"), C("sl5"), C("cr0"), C("cr1")], 0.58)
        L["pines_near"] = w.pines(214, 28, 8, C("sl1"), C("sl2"), spread=1.3)
    else:
        L["stars"], sparkles = w.stars()
        L["moon"] = w.moon()
        L["ruins"] = w.ruins()
        L["fog_far"] = w.fog(138, 182, 51, [C("sl0"), C("sl1"), C("sl2"), C("sl3")], 0.62)
        L["pines_far"] = w.pines(186, 22, 3, C("sl0"), C("sl1"))
        L["fog_mid"] = w.fog(166, 212, 52, [C("sl1"), C("sl2"), C("sl3"), C("sl4")], 0.58)
        L["pines_near"] = w.pines(214, 28, 8, C("ink3"), C("sl0"), spread=1.3)
    L["clouds"] = w.clouds("high")
    L["streak"] = w.clouds("streak")
    L["scud"] = w.clouds("scud")
    L["tree"] = season_tree(w.tree(), season)
    if day:
        L["tree"] = lift(L["tree"])

    # Ground, split at the reaper's feet so grass lower on the screen grows in front of him.
    feet = float(slope(REAPER_X)) + 3
    blades = w.grass_blades()
    stones = w.stones()
    back_static = ground_fill(w, 0, SH)
    back_static = swap_lut({k: v for k, v in GRASS_SWAP[season].items() if k == "oc1"})[back_static]
    props = []
    for i, (kind, x, base, wd, hg, ivy) in enumerate(stones):
        spr = np.full((SH, SW), CLEAR, np.uint8)
        w.stone(spr, kind, x, base, wd, hg, ivy, 100 + i)
        props.append((base, spr))
    ground, front = [], []
    for f in range(GRASS_FRAMES):
        t = f / GRASS_FRAMES
        g = back_static.copy()
        grass = swap_lut(GRASS_SWAP[season])
        gb = grass_frame(w, blades, t, 0, feet, props, grass)
        g[gb != CLEAR] = gb[gb != CLEAR]
        ground.append(g)
        front.append(grass_frame(w, blades, t, feet, SH + 40, props, grass))
    if day:
        ground = [lift(g) for g in ground]
        front = [lift(g) for g in front]
    flames, embers = lights(w, stones, day)
    if not day:
        pools = light_pools(flames)
        ground = [candlelight(moonlit(g), pools) for g in ground]
        front = [candlelight(moonlit(g), pools) for g in front]
        L["tree"] = candlelight(moonlit(L["tree"]), pools)
    layers = dict(L=L, ground=ground, front=front, sparkles=sparkles, feet=feet, stones=stones,
                  leaf_spots=w.leaf_spots, birds=birds() if day else [], flames=flames, embers=embers)
    return layers


# -- fire: grave candles, firelight in the ruins, rising embers ------------------------

def jround(v):
    """Round half up, as JavaScript's Math.round does, so QML lands on the same pixel."""
    return math.floor(v + 0.5)


FLAME_SEQ = 24   # every flame steps through 24 looks at 12 fps, out of step with its neighbours
# A candle flame, five rows over the wick: a=ru2 b=ru3 c=ru4 d=cr2 (the white core).
CANDLE_FLAMES = [
    ["..a..", "..b..", ".bcb.", ".cdc.", "..c.."],
    [".....", "..a..", ".abb.", ".bdc.", "..c.."],
    ["...a.", "..b..", ".bcb.", ".cdb.", "..c.."],
    ["..a..", ".ab..", ".bcb.", ".cdc.", "..c.."],
    [".....", ".....", "..b..", ".bdb.", "..c.."],
    [".a...", "..b..", ".bcb.", ".cdc.", "..c.."],
]
CANDLE_SEQ = [0, 0, 1, 2, 0, 3, 3, 0, 1, 4, 0, 2, 5, 0, 1, 0, 3, 2, 0, 4, 1, 0, 5, 2]
FLAME_KEY = {"a": "ru2", "b": "ru3", "c": "ru4", "d": "cr2", "h": "oc1", "o": "oc2"}
# Firelight deep in the ruins, glimpsed through an arch: a small flame and a
# single step of warm light on the stone either side. Nothing more.
WINDOW_FLAMES = [
    [".....", "..b..", "..c..", ".hoh.", "..h.."],
    [".....", ".....", "..c..", ".hoh.", "..h.."],
    [".....", "..a..", "..b..", ".hoh.", "..h.."],
    [".....", ".....", "..b..", "..o..", "..h.."],
]
WINDOW_SEQ = [0, 0, 1, 0, 2, 2, 0, 1, 1, 0, 3, 0, 0, 2, 1, 0, 0, 3, 1, 0, 2, 0, 1, 1]


def candle(wax, look):
    """One candle, flame look `look`, `wax` pixels of wax: 5 wide, 6 + wax tall."""
    c = np.full((6 + wax, 5), CLEAR, np.uint8)
    for y, row in enumerate(CANDLE_FLAMES[look]):
        for x, ch in enumerate(row):
            if ch != ".":
                c[y, x] = C(FLAME_KEY[ch])
    c[5, 2] = C("ink0")                                    # the wick
    for y in range(6, 6 + wax):
        c[y, 1], c[y, 2], c[y, 3] = C("cr1"), C("cr0"), C("tp1")
    c[6, 1], c[6, 3] = C("cr2"), C("cr0")                  # the lit rim
    if wax > 3:
        c[7, 3] = C("cr1")                                 # a drip
    c[5 + wax, 1:4] = C("tp0")
    return c


def flame_sheets():
    """{kind: (sheet, w, h, frames, seq)}. Each sheet is a row of frames."""
    out = {}
    single = [candle(4, i) for i in range(len(CANDLE_FLAMES))]
    out["candle"] = (np.hstack(single), 5, 10, len(single), CANDLE_SEQ)
    # Three candles, tall in the middle, each flickering on its own.
    cells = []
    for i in range(FLAME_SEQ):
        cell = np.full((15, 13), CLEAR, np.uint8)
        for j, (x0, wax) in enumerate(((0, 5), (4, 9), (8, 3))):
            spr = candle(wax, CANDLE_SEQ[(i + 7 * j + 3 * (j == 2)) % FLAME_SEQ])
            stamp(cell, spr, x0, 15 - spr.shape[0])
        cells.append(cell)
    out["candles"] = (np.hstack(cells), 13, 15, FLAME_SEQ, list(range(FLAME_SEQ)))
    win = []
    for rows in WINDOW_FLAMES:
        cell = np.full((5, 5), CLEAR, np.uint8)
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch != ".":
                    cell[y, x] = C(FLAME_KEY[ch])
        win.append(cell)
    out["window"] = (np.hstack(win), 5, 5, len(win), WINDOW_SEQ)
    return out


def lights(w, stones, day):
    """Where the fires burn, and the embers they give off."""
    ridge = w.ruins_ridge
    flames = []
    if not day:
        # Firelight through three of the cathedral's arches.
        for cx, bottom in ((345, 14), (383, 6), (311, 0)):
            flames.append({"kind": "window", "x": cx - 2, "y": int(ridge[cx] - bottom) - 5,
                           "after": "ruins", "depth": DEPTH["ruins"], "phase": len(flames) * 5})
    near = {x: (base, wdt, hgt) for kind, x, base, wdt, hgt, ivy in stones}
    # A cluster at the foot of the slab on the slope, one by the far cross,
    # three on the near slab's top.
    b262 = near[262][0]
    flames.append({"kind": "candles", "x": 262 - 4 - 13, "y": int(b262) - 15 + 1, "after": "ground",
                   "depth": DEPTH["ground"], "phase": 0})
    b300 = near[300][0]
    flames.append({"kind": "candle", "x": 300 + 4, "y": int(b300) - 10 + 1, "after": "ground",
                   "depth": DEPTH["ground"], "phase": 9})
    b74, _, h74 = near[74]
    flames.append({"kind": "candles", "x": 74 - 6, "y": int(b74 - h74) - 15 + 2, "after": "front",
                   "depth": DEPTH["front"], "phase": 13})
    # Embers lifting off the candle clusters, a few at a time.
    rng = np.random.default_rng(61)
    embers = []
    for f in flames:
        if f["kind"] != "candles":
            continue
        for i in range(5):
            embers.append({"x0": float(f["x"] + rng.choice([2, 6, 10])), "y0": float(f["y"] + 2),
                           "rise": float(rng.uniform(16, 30)), "sway": float(rng.uniform(1.5, 3.5)),
                           "cycles": int(rng.choice([4, 6, 8])), "phase": float(rng.uniform(0, 1)),
                           "depth": f["depth"], "after": f["after"]})
    return flames, embers


EMBER_COLS = ["ru4", "ru3", "ru1"]


# Keepsakes: what the graveyard gains as the reaper gets to know you
# (Bond.qml). Small flowers on the graves, marigold, poppy, pale and rust, and
# candles left for each hourglass that ran out. Only the places are fixed
# here; how many show, and in what order, is each computer's own.
FLOWERS = [
    [".....", ".f.f.", "..g..", ".f.f.", "..s..", "..s..", ".ss.."],   # pale bloom
    [".....", ".d.d.", ".ded.", "..d..", "..s..", ".s.s.", "..s.."],   # poppy
    ["g....", "fg.g.", ".sfgf", ".s.f.", ".s.s.", "..ss.", "..s.."],   # pale, two heads
    [".....", ".bab.", ".ada.", ".bab.", "..s..", ".ss..", "..s.."],   # rust and gold
]
FLOWER_KEY = {"a": "oc4", "b": "ru2", "d": "ru2", "e": "ink0", "f": "cr1", "g": "cr2", "s": "ink3"}


def flower_sheet():
    """The flowers side by side, 7 wide each: every head gets a dark rim so it
    stands off the grass."""
    cells = []
    for rows in FLOWERS:
        cell = np.full((8, 7), CLEAR, np.uint8)
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch != ".":
                    cell[y + 1, x + 1] = C(FLOWER_KEY[ch])
        head = (cell != CLEAR) & (cell != C("ink3"))
        rim = neighbours4(head) & (cell == CLEAR)
        cell[rim] = C("ink1")
        cells.append(cell)
    return np.hstack(cells)


# The lantern he lights when you're up past your usual hour: an iron frame
# and a small flame behind the glass, set in the grass by his feet.
LANTERN = [
    "..k..",
    ".k.k.",
    "kkkkk",
    "k...k",
    "k...k",
    "k...k",
    "kkkkk",
    ".kkk.",
]
LANTERN_FLAMES = [
    ["...", ".b.", "bcb", "cdc"],
    [".a.", ".b.", "bcb", "cdc"],
    ["...", "..b", ".cb", "cdc"],
    ["...", ".b.", "bcb", "ccc"],
    ["...", "b..", "bc.", "cdc"],
]
LANTERN_SEQ = [0, 0, 1, 0, 2, 0, 0, 3, 1, 0, 4, 0, 0, 1, 3, 0, 2, 0, 0, 4, 1, 0, 3, 0]


def lantern_sheet():
    cells = []
    for rows in LANTERN_FLAMES:
        cell = np.full((8, 5), CLEAR, np.uint8)
        for y, row in enumerate(LANTERN):
            for x, ch in enumerate(row):
                if ch == "k":
                    cell[y, x] = C("ink0")
        cell[2, 1:4] = C("ink3")                  # the lid's worn edge
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch != ".":
                    cell[y + 3, x + 1] = C(FLAME_KEY[ch])
        cells.append(cell)
    return np.hstack(cells)


# Snow for December and the first days of January: a few dozen flakes, single
# pixels, slow and far behind the pines, quicker and brighter in front of the
# tree, and a handful near the glass. Each falls a whole number of times per
# loop so the loop still closes.
SNOW_BANDS = [  # (count, after, depth, speed px/s, size, colour index)
    (44, "pines-far", DEPTH["pines_far"], 9, 1, 0),
    (40, "tree", DEPTH["tree"], 15, 1, 1),
    (12, "front", DEPTH["front"], 24, 2, 2),
]


def snowfall():
    rng = np.random.default_rng(97)
    loop_s = LOOP / FPS
    flakes = []
    for count, after, depth, speed, size, col in SNOW_BANDS:
        for _ in range(count):
            cycles = max(1, int(round(loop_s * speed * rng.uniform(0.8, 1.2) / (SH + 10))))
            flakes.append({"x0": float(rng.uniform(-10, SW)), "drift": float(rng.uniform(4, 16)),
                           "sway": float(rng.uniform(0.5, 2.5)), "cycles": cycles,
                           "phase": float(rng.uniform(0, 1)), "after": after, "depth": depth,
                           "size": size, "col": col})
    return flakes


# Rain, only when the real weather says so (Weather.qml): slanted streaks in
# three depths, longer and faster the nearer they are, the way a drop smears
# across one frame. The middle band lands on the ridge and splashes; the near
# band falls past the glass. Each drop falls a whole number of times a loop.
RAIN_BANDS = [  # (count, after, depth, speed px/s, length, colour index, lands)
    (110, "pines-far", DEPTH["pines_far"], 110, 3, 0, False),
    (70, "tree", DEPTH["tree"], 160, 5, 1, True),
    (24, "front", DEPTH["front"], 230, 8, 2, False),
]
RAIN_WIND = 0.22   # sideways per pixel fallen
BAYER4_RAW = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]])


def rainfall():
    rng = np.random.default_rng(131)
    loop_s = LOOP / FPS
    drops = []
    for count, after, depth, speed, length, col, lands in RAIN_BANDS:
        for _ in range(count):
            x0 = float(rng.uniform(-40, SW))
            land = float(slope(x0 + RAIN_WIND * 150)) if lands else SH + 10
            cycles = max(1, int(round(loop_s * speed * rng.uniform(0.85, 1.15) / (land + 12))))
            drops.append({"x0": x0, "land": round(land, 1), "cycles": cycles, "phase": float(rng.uniform(0, 1)),
                          "after": after, "depth": depth, "len": length, "col": col, "lands": lands})
    return drops


# The overcast: an ordered-dither veil laid over the sky when it rains, snows
# or fogs, one 4x4 tile in the palette's own ink, an eighth or a quarter
# covered. No blending, so the sky keeps to the palette.
VEIL_INK = {"night": "ink1", "day": "sl2", "dusk": "ink3", "dawn": "sl1"}
# Lightning lights the sky behind everything for a frame: the same dither in a
# pale ink, so the ruins and the pines stand black against it.
FLASH_INK = {"night": "sl4", "day": "cr2", "dusk": "cr1", "dawn": "cr2"}


# Lightning itself: three forked bolts, one pixel wide, stepping down the sky
# in jags the way a real strike does (long leaders, sudden kinks, short
# branches that give out), bright at the core with a darker edge on one side
# so they read on a pale sky too. They strike behind the ruins, so the hills
# stand against them.
BOLT_W, BOLT_N = 48, 3
BOLT_EDGE = {"night": "sl3", "day": "sl2", "dusk": "tp0", "dawn": "sl2"}


def bolt_sheet(height, tod):
    rng = np.random.default_rng(141)
    sheet = np.full((height, BOLT_W * BOLT_N), CLEAR, np.uint8)
    core, edge = C("cr2"), C(BOLT_EDGE[tod])

    def seg(x0, y0, x1, y1):
        """The pixels of a straight run, one per row, no doubled corners."""
        n = max(1, abs(y1 - y0))
        return [(round(x0 + (x1 - x0) * i / n), y0 + i) for i in range(n + 1)]

    def path(x, y, rows, spread, runs):
        pts = []
        while rows > 0 and y < height:
            n = min(rows, int(rng.integers(*runs)))
            dx = int(rng.integers(-spread, spread + 1))
            if dx == 0:
                dx = int(rng.choice([-1, 1]))
            run = seg(x, y, x + dx, y + n)
            pts += run if not pts else run[1:]
            x, y, rows = x + dx, y + n, rows - n
        return pts

    def put(b, pts, ink, keep=lambda i: True):
        for i, (px, py) in enumerate(pts):
            if 1 <= px < BOLT_W - 1 and 0 <= py < height and keep(i):
                sheet[py, b * BOLT_W + px] = ink

    for b in range(BOLT_N):
        main = path(BOLT_W // 2 + int(rng.integers(-4, 5)), 0, height, 5, (5, 16))
        put(b, main, core)
        # The leader is two pixels thick high up, where the strike is
        # brightest, and thins to one as it nears the hills.
        put(b, [(x + 1, y) for x, y in main], core, keep=lambda i, L=len(main): i < L * 0.7)
        # A darker pixel beside each step the core takes sideways, so the
        # jags read as weight and the bolt holds on a pale sky.
        for (ax, ay), (bx, by) in zip(main, main[1:]):
            if bx != ax:
                q = b * BOLT_W + min(ax, bx) - 1 if bx > ax else b * BOLT_W + max(ax, bx) + 2
                if by < height and 0 <= q - b * BOLT_W < BOLT_W and sheet[by, q] == CLEAR:
                    sheet[by, q] = edge
        # Branches: off the upper two thirds, leaning out, giving out in gaps.
        for _ in range(int(rng.integers(2, 4))):
            i = int(rng.integers(len(main) // 8, len(main) * 2 // 3))
            px, py = main[i]
            side = int(rng.choice([-1, 1]))
            rows = int(rng.integers(14, 34))
            br = []
            x, y = px, py
            while rows > 0:
                n = min(rows, int(rng.integers(3, 8)))
                dx = side * int(rng.integers(1, 5))
                run = seg(x, y, x + dx, y + n)
                br += run[1:]
                x, y, rows = x + dx, y + n, rows - n
            put(b, br, edge, keep=lambda i, L=len(br): i < L * 0.6 or (i % 2 == 0 and i < L * 0.85))
            put(b, br[:2], core)
    return sheet


def bolt_spots(moon):
    """Where in the sky each bolt falls: clear of the moon or sun."""
    ys, xs = np.nonzero(moon != CLEAR)
    mx = int(xs.mean()) if len(xs) else -999
    spots = [x for x in (40, 120, 200, 280, 360, 420) if abs(x + BOLT_W // 2 - mx) > 60]
    return [spots[i] for i in (0, len(spots) // 2, len(spots) - 1)]


def veil_tile(cover, tod, ink=None):
    t = np.full((4, 4), CLEAR, np.uint8)
    t[BAYER4_RAW < cover * 16] = C((ink or VEIL_INK)[tod])
    return t


def keepsakes(stones, flames):
    """Where candles and flowers can go: at the feet of the graves on the
    slope and in the grass between them, clear of the reaper and of the
    candles already burning."""
    taken = [(f["x"] - 2, f["x"] + 15) for f in flames if f["after"] == "ground"]
    taken.append((REAPER_X - 40, REAPER_X + 38))
    free = lambda x0, x1: 8 <= x0 and x1 <= SW - 8 and all(x1 < a or x0 > b for a, b in taken)
    candles, flowers = [], []
    rng = np.random.default_rng(83)
    for kind, x, base, wdt, hgt, ivy in stones:
        if hgt > 20:            # the big near ones stand in front of everything
            continue
        cx, fx = int(x + wdt // 2 + 1), int(x - wdt // 2 - 6)
        if free(cx, cx + 5):
            candles.append({"x": cx, "y": int(slope(cx + 2)) - 6 + int(rng.integers(0, 3))})
            taken.append((cx, cx + 5))
        if free(fx, fx + 5):
            flowers.append({"x": fx, "y": int(slope(fx + 2)) - 3 + int(rng.integers(0, 3))})
            taken.append((fx, fx + 5))
    # And out in the grass, a step or two down the slope.
    for x in range(20, SW - 20, 11):
        x = int(x + rng.integers(-3, 4))
        if not free(x, x + 5):
            continue
        down = int(rng.integers(3, 12))
        spot = {"x": x, "y": int(slope(x + 2)) + down - (6 if len(candles) <= len(flowers) else 3)}
        (candles if len(candles) <= len(flowers) else flowers).append(spot)
        taken.append((x, x + 5))
    return {"candles": candles, "flowers": flowers, "after": "ground", "depth": DEPTH["ground"],
            "flower": {"w": 7, "h": 8, "kinds": len(FLOWERS)}}




def ember_pos(e, frame):
    """An ember's pixel and colour at a loop frame, or None while it's out."""
    t = (frame / LOOP * e["cycles"] + e["phase"]) % 1.0
    if t >= 0.7:
        return None
    u = t / 0.7
    x = e["x0"] + e["sway"] * math.sin(2 * math.pi * (u * 1.5 + e["phase"]))
    y = e["y0"] - e["rise"] * u
    return jround(x), jround(y), EMBER_COLS[0 if u < 0.35 else 1 if u < 0.7 else 2]


def crop_rows(frames):
    """Trim transparent rows top and bottom (shared across frames)."""
    any_ = np.zeros(frames[0].shape, bool)
    for f in frames:
        any_ |= f != CLEAR
    rows = np.nonzero(any_.any(axis=1))[0]
    if len(rows) == 0:
        return 0, frames
    y0, y1 = rows[0], rows[-1] + 1
    return int(y0), [f[y0:y1] for f in frames]


LEAF_SHEET = None


def leaf_sheet(season="autumn"):
    """A falling leaf (a petal in spring) in four turns: broad, edge-on, broad flipped, edge-on."""
    tones = FALLING[season][0] or ("ru1", "ru2")
    a = [["0110", "1221", "0110"], ["0000", "1111", "0000"], ["0011", "0121", "1100"], ["0100", "0110", "0010"]]
    cells = []
    for g in a:
        cell = np.full((3, 4), CLEAR, np.uint8)
        for y, row in enumerate(g):
            for x, ch in enumerate(row):
                if ch == "1":
                    cell[y, x] = C(tones[0])
                elif ch == "2":
                    cell[y, x] = C(tones[1])
        cells.append(cell)
    return np.hstack(cells)


def leaves(spots, n=9):
    """Falling leaves: each loops a whole number of times per 16 s."""
    rng = np.random.default_rng(19)
    out = []
    for k in range(n):
        sx, sy = spots[int(rng.integers(0, len(spots)))]
        out.append({"x0": float(sx), "y0": float(sy), "drift": float(rng.uniform(140, 300)),
                    "fall": float(rng.uniform(70, 120)), "sway": float(rng.uniform(4, 10)),
                    "cycles": int(rng.choice([1, 1, 2])), "phase": float(rng.random()),
                    "spin": int(rng.choice([2, 3, 4]))})
    return out


BIRD_W, BIRD_H, BIRD_FRAMES = 7, 4, 4


def bird_sheet():
    """A crow far off, flying right, in four wingbeats: up, level, down, level."""
    g = [["1.....1", ".1...1.", "..122..", "......."],
         [".......", "11...11", "..122..", "......."],
         [".......", ".......", ".11221.", "1.....1"],
         [".......", "11...11", "..122..", "......."]]
    cells = []
    for rows in g:
        cell = np.full((BIRD_H, BIRD_W), CLEAR, np.uint8)
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch != ".":
                    cell[y, x] = C("ink1") if ch == "1" else C("ink0")
        cells.append(cell)
    return np.hstack(cells)


def birds():
    """Crows crossing the sky now and then: a loose flock of three and two
    strays. Each crosses once per 16 s loop and is off screen half the time."""
    rng = np.random.default_rng(23)
    out = []
    for (y0, dy, phase, left, n) in ((58, -6, 0.05, False, 3), (88, 4, 0.55, True, 1), (40, 2, 0.8, False, 1)):
        for k in range(n):
            out.append({"x0": -40.0 - 9 * k, "y0": float(y0 + 4 * k * (1 if k % 2 else -1) * 0.5 + 3 * k),
                        "dx": float(2 * SW + 80), "dy": float(dy), "bob": float(rng.uniform(1, 2.5)),
                        "phase": float((phase + 0.012 * k) % 1), "left": bool(left),
                        "flap": int(rng.choice([6, 8])), "glide": float(rng.uniform(0.3, 0.6))})
    return out


def bird_pos(b, frame):
    """Where a bird is at a loop frame, its wingbeat, and whether it's on screen."""
    t = (frame / LOOP + b["phase"]) % 1.0
    x = b["x0"] + b["dx"] * t
    if b["left"]:
        x = SW - x
    y = b["y0"] + b["dy"] * t + b["bob"] * math.sin(2 * math.pi * t * 5)
    secs = frame / FPS
    # Flap for a while, then glide with wings level.
    beat = int(secs * b["flap"]) % BIRD_FRAMES
    gliding = ((secs / 2 + b["phase"]) % 1.0) < b["glide"]
    return round(x), round(y), 1 if gliding else beat, -BIRD_W < x < SW


def leaf_pos(lf, frame):
    """Position and turn of a leaf at a loop frame (0..LOOP)."""
    t = (frame / LOOP * lf["cycles"] + lf["phase"]) % 1.0
    x = lf["x0"] + lf["drift"] * t + lf["sway"] * math.sin(2 * math.pi * t * 3)
    y = lf["y0"] + lf["fall"] * t + 4 * math.sin(2 * math.pi * t * 2)
    turn = int(t * lf["spin"] * 4 * 4) % 4
    alive = t < 0.97
    return round(x), round(y), turn, alive


# -- composition: what the desktop draws, done here for stills, reels and other art -----

class Composer:
    def __init__(self, day=False, tod=None, season="autumn"):
        self.tod = tod or ("day" if day else "night")
        self.day = self.tod != "night"
        self.season = season
        self.lay = build_layers(tod=self.tod, season=season)
        self.bird = bird_sheet()
        self.sparkle = World.sparkle_sheet()
        self.leaf = leaf_sheet(season)
        self.leaves = leaves(self.lay["leaf_spots"], FALLING[season][1])
        self.fire = flame_sheets()
        self.reaper = {m: [reaper_sprite.build(m, i) for i in range(n)] for m, (n, _) in reaper_sprite.MOODS.items()}

    def frame(self, f, parallax=0.0, mood="idle", view=True, drop=()):
        L = self.lay["L"]
        c = np.full((SH, SW), C({"night": "ink1", "day": "sl4", "dusk": "tp0", "dawn": "sl3"}[self.tod]), np.uint8)

        def off(name):
            return -math.floor(parallax * DEPTH.get(name, 0) / 2 + 0.5)

        def at(depth):
            return -math.floor(parallax * depth / 2 + 0.5)

        def paste(layer, name, dy=0, scroll=0):
            dx = off(name)
            if scroll:
                strip = layer
                wtile = strip.shape[1]
                s = math.floor(scroll) % wtile
                tiled = np.hstack([strip, strip])[:, s:s + SW]
                stamp(c, tiled, dx, dy)
            else:
                stamp(c, layer, dx, dy)

        if "sky" not in drop:
            paste(L["sky"], "sky")
        paste(L["stars"], "stars")
        for sp in self.lay["sparkles"]:
            k = int((f / LOOP * 2 + sp["phase"]) * 10) % 10
            k = k if k < 5 else 0
            cell = self.sparkle[:, k * 7:(k + 1) * 7]
            stamp(c, cell, sp["x"] - 3 + off("stars"), sp["y"] - 3)
        paste(L["clouds"], "clouds", scroll=f * SCROLL["clouds"] / FPS)
        paste(L["moon"], "moon")
        paste(L["streak"], "clouds", scroll=f * SCROLL["streak"] / FPS)
        paste(L["scud"], "scud", scroll=f * SCROLL["scud"] / FPS)
        for b in self.lay["birds"]:
            x, y, beat, on = bird_pos(b, f)
            if on:
                cell = self.bird[:, beat * BIRD_W:(beat + 1) * BIRD_W]
                stamp(c, cell[:, ::-1] if b["left"] else cell, x + off("clouds"), y)
        paste(L["ruins"], "ruins")
        self.fires(c, f, "ruins", at)
        paste(L["fog_far"], "fog_far", scroll=f * SCROLL["fog_far"] / FPS)
        paste(L["pines_far"], "pines_far")
        paste(L["fog_mid"], "fog_mid", scroll=f * SCROLL["fog_mid"] / FPS)
        paste(L["pines_near"], "pines_near")
        gi = (f * 8 // FPS) % GRASS_FRAMES
        paste(self.lay["ground"][gi], "ground")
        if "reaper" not in drop:
            n, fps = reaper_sprite.MOODS[mood]
            ri = (f * fps // FPS) % n
            spr = self.reaper[mood][ri]
            stamp(c, spr, REAPER_X - reaper_sprite.BX + off("reaper"),
                  round(self.lay["feet"]) - reaper_sprite.GROUND + 1)
        self.fires(c, f, "ground", at)
        paste(L["tree"], "tree")
        paste(self.lay["front"][gi], "front")
        self.fires(c, f, "front", at)
        for lf in self.leaves:
            x, y, turn, alive = leaf_pos(lf, f)
            if alive:
                stamp(c, self.leaf[:, turn * 4:(turn + 1) * 4], x + off("leaves"), y)
        return c[:, MARGIN:MARGIN + VW] if view else c

    def fires(self, c, f, after, off):  # off(depth) -> x shift
        """The flames and embers that sit just above layer `after`."""
        for fl in self.lay["flames"]:
            if fl["after"] != after:
                continue
            sheet, w, h, n, seq = self.fire[fl["kind"]]
            look = seq[(f + fl["phase"]) % len(seq)]
            stamp(c, sheet[:, look * w:(look + 1) * w], fl["x"] + off(fl["depth"]), fl["y"])
        for e in self.lay["embers"]:
            if e["after"] != after:
                continue
            p = ember_pos(e, f)
            if p:
                x, y, col = p
                x += off(e["depth"])
                if 0 <= y < SH and 0 <= x < SW:
                    c[y, x] = C(col)


SCENE_DIRS = {"night": "scene", "day": "scene-day", "dusk": "scene-dusk", "dawn": "scene-dawn"}


def write_layers(day=False, tod=None):
    tod = tod or ("day" if day else "night")
    day = tod != "night"
    dest = ROOT / "packages/reaper-os-desktop" / SCENE_DIRS[tod]
    dest.mkdir(parents=True, exist_ok=True)
    for old in dest.glob("*.png"):
        old.unlink()
    comp = Composer(tod=tod)
    lay, L = comp.lay, comp.lay["L"]
    meta = {"width": SW, "height": SH, "visible": VW, "fps": FPS, "loop": LOOP, "layers": []}

    def save(name, arr, depth_key, scroll=0.0, frames=1, fps=0):
        y0, (arr,) = crop_rows([arr]) if frames == 1 else (0, [arr])
        to_png(arr).save(dest / f"{name}.png", optimize=True)
        meta["layers"].append({"name": name, "y": y0, "w": int(arr.shape[1] // frames), "h": int(arr.shape[0]),
                               "depth": DEPTH[depth_key], "scroll": scroll, "frames": frames, "fps": fps})

    meta["mode"] = tod
    save("sky", L["sky"], "sky")
    if tod in ("night", "dusk"):
        save("stars", L["stars"], "stars")
    meta["sparkles"] = lay["sparkles"]
    to_png(comp.sparkle).save(dest / "sparkle.png")
    # Scroll speeds in art pixels per second.
    save("clouds", L["clouds"], "clouds", scroll=SCROLL["clouds"])
    save("sun" if day else "moon", L["moon"], "moon")
    save("streak", L["streak"], "clouds", scroll=SCROLL["streak"])
    save("scud", L["scud"], "scud", scroll=SCROLL["scud"])
    meta["birds"] = lay["birds"]
    meta["bird"] = {"w": BIRD_W, "h": BIRD_H, "frames": BIRD_FRAMES, "after": "streak", "depth": DEPTH["clouds"]}
    to_png(comp.bird).save(dest / "bird.png")
    save("ruins", L["ruins"], "ruins")
    save("fog-far", L["fog_far"], "fog_far", scroll=SCROLL["fog_far"])
    save("pines-far", L["pines_far"], "pines_far")
    save("fog-mid", L["fog_mid"], "fog_mid", scroll=SCROLL["fog_mid"])
    save("pines-near", L["pines_near"], "pines_near")
    y0, g = crop_rows(lay["ground"])
    to_png(np.hstack(g)).save(dest / "ground.png", optimize=True)
    meta["layers"].append({"name": "ground", "y": y0, "w": SW, "h": int(g[0].shape[0]), "depth": DEPTH["ground"],
                           "scroll": 0, "frames": GRASS_FRAMES, "fps": 8})
    meta["reaper"] = {"x": REAPER_X - reaper_sprite.BX, "y": round(lay["feet"]) - reaper_sprite.GROUND + 1,
                      "depth": DEPTH["reaper"]}
    save("tree", L["tree"], "tree")
    y0, fr = crop_rows(lay["front"])
    to_png(np.hstack(fr)).save(dest / "front.png", optimize=True)
    meta["layers"].append({"name": "front", "y": y0, "w": SW, "h": int(fr[0].shape[0]), "depth": DEPTH["front"],
                           "scroll": 0, "frames": GRASS_FRAMES, "fps": 8})
    to_png(comp.leaf).save(dest / "leaf.png")
    meta["leaves"] = comp.leaves
    meta["leaves_depth"] = DEPTH["leaves"]
    # Fire: sheets per kind, where each flame burns, and the embers.
    meta["fire"] = {}
    for kind, (sheet, w, h, n, seq) in comp.fire.items():
        to_png(sheet).save(dest / f"fire-{kind}.png")
        meta["fire"][kind] = {"w": w, "h": h, "frames": n, "seq": seq}
    meta["flames"] = lay["flames"]
    meta["embers"] = lay["embers"]
    meta["keepsakes"] = keepsakes(lay["stones"], lay["flames"])
    to_png(lantern_sheet()).save(dest / "lantern.png")
    meta["snow"] = snowfall()
    meta["snow_colors"] = [PAL_HEX[n] for n in (("sl4", "sl5", "cr0") if tod == "night" else ("tp2", "cr1", "cr2"))]
    meta["rain"] = rainfall()
    meta["rain_wind"] = RAIN_WIND
    for name, cover in (("light", 2 / 16), ("heavy", 4 / 16)):
        to_png(veil_tile(cover, tod)).save(dest / f"veil-{name}.png")
    to_png(veil_tile(0.5, tod, FLASH_INK)).save(dest / "flash.png")
    meta["veil"] = {"light": "veil-light", "heavy": "veil-heavy", "flash": "flash", "under": "ruins"}
    # Down to the far pines, which hide where it lands.
    bh = next(l["y"] for l in meta["layers"] if l["name"] == "pines-far") + 10
    to_png(bolt_sheet(bh, tod)).save(dest / "bolts.png")
    meta["bolts"] = {"w": BOLT_W, "h": bh, "n": BOLT_N, "x": bolt_spots(L["moon"]), "under": "ruins"}
    meta["rain_colors"] = [PAL_HEX[n] for n in (("sl2", "sl3", "sl5") if tod == "night" else ("sl1", "sl1", "cr0"))]
    lx = REAPER_X - 24
    meta["lantern"] = {"x": lx, "y": int(slope(lx + 2)) - 6, "w": 5, "h": 8, "frames": len(LANTERN_FLAMES),
                       "seq": LANTERN_SEQ, "after": "ground", "depth": DEPTH["reaper"]}
    sheet = flower_sheet()
    to_png(twilight(sheet, tod) if tod in TWILIGHT else sheet).save(dest / "keepsake-flower.png")
    meta["ember_colors"] = [PAL_HEX[n] for n in EMBER_COLS]
    # Order: reaper goes after "ground"; the QML reads this.
    meta["reaper_after"] = "ground"
    # The other seasons: only the tree, the grass and what falls change.
    meta["seasons"] = {}
    for season in SEASONS[1:]:
        sl = build_layers(tod=tod, season=season)
        spec = {"layers": {}, "leaves": leaves(lay["leaf_spots"], FALLING[season][1])}
        y0, (arr,) = crop_rows([sl["L"]["tree"]])
        to_png(arr).save(dest / f"tree-{season}.png", optimize=True)
        spec["layers"]["tree"] = {"file": f"tree-{season}", "y": y0, "h": int(arr.shape[0])}
        for part in ("ground", "front"):
            y0, fr = crop_rows(sl[part])
            to_png(np.hstack(fr)).save(dest / f"{part}-{season}.png", optimize=True)
            spec["layers"][part] = {"file": f"{part}-{season}", "y": y0, "h": int(fr[0].shape[0])}
        if FALLING[season][1]:
            to_png(leaf_sheet(season)).save(dest / f"leaf-{season}.png")
            spec["leaf"] = f"leaf-{season}"
        meta["seasons"][season] = spec
    (dest / "scene.json").write_text(json.dumps(meta, indent=1) + "\n")
    # A flat still for anything that can't animate.
    if tod in ("night", "day"):
        still = comp.frame(int(LOOP * 0.3))
        up(to_rgb(still), 4).save(ROOT / "packages/reaper-os-desktop" / ("wallpaper-day.png" if day else "wallpaper.png"),
                                  optimize=True)
    print("scene layers", meta["mode"])
    return comp


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "layers"
    if what == "layers":
        for tod in ("night", "day", "dusk", "dawn"):
            write_layers(tod=tod)
    elif what in ("still", "daystill", "duskstill", "dawnstill"):
        t = float(sys.argv[2]) if len(sys.argv) > 2 else 4.0
        comp = Composer(tod={"still": "night", "daystill": "day", "duskstill": "dusk", "dawnstill": "dawn"}[what])
        up(to_rgb(comp.frame(int(t * FPS) % LOOP)), 4).save("/tmp/graveyard.png")
        up(to_rgb(comp.frame(int(t * FPS) % LOOP)), 2).save("/tmp/graveyard2.png")
        print("/tmp/graveyard.png")
    elif what == "season":
        # graveyard.py season spring [night|day|dusk|dawn] [t]
        season, tod = sys.argv[2], (sys.argv[3] if len(sys.argv) > 3 else "night")
        t = float(sys.argv[4]) if len(sys.argv) > 4 else 4.0
        comp = Composer(tod=tod, season=season)
        up(to_rgb(comp.frame(int(t * FPS) % LOOP)), 2).save(f"/tmp/season-{season}-{tod}.png")
        print(f"/tmp/season-{season}-{tod}.png")
    elif what == "frames":
        out = Path(sys.argv[2])
        out.mkdir(parents=True, exist_ok=True)
        p = float(sys.argv[3]) if len(sys.argv) > 3 else 0.0
        comp = Composer()
        for f in range(LOOP):
            to_rgb(comp.frame(f, p)).save(out / f"f{f:04d}.png")


if __name__ == "__main__":
    main()
