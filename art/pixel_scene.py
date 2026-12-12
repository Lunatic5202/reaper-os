#!/usr/bin/env python3
"""Reaper OS pixel art: the reaper floating before a huge moon over a misty
graveyard, cloak swaying, embers rising, lost souls circling. Drawn at
480x270 with a fixed palette and ordered dithering, then scaled up by whole
numbers so every pixel stays crisp. Every animation loops seamlessly.

    python3 art/pixel_scene.py all        # everything below
    python3 art/pixel_scene.py wallpaper  # 1920x1080 loop -> wallpaper.mp4, still, eye spots
    python3 art/pixel_scene.py splash     # Plymouth frames (reaper only, transparent)
    python3 art/pixel_scene.py bootmenu   # 640x480 BIOS menu background
    python3 art/pixel_scene.py logo       # hand-drawn pixel icons, 16..512
    python3 art/pixel_scene.py slash      # cover the login slash cuts through, glow sprites
    python3 art/pixel_scene.py lock       # hyprlock background
    python3 art/pixel_scene.py still N    # write frame N to /tmp/pixel-N.png (4x) for a look
"""
from __future__ import annotations

import json
import math
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
W, H = 480, 270          # the pixel canvas; 4x = 1920x1080
FRAMES, FPS = 192, 12    # a 16 second loop at a pixel-art frame rate


# -- palette --------------------------------------------------------------------

PAL_HEX = {
    "void": "#050407", "ink": "#0b0910",
    # night sky, darkest to lightest
    "sky0": "#08060d", "sky1": "#110c1a", "sky2": "#1b1428", "sky3": "#2a1e3c", "sky4": "#3d2b52",
    "sky5": "#56406c",
    # moon
    "moon0": "#5e4a45", "moon1": "#8f7562", "moon2": "#c4a57f", "moon3": "#e8d3a8", "moon4": "#fbf0d6",
    # cloak, backlit
    "cl0": "#060508", "cl1": "#0f0b14", "cl2": "#1b1322", "cl3": "#2d2036", "cl4": "#4a3358",
    "cl5": "#77568a",
    # ground and stones
    "gr0": "#07060a", "gr1": "#0e0b13", "gr2": "#171220", "gr3": "#251c31", "gr4": "#3a2d4a",
    # mist
    "mist0": "#2b2140", "mist1": "#3e3058", "mist2": "#57457a",
    # ember
    "em0": "#4a120a", "em1": "#8f2410", "em2": "#d44a17", "em3": "#ff8a2a", "em4": "#ffd28f",
    "em5": "#fff4dc",
    # steel
    "st0": "#1c1924", "st1": "#3a3547", "st2": "#67617c", "st3": "#a59fba", "st4": "#e9e6f2",
    # bone and gold
    "bone0": "#6b5e52", "bone1": "#b3a28a", "bone2": "#e6dbc4", "gold": "#c9a24a", "gold1": "#f0d27a",
    # lost souls
    "soul0": "#123b4c", "soul1": "#1f7389", "soul2": "#47c2d6", "soul3": "#b8faff",
    "clear": "#000000",
}
NAMES = list(PAL_HEX)
IDX = {n: i for i, n in enumerate(NAMES)}
PALETTE = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in PAL_HEX.values()], np.uint8)
CLEAR = IDX["clear"]

SKY = [IDX[f"sky{i}"] for i in range(6)]
MOON = [IDX[f"moon{i}"] for i in range(5)]
CLOAK = [IDX[f"cl{i}"] for i in range(6)]
GROUND = [IDX[f"gr{i}"] for i in range(5)]
MIST = [IDX[f"mist{i}"] for i in range(3)]
EMBER = [IDX[f"em{i}"] for i in range(6)]
STEEL = [IDX[f"st{i}"] for i in range(5)]
SOUL = [IDX[f"soul{i}"] for i in range(4)]

BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) + 0.5) / 16


def bayer(h, w):
    return np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]


def ramp(value, colors, dither=True, sharp=2.6):
    """Map 0..1 to a colour ramp: solid bands with a narrow dithered seam between them."""
    v = np.clip(value, 0, 1) * (len(colors) - 1)
    base = np.floor(v).astype(int)
    frac = np.clip((v - base - 0.5) * sharp + 0.5, 0, 1)
    if dither:
        base = base + (frac > bayer(*value.shape)).astype(int)
    else:
        base = base + (frac >= 0.5).astype(int)
    return np.array(colors)[np.clip(base, 0, len(colors) - 1)]


def put(canvas, mask, idx):
    """Write palette index (scalar or array) where mask is true."""
    if np.isscalar(idx):
        canvas[mask] = idx
    else:
        canvas[mask] = idx[mask]


_SIZE = [W, H]   # canvas size of the scene being built


def poly_mask(points, w=None, h=None):
    w, h = w or _SIZE[0], h or _SIZE[1]
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).polygon([(round(x), round(y)) for x, y in points], fill=1)
    return np.asarray(im, bool)


def line_mask(points, width=1, w=None, h=None):
    w, h = w or _SIZE[0], h or _SIZE[1]
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).line([(round(x), round(y)) for x, y in points], fill=1, width=width)
    return np.asarray(im, bool)


def shift(mask, dx, dy):
    out = np.zeros_like(mask)
    h, w = mask.shape
    ys = slice(max(dy, 0), h + min(dy, 0))
    yd = slice(max(-dy, 0), h + min(-dy, 0))
    xs = slice(max(dx, 0), w + min(dx, 0))
    xd = slice(max(-dx, 0), w + min(-dx, 0))
    out[ys, xs] = mask[yd, xd]
    return out


def periodic_noise_x(h, w, cells, octaves, seed):
    """Value noise that tiles left to right, so mist can scroll forever."""
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    amp = tot = 0.0
    amp = 1.0
    for o in range(octaves):
        cx = cells * 2 ** o
        cy = max(2, int(cx * h / w))
        g = rng.random((cy, cx)).astype(np.float32)
        big = np.tile(g, (1, 3))
        im = Image.fromarray(big, "F").resize((w * 3, h), Image.BICUBIC)
        out += amp * np.asarray(im, np.float32)[:, w:2 * w]
        tot += amp
        amp *= 0.5
    out /= tot
    return (out - out.min()) / (out.max() - out.min() + 1e-6)


def smooth_pts(pts, n=8):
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


# -- the scene ------------------------------------------------------------------

class Scene:
    def __init__(self, w=W, h=H, seed=11):
        self.w, self.h = w, h
        _SIZE[:] = [w, h]
        rng = np.random.default_rng(seed)
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        self.yy, self.xx = yy, xx
        # The moon, behind the reaper's head.
        self.moon_c = (w * 0.54, h * 0.33)
        self.moon_r = h * 0.215
        # Stars: (x, y, blink cycles, phase)
        n = int(w * h / 1500)
        sx, sy = rng.integers(0, w, n), rng.integers(0, int(h * 0.62), n)
        self.stars = [(x, y, int(rng.integers(1, 4)), rng.random(), rng.random()) for x, y in zip(sx, sy)
                      if math.hypot(x - self.moon_c[0], y - self.moon_c[1]) > self.moon_r + 6]
        # Moon surface: craters as dark soft blobs.
        mx, my = self.moon_c
        d = np.hypot(xx - mx, yy - my) / self.moon_r
        self.moon_mask = d <= 1.0
        lit = np.clip(1 - np.hypot(xx - (mx - self.moon_r * 0.35), yy - (my - self.moon_r * 0.35))
                      / (self.moon_r * 1.6), 0, 1)
        crater = np.zeros_like(d)
        for _ in range(16):
            cx, cy = mx + rng.normal(0, 0.45) * self.moon_r, my + rng.normal(0, 0.45) * self.moon_r
            cr = rng.uniform(0.06, 0.2) * self.moon_r
            crater += np.exp(-((xx - cx) ** 2 + (yy - cy) ** 2) / cr ** 2) * rng.uniform(0.15, 0.35)
        self.moon_val = np.clip(0.35 + 0.7 * lit - crater - 0.25 * np.clip(d - 0.75, 0, 1) * 4, 0, 1)
        self.moon_glow = np.exp(-((np.clip(d - 1, 0, None)) / 0.9) ** 2) * (d > 1)
        # Clouds and mist tile horizontally.
        cl = Image.new("L", (w, h), 0)
        cd = ImageDraw.Draw(cl)
        for (fx, fy, length) in ((0.08, 0.15, 70), (0.62, 0.4, 95), (0.36, 0.44, 60), (0.82, 0.12, 50), (0.2, 0.34, 40)):
            x0, y0 = fx * w, fy * h
            x = x0
            while x < x0 + length:
                bw = rng.uniform(10, 22)
                bh = rng.uniform(4, 9) * (1 - 0.6 * abs((x - x0) / length - 0.5))
                cd.ellipse((x, y0 - bh, x + bw, y0 + bh * 0.4), fill=1)
                x += bw * 0.6
            cd.rectangle((x0 + 4, y0, x - 4, y0 + 2), fill=1)
        cloud = np.asarray(cl, bool) & (self.yy <= np.array([y for y in range(h)])[:, None] + 0)
        self.cloud = cloud
        self.mist_far = self._wisps(rng, 6, 0.74, 0.8, (25, 60), w // 2)
        self.mist_near = self._wisps(rng, 6, 0.83, 0.97, (35, 80), w // 3)
        self._ground(rng)
        self._reaper()
        # Embers and souls.
        n = int(60 * w / 480)
        self.embers = dict(x=rng.uniform(0.05, 0.95, n) * w, phase=rng.random(n),
                           cyc=rng.integers(2, 5, n), sway=rng.uniform(2, 7, n),
                           k=rng.integers(2, 7, n), big=rng.random(n) < 0.15)
        self.souls = [dict(rx=rng.uniform(60, 95), ry=rng.uniform(18, 34), cy=rng.uniform(0.42, 0.62) * h,
                           phase=k / 3 + rng.uniform(-0.05, 0.05), dir=1 if k != 1 else -1)
                      for k in range(3)]

    def _wisps(self, rng, n, y0, y1, lengths, w):
        """Long thin fog streaks in a strip w wide that repeats left to right.
        0 = none, 1 = thin edge, 2 = body."""
        h = self.h
        m = np.zeros((h, w), np.uint8)
        B = bayer(h, w)
        for _ in range(n):
            y = int(rng.uniform(y0, y1) * h)
            x0 = int(rng.integers(0, w))
            ln = int(rng.integers(*lengths))
            thick = int(rng.integers(1, 3))
            for k in range(ln):
                x = (x0 + k) % w
                edge = min(k, ln - 1 - k) / max(1, ln * 0.25)
                for dy in range(thick):
                    if edge >= 1:
                        m[y + dy, x] = max(m[y + dy, x], 2)
                    elif edge > B[y + dy, x]:
                        m[y + dy, x] = max(m[y + dy, x], 1)
                if thick == 2 and 0.3 < k / ln < 0.7:
                    m[y - 1, x] = max(m[y - 1, x], 1)
        return m

    # -- ground: two hills of graves and a dead tree, moonlit on top edges
    def _ground(self, rng):
        w, h = self.w, self.h
        x = np.arange(w, dtype=np.float32)
        far_y = h * 0.74 + 5 * np.sin(x * 0.021 + 0.5) + 3 * np.sin(x * 0.057 + 2)
        near_y = h * 0.86 + 4 * np.sin(x * 0.017 + 2.2) + 2 * np.sin(x * 0.07)
        self.far = self.yy >= far_y[None, :]
        self.near = self.yy >= near_y[None, :]
        far_props = np.zeros((h, w), bool)
        near_props = np.zeros((h, w), bool)

        def stone(mask, cx, base, sw, sh, kind):
            im = Image.fromarray(mask.astype(np.uint8))
            d = ImageDraw.Draw(im)
            if kind == "cross":
                d.rectangle((cx - 1, base - sh, cx + 1, base), fill=1)
                d.rectangle((cx - sw // 2, base - sh + 3, cx + sw // 2, base - sh + 5), fill=1)
            elif kind == "round":
                d.rectangle((cx - sw // 2, base - sh + sw // 2, cx + sw // 2, base), fill=1)
                d.ellipse((cx - sw // 2, base - sh, cx + sw // 2, base - sh + sw), fill=1)
            else:  # leaning slab
                d.polygon([(cx - sw // 2, base), (cx - sw // 2 + 2, base - sh), (cx + sw // 2 + 2, base - sh + 2),
                           (cx + sw // 2, base)], fill=1)
            return np.asarray(im, bool)

        for cx in np.sort(rng.choice(np.arange(10, w - 10), 22, replace=False)):
            if abs(cx - w * 0.5) < 50:
                continue
            far_props = stone(far_props, int(cx), int(far_y[cx]) + 2, int(rng.integers(5, 8)),
                              int(rng.integers(7, 12)), rng.choice(["cross", "round", "slab"]))
        for cx in (int(w * 0.08), int(w * 0.2), int(w * 0.33), int(w * 0.7), int(w * 0.83), int(w * 0.95)):
            near_props = stone(near_props, cx, int(near_y[cx]) + 3, int(rng.integers(11, 16)),
                               int(rng.integers(17, 25)), rng.choice(["cross", "round", "slab"]))
        # A dead tree on the far left hill.
        tree = Image.new("L", (w, h), 0)
        td = ImageDraw.Draw(tree)

        def branch(x0, y0, ang, length, width, depth):
            x1, y1 = x0 + math.cos(ang) * length, y0 - math.sin(ang) * length
            td.line((round(x0), round(y0), round(x1), round(y1)), fill=1, width=width)
            if depth == 0:
                return
            for da in (-0.5 - rng.random() * 0.3, 0.35 + rng.random() * 0.35):
                branch(x1, y1, ang + da, length * rng.uniform(0.6, 0.78), max(1, width - 1), depth - 1)

        tx = int(w * 0.13)
        branch(tx, far_y[tx] + 2, math.pi / 2 + 0.08, 22, 3, 5)
        self.far_props = far_props | np.asarray(tree, bool)
        self.near_props = near_props
        self.far_y, self.near_y = far_y, near_y
        cr = Image.new("L", (w, h), 0)
        crd = ImageDraw.Draw(cr)
        cx0, cy0 = w * 0.5, h * 0.895
        for k in range(7):
            ang = math.pi * (k / 6) + rng.uniform(-0.2, 0.2)
            x, y = cx0 + rng.uniform(-6, 6), cy0 + rng.uniform(-1, 2)
            pts = [(x, y)]
            for _ in range(int(rng.integers(4, 8))):
                x += math.cos(ang) * rng.uniform(4, 9) + rng.uniform(-2, 2)
                y += math.sin(ang) * rng.uniform(1, 3) * 0.5 + rng.choice([-2, -1, 1, 2])
                pts.append((x, y))
            crd.line([(round(a), round(b)) for a, b in pts], fill=1)
        self.cracks = np.asarray(cr, bool)

    # -- the reaper, built once in its own coordinates; frames move and wave it
    def _reaper(self):
        w, h = self.w, self.h
        cx, top = w * 0.5, h * 0.2
        fh = h * 0.58
        self.r_cx, self.r_top, self.r_fh = cx, top, fh
        prof = [(0.0, 0.0), (0.04, 0.03), (0.09, 0.06), (0.15, 0.085), (0.21, 0.104), (0.27, 0.112),
                (0.31, 0.135), (0.36, 0.18), (0.45, 0.225), (0.58, 0.26), (0.72, 0.29), (0.86, 0.33),
                (1.0, 0.37), (1.08, 0.4)]
        bend = lambda v: -0.04 * max(0.0, 1 - v / 0.26) ** 2
        P = lambda u, v: (cx + u * fh, top + v * fh)
        left = [P(-hw + bend(v), v) for v, hw in prof]
        right = [P(hw + bend(v) * 0.5, v) for v, hw in reversed(prof)]
        self.cloak = poly_mask(smooth_pts(left, 4) + smooth_pts(right, 4))
        arch = [(0.065, 0.0), (0.1, 0.045), (0.16, 0.06), (0.22, 0.058), (0.27, 0.04), (0.29, 0.0)]
        face = [P(-hw + bend(v) * 0.6, v) for v, hw in arch] + [P(hw + bend(v) * 0.6, v) for v, hw in reversed(arch)]
        self.face = poly_mask(smooth_pts(face, 4))
        ey = top + 0.19 * fh
        ex = cx + bend(0.19) * 0.6 * fh
        self.eyes = [(round(ex - 0.025 * fh), round(ey)), (round(ex + 0.025 * fh), round(ey))]
        # Folds: vertical bands that spread toward the hem.
        u = (self.xx - cx) / fh
        v = (self.yy - top) / fh
        self.r_u, self.r_v = u, v
        spread = 1 + 1.8 * np.clip(v - 0.3, 0, None)
        self.folds = 0.5 + 0.5 * np.sin(u / spread * 44)
        # Tatter lengths per column: jagged hem.
        rng = np.random.default_rng(3)
        hem = np.zeros(w, np.float32)
        x = 0
        while x < w:
            period = int(rng.integers(6, 12))
            depth = rng.uniform(0.05, 0.16)
            k = np.arange(period)
            hem[x:x + period] = (depth * (1 - np.abs(k - period / 2) / (period / 2)))[:max(0, min(period, w - x))]
            x += period
        self.hem_y = top + fh * (0.88 + hem)
        # The scythe: shaft and a crescent blade sweeping left over the hood.
        sb, st = P(0.27, 1.02), P(0.15, -0.07)
        self.shaft = line_mask([sb, st], width=2)
        self.shaft_line = (sb, st)
        outer = [P(0.15, -0.07), P(0.08, -0.13), P(-0.03, -0.16), P(-0.15, -0.155), P(-0.27, -0.11),
                 P(-0.36, -0.04), P(-0.41, 0.04), P(-0.44, 0.12)]
        inner = [P(-0.44, 0.12), P(-0.37, 0.03), P(-0.28, -0.04), P(-0.16, -0.085), P(-0.04, -0.095),
                 P(0.07, -0.075), P(0.14, -0.045)]
        o, i = smooth_pts(outer, 6), smooth_pts(inner, 6)
        self.blade = poly_mask(o + i)
        self.blade_edge = line_mask(i, 1) & (self.blade | shift(self.blade, 0, 1))
        self.edge_pts = np.array(i[::-1], float)  # from the shaft to the tip
        self.blade_back = line_mask(o, 1)
        # A sleeve from the shoulder to a bony hand on the shaft.
        hand_t = 0.44
        hx = sb[0] + (st[0] - sb[0]) * hand_t
        hy = sb[1] + (st[1] - sb[1]) * hand_t
        self.sleeve = poly_mask(smooth_pts([P(0.05, 0.3), P(0.13, 0.28), P(0.2, 0.33), (hx + 4, hy - 6),
                                            (hx + 3, hy + 2), (hx - 6, hy + 3), P(0.13, 0.47), P(0.06, 0.42)], 4))
        hand = Image.new("L", (w, h), 0)
        hd = ImageDraw.Draw(hand)
        for k in range(3):  # three knuckles wrapped round the shaft
            yk = round(hy - 1 + k * 2)
            hd.line((round(hx - 3), yk, round(hx + 2), yk), fill=1)
        hd.point((round(hx - 4), round(hy)), fill=1)
        self.hand = np.asarray(hand, bool)
        self.clasp = [(round(cx - 0.03 * fh), round(top + 0.33 * fh)), (round(cx + 0.03 * fh), round(top + 0.33 * fh))]

    # -- one frame -------------------------------------------------------------
    def frame(self, i, frames=FRAMES, background=True, state="calm", moon=False):
        t = (i % frames) / frames
        tau = 2 * math.pi
        w, h = self.w, self.h
        c = np.full((h, w), CLEAR, np.uint8)
        B = bayer(h, w)

        if background:
            # Sky: darker up top, a little lighter at the horizon, a halo round the moon.
            sv = 0.12 + 0.38 * (self.yy / h) ** 1.4 + 0.55 * self.moon_glow
            put(c, np.ones((h, w), bool), ramp(sv, SKY))
            for (x, y, cyc, ph, b) in self.stars:
                tw = 0.5 + 0.5 * math.sin(tau * (t * cyc + ph))
                if tw > 0.25:
                    c[y, x] = IDX["sky5"] if b < 0.7 else (IDX["moon3"] if tw > 0.8 else IDX["sky5"])
            # Moon.
            put(c, self.moon_mask, ramp(self.moon_val, MOON))
            # Clouds drifting across, one full width per loop.
            cmask = np.roll(self.cloud, int(round(10 * math.sin(tau * t))), axis=1)
            top_edge = cmask & ~shift(cmask, 0, 1)
            under = cmask & ~shift(cmask, 0, -1)
            put(c, cmask, IDX["sky2"])
            put(c, cmask & self.moon_mask, IDX["sky1"])
            put(c, top_edge | (cmask & ~shift(cmask, 0, 2) & (B < 0.5)), IDX["sky4"])
            put(c, (top_edge | (cmask & ~shift(cmask, 0, 2) & (B < 0.5))) & self.moon_mask, IDX["moon2"])
            put(c, under, IDX["sky1"])
            # Far hill, its graves and the tree, rimmed by moonlight.
            far = self.far | self.far_props
            put(c, far, IDX["gr1"])
            put(c, far & ~shift(far, 0, 1), IDX["gr3"])
            put(c, far & ~shift(far, -1, 0) & (self.xx < self.moon_c[0]), IDX["gr2"])
            put(c, far & ~shift(far, 1, 0) & (self.xx > self.moon_c[0]), IDX["gr2"])
            # Far mist, drifting right.
            p = self.mist_far.shape[1]
            mf = self.mist_far[:, (np.arange(w) - int(round(t * p))) % p]
            put(c, mf >= 1, IDX["mist0"])
            put(c, (mf == 2) & ~shift(mf == 2, 0, 1), IDX["mist1"])

        breath = 0.5 + 0.5 * math.sin(tau * t * 4)
        if moon and not background:
            # Just the moon and a dithered halo, on transparent: the boot splash.
            g = self.moon_glow
            put(c, (g > 0.72) & (B < (g - 0.72) * 3.0), IDX["sky2"])
            put(c, (g > 0.86) & (B < (g - 0.86) * 6.0), IDX["sky3"])
            put(c, self.moon_mask, ramp(self.moon_val, MOON))
        # The reaper bobs and its hem waves.
        bob = int(round(1.5 * math.sin(tau * t * 4)))
        rr = self._reaper_layers(t, bob)
        cloak, rim, val = rr["cloak"], rr["rim"], rr["val"]
        sil = cloak | rr["blade"] | rr["shaft"] | rr["sleeve"] | rr["hand"]
        outline = shift(sil, 1, 0) | shift(sil, -1, 0) | shift(sil, 0, 1) | shift(sil, 0, -1)
        put(c, outline & ~sil & (rr["blade"] | ~rr["below_hem"]) & ~rr["glow_zone"], IDX["void"])
        # Blade: dark steel, a bright cutting edge, a gleam that runs once per loop.
        bl = rr["blade"]
        bv = np.clip(0.35 + 0.5 * (1 - (self.yy - (self.r_top - 0.16 * self.r_fh)) / (0.3 * self.r_fh)), 0, 1)
        put(c, bl, ramp(bv * 0.7, STEEL))
        put(c, rr["blade_back"] & bl, IDX["st0"])
        put(c, rr["blade_edge"], IDX["st4"])
        # Cloak: near-black, lit from behind by the moon.
        put(c, cloak, ramp(val, CLOAK))
        put(c, rim & cloak, IDX["cl5"])
        put(c, rr["rim2"] & cloak & ~rim, IDX["cl4"])
        sl = rr["sleeve"]
        put(c, sl, IDX["cl2"])
        put(c, sl & ~shift(sl, 1, -1), IDX["cl0"])          # shadow under the arm
        put(c, sl & ~shift(sl, -1, 1), IDX["cl4"])          # moonlit top of the arm
        put(c, rr["shaft"], IDX["moon0"])
        put(c, rr["shaft_hi"], IDX["moon1"])
        put(c, rr["hand"], IDX["bone1"])
        put(c, rr["hand"] & ~shift(rr["hand"], -1, 0), IDX["bone2"])
        for (x, y) in self.clasp:
            c[y + bob, x] = IDX["gold1"]
        # The face: a void, and two ember eyes that glow and flare.
        put(c, rr["face"], IDX["void"])
        f = rr["face"]
        put(c, ~f & shift(f, 1, 0) & cloak & (self.xx > self.r_cx), IDX["cl3"])
        put(c, ~f & shift(f, 0, -1) & cloak, IDX["cl3"])
        flare = math.exp(-((t - 0.55) / 0.02) ** 2)
        breath = 0.5 + 0.5 * math.sin(tau * t * 4)
        eye_main = {"calm": EMBER, "failed": EMBER, "offline": STEEL}[state] if state in ("calm", "failed", "offline") else EMBER
        halo = rr["eye_halo"]
        put(c, halo & (halo_val := (rr["eye_dist"] < 3.2 + breath + 2 * flare)) & (B < 0.55) & rr["face"], EMBER[1])
        for (x, y) in self.eyes:
            y += bob
            c[y, x - 1:x + 2] = EMBER[3]
            c[y, x] = EMBER[5] if flare > 0.3 else EMBER[4]
            c[y - 1, x - 1 if x < self.r_cx else x + 1] = EMBER[2]
            if flare > 0.3:
                c[y, x - 2] = EMBER[2]
                c[y, x + 2] = EMBER[2]

        # Gleam along the blade edge.
        g = (t - 0.15) / 0.1
        if 0 <= g <= 1:
            k = int(g * (len(self.edge_pts) - 1))
            gx, gy = self.edge_pts[k]
            gx, gy = int(round(gx)), int(round(gy)) + bob
            s = 1 if g < 0.15 or g > 0.85 else 2
            for dx, dy, col in ((0, 0, "em5"),) + tuple((d * sx, d * sy, "st4" if d < s else "st3")
                                                         for d in range(1, s + 2) for sx, sy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                if 0 <= gy + dy < h and 0 <= gx + dx < w:
                    c[gy + dy, gx + dx] = IDX[col]

        if background:
            # Near ground and its graves, in front of the hem.
            near = self.near | self.near_props
            put(c, near, IDX["gr0"])
            gx, gy = self.r_cx, self.h * 0.895
            gd = np.hypot((self.xx - gx) / (self.r_fh * 0.42), (self.yy - gy) / (self.r_fh * 0.08))
            pulse = 0.85 + 0.15 * breath
            put(c, near & (gd < 1.0 * pulse) & (B < 0.15), EMBER[0])
            put(c, near & (gd < 0.65 * pulse) & (B < 0.6), EMBER[0])
            put(c, near & (gd < 0.35 * pulse) & (B < 0.4), EMBER[1])
            put(c, (self.far & ~self.near) & (gd < 0.75 * pulse) & (B < 0.3), EMBER[0])
            put(c, near & self.cracks & (gd < 1.1), EMBER[1])
            put(c, near & self.cracks & (gd < 0.55 * pulse), EMBER[2])
            put(c, near & self.cracks & (gd < 0.25 * pulse), EMBER[3])
            put(c, self.near_props, IDX["gr1"])
            put(c, near & ~shift(near, 0, 1), IDX["gr2"])
            np_ = self.near_props
            put(c, np_ & (~shift(np_, 0, 1) | ~shift(np_, -1, 0)), IDX["gr3"])
            put(c, np_ & ~shift(np_, -1, 1) & ~shift(np_, 0, 1), IDX["gr4"])
            # Near mist, drifting left over the hem and the graves.
            p = self.mist_near.shape[1]
            mn = self.mist_near[:, (np.arange(w) + int(round(t * p))) % p]
            put(c, mn >= 1, IDX["mist0"])
            put(c, mn == 2, IDX["mist1"])
            put(c, (mn == 2) & ~shift(mn == 2, 0, 1), IDX["mist2"])

        # Lost souls circling the reaper, with fading tails.
        for s in self.souls:
            for tail in range(7, -1, -1):
                a = tau * (2 * t * s["dir"] + s["phase"]) - s["dir"] * tail * 0.045
                x = self.r_cx + s["rx"] * math.cos(a)
                y = s["cy"] + s["ry"] * math.sin(a) + 3 * math.sin(tau * (t * 5 + s["phase"]))
                behind = math.sin(a) < -0.2
                xi, yi = int(round(x)), int(round(y))
                if not (1 <= xi < w - 1 and 1 <= yi < h - 1):
                    continue
                if behind and sil[yi, xi]:
                    continue
                if tail == 0:
                    for dx, dy in ((-1, 0), (2, 0), (0, -1), (1, -1), (0, 2), (1, 2)):
                        if 0 <= yi + dy < h and 0 <= xi + dx < w:
                            c[yi + dy, xi + dx] = SOUL[1]
                    c[yi, xi] = SOUL[3]
                    c[yi, xi + 1] = SOUL[2]
                    c[yi + 1, xi] = SOUL[2]
                    c[yi + 1, xi + 1] = SOUL[2]
                else:
                    if tail <= 2 or (tail <= 5 and (tail + i) % 2 == 0) or tail == 6:
                        c[yi, xi] = SOUL[3 - min(3, 1 + tail // 2)]

        # Embers rising from the graves.
        E = self.embers
        life = (E["phase"] + t * E["cyc"]) % 1.0
        ey = h * 0.97 - life * h * 0.85
        ex = E["x"] + E["sway"] * np.sin(tau * (t * E["k"] + E["phase"] * 5))
        for x, y, l, big, j in zip(ex, ey, life, E["big"], range(len(ex))):
            xi, yi = int(round(x)), int(round(y))
            if not (0 <= xi < w - 1 and 0 <= yi < h - 1):
                continue
            heat = math.sin(math.pi * l)
            if heat < 0.15:
                continue
            col = EMBER[4] if heat > 0.85 and (i + j) % 3 == 0 else EMBER[3] if heat > 0.5 else EMBER[2] if heat > 0.3 else EMBER[1]
            c[yi, xi] = col
            if big:
                c[yi + 1, xi] = EMBER[1]
        return c

    def _reaper_layers(self, t, bob):
        tau = 2 * math.pi
        h, w = self.h, self.w
        # Wave the lower cloak row by row: more sway lower down.
        top, fh = self.r_top, self.r_fh
        cloak = self.cloak.copy()
        hem_cut = self.yy <= self.hem_y[None, :]
        cloak &= hem_cut
        waved = np.zeros_like(cloak)
        v0 = int(top + 0.55 * fh)
        waved[:v0] = cloak[:v0]
        for y in range(v0, h):
            d = (y - v0) / (fh * 0.5)
            off = int(round(d * d * 4 * math.sin(tau * (t * 4 - d * 0.9))))
            waved[y] = np.roll(cloak[y], off)
        cloak = shift(waved, 0, bob)
        # The bottom dissolves into the mist.
        fade = np.clip((self.yy - (self.hem_y[None, :] - 0.12 * fh + bob)) / (0.12 * fh), 0, 1)
        cloak &= ~(fade > bayer(h, w) * 0.95 + 0.04)
        upper = self.yy < top + 0.82 * fh + bob
        rim = cloak & ~shift(cloak, -1, 1) & upper  # moon is up and to the right
        rim |= cloak & ~shift(cloak, 0, 1) & (self.yy < top + 0.4 * fh)
        rim2 = cloak & ~shift(cloak, -2, 2) & upper
        # Shading: the side toward the moon a step lighter, deep folds below the chest.
        side = np.clip((self.r_u + 0.02) * 6, 0, 1)
        fold = (self.folds > 0.72) * np.clip((self.r_v - 0.38) * 4, 0, 1)
        val = 0.16 + 0.22 * side - 0.14 * fold + 0.08 * (self.folds < 0.2) * side
        val = shift_val(val, bob)
        face = shift(self.face, 0, bob)
        blade = shift(self.blade, 0, bob)
        sleeve = shift(self.sleeve, 0, bob)
        hand = shift(self.hand, 0, bob)
        shaft = shift(self.shaft, 0, bob)
        (x0, y0), (x1, y1) = self.shaft_line
        shaft_hi = shaft & ~shift(shaft, -1, 0)
        ex = np.array([e[0] for e in self.eyes], float)
        eyv = np.array([e[1] for e in self.eyes], float) + bob
        dist = np.minimum(np.hypot(self.xx - ex[0], (self.yy - eyv[0]) * 1.6),
                          np.hypot(self.xx - ex[1], (self.yy - eyv[1]) * 1.6))
        return dict(cloak=cloak, rim=rim, rim2=rim2, val=val, face=face, blade=blade,
                    blade_edge=shift(self.blade_edge, 0, bob), blade_back=shift(self.blade_back, 0, bob),
                    sleeve=sleeve, sleeve_rim=sleeve & ~shift(sleeve, -1, 1), hand=hand, shaft=shaft,
                    shaft_hi=shaft_hi, eye_dist=dist, eye_halo=dist < 7,
                    below_hem=self.yy > top + 0.8 * fh, glow_zone=np.zeros_like(cloak))

    def eye_spots(self):
        return [{"x": (x + 0.5) / self.w, "y": (y + 0.5) / self.h} for x, y in self.eyes]


def shift_val(a, dy):
    return np.roll(a, dy, axis=0)


def to_rgb(c, alpha=False):
    rgb = PALETTE[c]
    if not alpha:
        return Image.fromarray(rgb, "RGB")
    a = np.where(c == CLEAR, 0, 255).astype(np.uint8)
    return Image.fromarray(np.dstack([rgb, a]), "RGBA")


def up(im, k):
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


# -- outputs ----------------------------------------------------------------------

def wallpaper():
    dest = ROOT / "packages/reaper-os-desktop"
    s = Scene()
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        for i in range(FRAMES):
            to_rgb(s.frame(i)).save(tmp / f"f{i:04d}.png")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", str(tmp / "f%04d.png"),
                        "-vf", "scale=1920:1080:flags=neighbor", "-c:v", "libx264", "-preset", "slow",
                        "-tune", "animation", "-crf", "16", "-pix_fmt", "yuv420p", "-r", str(FPS),
                        "-movflags", "+faststart", str(dest / "wallpaper.mp4")], check=True)
        up(Image.open(tmp / f"f{int(FRAMES * 0.3):04d}.png"), 4).save(dest / "wallpaper.png", optimize=True)
    (dest / "wallpaper.json").write_text(json.dumps({"loop_seconds": FRAMES / FPS, "pixel_scale": 4,
                                                     "eyes": s.eye_spots()}, indent=2) + "\n")
    print("wallpaper")


def splash():
    """Plymouth frames: the reaper before the moon, on transparent. frame-NN at
    3x for screens 900 px tall or more, small-NN at 2x for the rest."""
    dest = ROOT / "packages/reaper-os-plymouth/reaper"
    for old in list(dest.glob("frame-*.png")) + list(dest.glob("small-*.png")):
        old.unlink()
    s = Scene()
    box = (int(W * 0.25), 0, int(W * 0.75), int(H * 0.82))
    for k in range(64):
        c = s.frame(k * FRAMES // 64, background=False, moon=True)
        im = to_rgb(c, alpha=True).crop(box)
        up(im, 3).save(dest / f"frame-{k:02d}.png", optimize=True)
        up(im, 2).save(dest / f"small-{k:02d}.png", optimize=True)
    # Boot progress: a pixel line of fire, stretched by the script.
    bar = np.full((3, 128), CLEAR, np.uint8)
    xs = np.arange(128)
    bar[1] = np.where(xs > 120, EMBER[5], np.where(xs > 100, EMBER[4], np.where(xs > 50, EMBER[3], EMBER[2])))
    bar[0] = np.where((xs % 7 == 3) & (xs > 40), EMBER[1], CLEAR)
    bar[2] = np.where(xs % 2 == 0, EMBER[1], CLEAR)
    up(to_rgb(bar, alpha=True), 2).save(dest / "bar.png")
    print("splash")


def bootmenu():
    """640x480 BIOS menu background: the moon and the reaper above the menu."""
    s = Scene(w=320, h=240, seed=11)
    c = s.frame(int(FRAMES * 0.3))
    im = up(to_rgb(c), 2)
    # Darken where syslinux draws the menu, in a dithered step so it stays pixel art.
    a = np.asarray(im).copy()
    yy = np.arange(480)[:, None]
    B = np.tile(BAYER, (120, 160))
    shade = np.clip((yy - 200) / 36, 0, 1)  # the menu starts at text row 15 (y 240)
    dark = (shade > B[:480, :640]) | (shade > 0.98)
    a[dark] = PALETTE[IDX["ink"]]
    Image.fromarray(a).save(ROOT / "profile/syslinux/splash.png", optimize=True)
    print("bootmenu")


ICON16 = """
....bbbbbbg.....
..bbs.....g.....
.bs.......g.....
.b...hhh..g.....
b...hhhhh.g.....
...hhvvvhhg.....
...hvvvvvhg.....
..hhvevevhg.....
..hhvvvvvhgh....
..hhhvvvhhgh....
.hhhhhhhhhghh...
.hhhhhhhhhghh...
hhhhhhhhhhghhh..
hhhhhhhhhhghhh..
hhhhhhhhhhhhhh..
h.hh.hh.hh.hh.h.
"""

ICON32 = """
................................
...............gggg.............
..........bbbbbbbbbbg...........
.......bbbbsss.....ggg..........
.....bbbsss..........g..........
....bbss.............g..........
...bbs...............g..........
..bbs.........hhh....g..........
..bs.........hhhhh...g..........
.bs.........hhhhhhh..g..........
.bs........hhhhhhhhh.g..........
bs........hhhvvvvvhhhg..........
b........hhhvvvvvvvhhhg.........
b........hhvvvvvvvvvhhg.........
........hhhvveevveevhhhg........
........hhhvvevvvvevhhhg........
........hhhvvvvvvvvvhhhhg.......
.......hhhhhvvvvvvvhhhhhg.......
.......hhhhhhvvvvvhhhhhhhg......
......hhhhhhhhhhhhhhhhhhhg......
......hhhhhhhhohhohhhhhhhhg.....
.....hhhhhhhhhhhhhhhhhhhhhg.....
.....hhhhhhhhhhhhhhhhhhhhhhg....
....hhhhhhhhhhhhhhhhhhhhhhhg....
....hhhhhhhhhhhhhhhhhhhhhhhhg...
...hhhhhhhhhhhhhhhhhhhhhhhhhg...
...hhhhhhhhhhhhhhhhhhhhhhhhhhg..
..hhhhhhhhhhhhhhhhhhhhhhhhhhhg..
..hhhhhhhhhhhhhhhhhhhhhhhhhhhh..
..hh.hhhh.hhhhhh.hhhhh.hhhh.hh..
..h...hh...hhhh...hhh...hh...h..
................................
"""


def icon_from(art, size):
    rows = [r for r in art.strip("\n").split("\n")]
    n = len(rows)
    grid = np.full((n, n), CLEAR, np.uint8)
    key = {"b": IDX["st3"], "s": IDX["st4"], "g": IDX["gold"], "h": IDX["cl2"], "v": IDX["void"],
           "e": IDX["em3"], "o": IDX["gold1"]}
    for y, r in enumerate(rows):
        for x, ch in enumerate(r.ljust(n, ".")[:n]):
            if ch in key:
                grid[y, x] = key[ch]
    # Rim light: the hood's top-right edge catches the moon.
    hood = np.isin(grid, [IDX["cl2"]])
    rim = hood & ~shift(hood, -1, 1)
    grid[rim] = IDX["cl4"]
    # Eye cores.
    eyes = grid == IDX["em3"]
    if n >= 32:
        grid[eyes & ~shift(eyes, 1, 0)] = IDX["em4"]
    # A one-pixel dark outline so it reads on light panels.
    solid = grid != CLEAR
    out = (shift(solid, 1, 0) | shift(solid, -1, 0) | shift(solid, 0, 1) | shift(solid, 0, -1)) & ~solid
    grid[out] = IDX["void"]
    im = to_rgb(grid, alpha=True)
    return im


def logo():
    dest = ROOT / "packages/reaper-os-desktop/icons"
    dest.mkdir(parents=True, exist_ok=True)
    for old in dest.glob("*.png"):
        old.unlink()
    i16, i32 = icon_from(ICON16, 16), icon_from(ICON32, 32)
    sizes = {16: (i16, 1), 32: (i32, 1), 48: (i16, 3), 64: (i32, 2), 128: (i32, 4), 256: (i32, 8), 512: (i32, 16)}
    for px, (src, k) in sizes.items():
        up(src, k).save(dest / f"reaper-os-{px}.png", optimize=True)
    for px in (22, 24):  # the 16 px art, centred with a margin
        im = Image.new("RGBA", (px, px), (0, 0, 0, 0))
        im.paste(i16, ((px - 16) // 2, (px - 16) // 2))
        im.save(dest / f"reaper-os-{px}.png", optimize=True)
    print("logo")


def cover_and_glows():
    """The cover the login slash cuts: the moon, the reaper, and the name."""
    q = ROOT / "packages/reaper-os-desktop/quickshell"
    s = Scene()
    c = s.frame(int(FRAMES * 0.55))
    # Darken the whole scene one step so the desktop underneath feels like daylight.
    darker = {IDX[f"sky{k}"]: IDX[f"sky{max(0, k - 1)}"] for k in range(6)}
    for a, b in darker.items():
        c[c == a] = b
    im = to_rgb(c)
    # The name in a hand-set pixel font.
    text = "REAPER OS"
    glyphs = {
        "R": ["1110", "1001", "1110", "1010", "1001"], "E": ["1111", "1000", "1110", "1000", "1111"],
        "A": ["0110", "1001", "1111", "1001", "1001"], "P": ["1110", "1001", "1110", "1000", "1000"],
        "O": ["0110", "1001", "1001", "1001", "0110"], "S": ["0111", "1000", "0110", "0001", "1110"],
        " ": ["00", "00", "00", "00", "00"],
    }
    a = np.asarray(im).copy()
    k = 2  # each font pixel is 2x2 scene pixels
    x = W // 2 - k * (sum(len(glyphs[ch][0]) + 1 for ch in text) - 1) // 2
    y = H - 17
    for ch in text:
        g = glyphs[ch]
        for gy, row in enumerate(g):
            for gx, bit in enumerate(row):
                if bit == "1":
                    ys, xs = y + gy * k, x + gx * k
                    a[ys + 1:ys + k + 1, xs + 1:xs + k + 1] = PALETTE[IDX["em1"]]
            for gx, bit in enumerate(row):
                if bit == "1":
                    ys, xs = y + gy * k, x + gx * k
                    a[ys:ys + k, xs:xs + k] = PALETTE[IDX["bone2"]]
        x += k * (len(g[0]) + 1)
    up(Image.fromarray(a), 4).save(q / "cover.png", optimize=True)
    old = q / "cover.jpg"
    if old.exists():
        old.unlink()
    # Pixel glow sprites for the wallpaper's reactive eyes (scaled up with no smoothing).
    for name, ramp_ in (("ember", EMBER), ("wound", [IDX["em0"], IDX["em1"], IDX["em2"], IDX["em2"], IDX["em3"], IDX["em4"]]),
                        ("ash", [IDX["sky3"], IDX["sky4"], IDX["sky5"], IDX["st2"], IDX["st3"], IDX["st4"]])):
        g = np.full((16, 16), CLEAR, np.uint8)
        yy, xx = np.mgrid[0:16, 0:16]
        d = np.hypot(xx - 7.5, (yy - 7.5) * 1.6)
        Bm = bayer(16, 16)
        g[(d < 7.5) & (Bm < 0.3)] = ramp_[1]
        g[(d < 5) & (Bm < 0.6)] = ramp_[2]
        g[d < 3] = ramp_[3]
        g[d < 1.6] = ramp_[4]
        up(to_rgb(g, alpha=True), 8).save(q / f"glow-{name}.png", optimize=True)
    # Slash noise stays as it was (it's sampled per pixel cell in the shader).
    print("cover and glows")


def lock():
    """The lock screen: the scene a step darker, the reaper's eyes at full flare,
    and a dark band low down where hyprlock draws the password box."""
    s = Scene()
    c = s.frame(int(FRAMES * 0.55))  # the eye flare
    for k in range(1, 6):
        c[c == IDX[f"sky{k}"]] = IDX[f"sky{k - 1}"]
    a = np.asarray(to_rgb(c)).copy()
    yy = np.arange(H)[:, None]
    shade = np.clip((yy - H * 0.86) / (H * 0.05), 0, 1)
    dark = shade > bayer(H, W)
    a[dark] = PALETTE[IDX["void"]]
    up(Image.fromarray(a), 4).save(ROOT / "packages/reaper-os-desktop/lock.png", optimize=True)
    print("lock")


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    if what == "still":
        n = int(sys.argv[2]) if len(sys.argv) > 2 else 0
        up(to_rgb(Scene().frame(n)), 4).save(f"/tmp/pixel-{n}.png")
        return
    if what in ("wallpaper", "all"):
        wallpaper()
    if what in ("splash", "all"):
        splash()
    if what in ("bootmenu", "all"):
        bootmenu()
    if what in ("logo", "all"):
        logo()
    if what in ("slash", "all"):
        cover_and_glows()
    if what in ("lock", "all"):
        lock()


if __name__ == "__main__":
    main()
