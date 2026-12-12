#!/usr/bin/env python3
"""Reaper OS art engine: a hooded reaper with a scythe, ember eyes, a slowly
turning ring of runes, rising smoke and embers. Every frame is drawn from code
(numpy + Pillow) and the animation loops seamlessly.

    python3 art/reaper_scene.py wallpaper   # 1920x1080 loop -> wallpaper.mp4 + still
    python3 art/reaper_scene.py splash      # boot splash frames (transparent)
    python3 art/reaper_scene.py bootmenu    # 640x480 BIOS menu background
    python3 art/reaper_scene.py logo        # Reaper OS logo, all icon sizes
    python3 art/reaper_scene.py all
    python3 art/reaper_scene.py preview     # small fast preview mp4 only

Options: --frames N --fps N --scale F (render size multiplier, for drafts).
"""
from __future__ import annotations

import argparse
import json
import math
import os
import shutil
import subprocess
import tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent

# Palette (0..1 RGB).
def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)], dtype=np.float32)

OBSIDIAN = rgb("#0d0b0c")
VOID = rgb("#050405")
ASH = rgb("#3a3133")
CLOTH = rgb("#1c1719")
SMOKE = rgb("#2a2330")
BONE = rgb("#e8dcc8")
EMBER = rgb("#ff7a2f")
EMBER_DEEP = rgb("#c2340f")
EMBER_CORE = rgb("#ffd9a8")
GOLD = rgb("#c9a24a")
STEEL = rgb("#5b5a66")
WOUND = rgb("#ff3b30")


# -- small helpers -------------------------------------------------------------

def blur(a, radius):
    """Gaussian blur of a 2-D float array via Pillow (fast, good enough)."""
    if radius <= 0:
        return a
    im = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8), "L")
    return np.asarray(im.filter(ImageFilter.GaussianBlur(radius)), dtype=np.float32) / 255


def blur_f(a, radius):
    """Blur keeping float range above 1 (splits into 0..1 chunks)."""
    peak = float(a.max()) if a.size else 0.0
    if peak <= 1.0:
        return blur(a, radius)
    return blur(a / peak, radius) * peak


def mask_from(draw_fn, w, h, ss=2):
    """Antialiased mask: draw at ss x size with Pillow, then downsample."""
    im = Image.new("L", (w * ss, h * ss), 0)
    draw_fn(ImageDraw.Draw(im), ss)
    im = im.resize((w, h), Image.LANCZOS)
    return np.asarray(im, dtype=np.float32) / 255


def periodic_noise(h, w, cells, octaves, seed, wrap_rows=True):
    """Fractal value noise, seamless top-to-bottom so it can scroll forever."""
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    amp, total = 1.0, 0.0
    for o in range(octaves):
        cy = max(2, int(cells * (2 ** o) * h / w))
        cx = max(2, int(cells * (2 ** o)))
        grid = rng.random((cy, cx)).astype(np.float32)
        tiled = np.tile(grid, (3, 1)) if wrap_rows else grid
        im = Image.fromarray(tiled, "F").resize((w, h * 3 if wrap_rows else h), Image.BICUBIC)
        layer = np.asarray(im, dtype=np.float32)
        if wrap_rows:
            layer = layer[h:2 * h]
        out += amp * layer
        total += amp
        amp *= 0.5
    out /= total
    return (out - out.min()) / (out.max() - out.min() + 1e-6)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def comp(base, color, alpha):
    """Alpha-composite a flat colour over base (H,W,3) with alpha (H,W)."""
    a = np.clip(alpha, 0, 1)[..., None]
    return base * (1 - a) + color * a


def add(base, color, amount):
    return base + color * amount[..., None]


# -- the figure ----------------------------------------------------------------

class Figure:
    """Static geometry of the reaper in pixel space, built once per size.

    The figure lives in a box: centre x `cx`, top `top`, height `fh`. Figure
    units: u across (0 = centre, + right), v down (0 = hood peak, 1 = hem).
    """

    def __init__(self, w, h, cx, top, fh):
        self.w, self.h, self.cx, self.top, self.fh = w, h, cx, top, fh
        P = self.p
        # Hood and robe: left edge as (v, half-width); the peak bends back.
        prof = [(0.0, 0.0), (0.03, 0.022), (0.07, 0.05), (0.12, 0.08), (0.18, 0.1),
                (0.24, 0.112), (0.29, 0.118), (0.33, 0.15), (0.38, 0.2), (0.46, 0.245),
                (0.58, 0.28), (0.72, 0.315), (0.86, 0.36), (1.0, 0.42), (1.12, 0.5)]
        bend = lambda v: 0.045 * max(0.0, 1 - v / 0.26) ** 2
        left = [P(-hw + bend(v), v) for v, hw in prof]
        right = [P(hw + bend(v) * 0.6, v) for v, hw in reversed(prof)]
        self.body_poly = left + right
        # The face: a pointed arch under the peak.
        arch = []
        for i in range(41):
            t = i / 40
            v = 0.07 + 0.21 * t
            hw = 0.062 * math.sin(math.pi * min(1.0, (1 - t) ** 0.8 * 1.0)) ** 0.75
            arch.append((v, hw))
        self.face_poly = [P(-hw + bend(v) * 0.5, v) for v, hw in arch] + \
                         [P(hw + bend(v) * 0.5, v) for v, hw in reversed(arch)]
        self.eyes = [P(-0.03 + bend(0.19) * 0.5, 0.19), P(0.03 + bend(0.19) * 0.5, 0.19)]
        # The scythe: shaft from lower right up past the head; blade sweeps left.
        self.shaft = (P(0.34, 1.08), P(0.03, -0.12))
        bx, by = 0.03, -0.12
        outer = [(bx, by), (-0.08, -0.2), (-0.22, -0.24), (-0.36, -0.2), (-0.47, -0.1),
                 (-0.53, 0.02), (-0.55, 0.12)]
        inner = [(-0.55, 0.12), (-0.5, 0.03), (-0.42, -0.07), (-0.3, -0.13),
                 (-0.17, -0.14), (-0.05, -0.11), (bx + 0.01, by + 0.035)]
        self.blade_outer = [P(u, v) for u, v in self.smooth(outer)]
        self.blade_inner = [P(u, v) for u, v in self.smooth(inner)]
        self._build()

    def p(self, u, v):
        return (self.cx + u * self.fh, self.top + v * self.fh)

    @staticmethod
    def smooth(pts, n=12):
        """Catmull-Rom through points for clean curves."""
        out = []
        pts = [pts[0]] + list(pts) + [pts[-1]]
        for i in range(1, len(pts) - 2):
            p0, p1, p2, p3 = (np.array(pts[j]) for j in (i - 1, i, i + 1, i + 2))
            for k in range(n):
                t = k / n
                out.append(tuple(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                                        + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3)))
        out.append(pts[-2])
        return out

    def _build(self):
        w, h, fh = self.w, self.h, self.fh
        P = self.p
        S = lambda pts, ss: [(x * ss, y * ss) for x, y in pts]
        self.body = mask_from(lambda d, ss: d.polygon(S(self.body_poly, ss), fill=255), w, h)
        self.face = mask_from(lambda d, ss: d.polygon(S(self.face_poly, ss), fill=255), w, h)
        self.face_soft = blur(self.face, fh * 0.012)
        blade_poly = self.blade_outer + self.blade_inner
        self.blade = mask_from(lambda d, ss: d.polygon(S(blade_poly, ss), fill=255), w, h)
        edge_w = max(1.0, fh * 0.004)
        self.edge = mask_from(lambda d, ss: d.line(S(self.blade_inner, ss), fill=255,
                                                   width=int(edge_w * ss)), w, h)
        sw = max(2.0, fh * 0.016)
        (x0, y0), (x1, y1) = self.shaft
        self.shaft_m = mask_from(lambda d, ss: d.line((x0 * ss, y0 * ss, x1 * ss, y1 * ss),
                                                      fill=255, width=int(sw * ss)), w, h)
        # Gold kintsugi seams: one down the hood edge, rings on the shaft.
        def seams(d, ss):
            lw = max(1, int(fh * 0.0025 * ss))
            d.line(S(self.body_poly[:9], ss), fill=255, width=lw)
            for t in (0.18, 0.2, 0.78, 0.8):
                x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                dx, dy = (y1 - y0), -(x1 - x0)
                n = math.hypot(dx, dy)
                dx, dy = dx / n * sw * 0.7, dy / n * sw * 0.7
                d.line(((x - dx) * ss, (y - dy) * ss, (x + dx) * ss, (y + dy) * ss), fill=255, width=lw)
        self.seams = mask_from(seams, w, h)
        # A leather grip wrapped round the shaft, with gold binding at each end.
        def grip(d, ss, lines=False):
            for k in range(9 if lines else 1):
                if lines and k not in (0, 8):
                    continue
                t0 = 0.5 + k * 0.012 if lines else 0.5
                t1 = t0 + (0.004 if lines else 0.1)
                xa, ya = x0 + (x1 - x0) * t0, y0 + (y1 - y0) * t0
                xb, yb = x0 + (x1 - x0) * t1, y0 + (y1 - y0) * t1
                d.line((xa * ss, ya * ss, xb * ss, yb * ss), fill=255, width=int(sw * 1.5 * ss))
        self.grip = mask_from(grip, w, h)
        self.grip_lines = mask_from(lambda d, ss: grip(d, ss, True), w, h)
        # Eye shapes: almond, tilted inward.
        def eyes(d, ss, scale=1.0):
            for side, (ex, ey) in zip((-1, 1), self.eyes):
                L, H = fh * 0.043 * scale, fh * 0.0145 * scale
                tilt = side * 0.32
                pts = []
                for i in range(40):
                    a = 2 * math.pi * i / 40
                    x = math.cos(a) * L / 2
                    y = math.sin(a) * H / 2 * (1 - 0.45 * math.cos(a) * side)
                    pts.append(((ex + x * math.cos(tilt) - y * math.sin(tilt)) * ss,
                                (ey + x * math.sin(tilt) + y * math.cos(tilt)) * ss))
                d.polygon(pts, fill=255)
        self.eye_core = mask_from(lambda d, ss: eyes(d, ss, 0.62), w, h, ss=4)
        self.eye_iris = mask_from(lambda d, ss: eyes(d, ss, 1.0), w, h, ss=4)
        # Distance-ish fields for rim light: how close to the outline, from inside.
        inner = blur(self.body, fh * 0.012)
        self.rim = np.clip((self.body - inner) * 3.2, 0, 1) * self.body
        self.rim_wide = np.clip((self.body - blur(self.body, fh * 0.04)) * 2.0, 0, 1) * self.body
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        self.vv = (yy - self.top) / fh
        self.uu = (xx - self.cx) / fh
        # Cloth folds: long vertical bands that open out toward the hem.
        spread = 1 + 1.6 * np.clip(self.vv - 0.3, 0, None)
        self.folds = 0.5 + 0.5 * np.sin(self.uu / spread * 38 + 0.6 * np.sin(self.vv * 5))
        # Blade shading: brighter toward the cutting edge.
        self.blade_shine = blur(self.edge, fh * 0.02) * self.blade
        self.blade_rim = np.clip((self.blade - blur(self.blade, fh * 0.006)) * 3, 0, 1) * self.blade
        # Position along the blade edge, 0 at the shaft to 1 at the tip (for the gleam).
        pts = np.array(self.blade_inner, np.float32)[::-1]
        seg = np.r_[0, np.cumsum(np.hypot(*np.diff(pts, axis=0).T))]
        self.edge_pts, self.edge_s = pts, seg / seg[-1]


# -- the scene -----------------------------------------------------------------

class Scene:
    def __init__(self, w, h, frames, *, figure_scale=0.66, figure_top=0.27,
                 background=True, runes=True, seed=7):
        self.w, self.h, self.frames = w, h, frames
        self.background = background
        fh = h * figure_scale
        self.fig = Figure(w, h, w * 0.5, h * figure_top, fh)
        self.fh = fh
        rng = np.random.default_rng(seed)
        # Smoke: two layers that scroll up a whole tile (or two) per loop.
        self.smoke_a = periodic_noise(h, w, 3, 5, seed + 1)
        self.smoke_b = periodic_noise(h, w, 5, 4, seed + 2)
        self.hem_noise = periodic_noise(h, w, 9, 3, seed + 3)
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        self.yy, self.xx = yy / h, xx / w
        # Embers: each loops an integer number of times so the loop is seamless.
        n = int(140 * (w * h) / (1920 * 1080)) + 40
        self.embers = dict(
            x=rng.uniform(0.12, 0.88, n), phase=rng.random(n), cycles=rng.integers(1, 3, n),
            sway=rng.uniform(0.004, 0.02, n), sway_k=rng.integers(1, 4, n),
            size=rng.uniform(0.6, 1.8, n) * (h / 1080), heat=rng.uniform(0.5, 1, n))
        self.runes = self._rune_ring(seed) if runes else None
        self.vignette = np.clip(1.15 - 0.85 * (((self.xx - 0.5) * 1.25) ** 2 + ((self.yy - 0.48) * 1.35) ** 2) ** 0.8, 0, 1)

    def _rune_ring(self, seed):
        """A ring of glyphs behind the reaper's head; turns one glyph per loop."""
        rng = np.random.default_rng(seed + 9)
        size = int(self.fh * 0.95)
        ss = 2
        im = Image.new("L", (size * ss, size * ss), 0)
        d = ImageDraw.Draw(im)
        c = size * ss / 2
        r_out, r_in = c * 0.96, c * 0.78
        lw = max(1, int(size * 0.0035 * ss))
        d.ellipse((c - r_out, c - r_out, c + r_out, c + r_out), outline=150, width=lw)
        d.ellipse((c - r_in, c - r_in, c + r_in, c + r_in), outline=110, width=lw)
        d.ellipse((c - r_in * 0.6, c - r_in * 0.6, c + r_in * 0.6, c + r_in * 0.6), outline=60, width=lw)
        self.rune_count = 24
        rr = (r_out + r_in) / 2
        g = (r_out - r_in) * 0.32
        for k in range(self.rune_count):
            a = 2 * math.pi * k / self.rune_count
            gx, gy = c + rr * math.cos(a), c + rr * math.sin(a)
            # A glyph: three to five strokes on a 3x3 lattice, rotated to the ring.
            lattice = [(-1, -1), (0, -1), (1, -1), (-1, 0), (0, 0), (1, 0), (-1, 1), (0, 1), (1, 1)]
            for _ in range(rng.integers(3, 6)):
                p, q = rng.choice(9, 2, replace=False)
                (ax, ay), (bx, by) = lattice[p], lattice[q]
                rot = a + math.pi / 2
                def tr(x, y):
                    return (gx + (x * math.cos(rot) - y * math.sin(rot)) * g,
                            gy + (x * math.sin(rot) + y * math.cos(rot)) * g)
                d.line(tr(ax, ay) + tr(bx, by), fill=235, width=lw)
        # Spokes from inner circle toward the head.
        for k in range(12):
            a = 2 * math.pi * (k + 0.5) / 12
            d.line((c + r_in * 0.6 * math.cos(a), c + r_in * 0.6 * math.sin(a),
                    c + r_in * math.cos(a), c + r_in * math.sin(a)), fill=70, width=lw)
        return im.resize((size, size), Image.LANCZOS)

    def frame(self, i, *, eye_color=EMBER, alpha_out=False):
        t = i / self.frames  # 0..1 over the loop
        w, h, F, fh = self.w, self.h, self.fig, self.fh
        tau = 2 * math.pi
        img = np.zeros((h, w, 3), np.float32)
        alpha = np.zeros((h, w), np.float32)
        breath = 0.5 + 0.5 * math.sin(tau * t * 2)
        flare = math.exp(-((t - 0.55) / 0.05) ** 2)  # the eyes flare once per loop

        if self.background:
            # Deep backdrop with a warm under-glow behind the figure.
            img[:] = VOID
            glow = np.exp(-(((self.xx - 0.5) / 0.32) ** 2 + ((self.yy - 0.62) / 0.42) ** 2))
            img = add(img, EMBER_DEEP, glow * (0.16 + 0.05 * breath))
            img = add(img, rgb("#24142a"), np.exp(-(((self.xx - 0.5) / 0.6) ** 2 + ((self.yy - 0.3) / 0.5) ** 2)) * 0.5)
            # Far smoke, scrolling up.
            sa = np.roll(self.smoke_a, -int(t * h), axis=0)
            sb = np.roll(self.smoke_b, -int(t * 2 * h), axis=0)
            far = smoothstep(0.42, 0.9, sa * 0.65 + sb * 0.35)
            img = comp(img, SMOKE * (0.7 + 0.6 * glow[..., None]), far * 0.55)
            img = add(img, EMBER, far * glow * 0.12)
            alpha[:] = 1

        # Rune ring behind the head, slowly turning and pulsing.
        if self.runes is not None:
            angle = 360 / self.rune_count * t
            ring = self.runes.rotate(-angle, resample=Image.BICUBIC)
            rs = ring.size[0]
            hx, hy = F.p(0.012, 0.17)
            ox, oy = int(hx - rs / 2), int(hy - rs / 2)
            layer = Image.new("L", (w, h), 0)
            layer.paste(ring, (ox, oy))
            rm = np.asarray(layer, np.float32) / 255
            rglow = blur(rm, fh * 0.008)
            k = 0.55 + 0.3 * breath + 0.6 * flare
            img = add(img, EMBER, rglow * 0.9 * k)
            img = add(img, GOLD, rm * 0.55 * k)
            if not self.background:
                alpha = np.maximum(alpha, np.clip(rglow * 1.2 + rm, 0, 1) * 0.85)

        # The scythe blade, behind the figure.
        bl = F.blade
        steel = STEEL * 0.55 + (BONE * 0.55) * F.blade_shine[..., None]
        img = comp(img, steel, bl)
        img = add(img, GOLD, F.edge * 0.9)
        img = add(img, EMBER, blur(F.edge, fh * 0.01) * 1.4 * (0.6 + 0.4 * breath))
        img = add(img, EMBER_DEEP, F.blade_rim * 0.7)
        # Gleam racing along the edge from the shaft to the tip.
        g = (t - 0.18) / 0.22
        if 0 <= g <= 1:
            s = np.interp(g, [0, 1], [0, 1])
            px = np.interp(s, F.edge_s, F.edge_pts[:, 0])
            py = np.interp(s, F.edge_s, F.edge_pts[:, 1])
            gl = np.exp(-(((self.xx * w - px) ** 2 + (self.yy * h - py) ** 2) / (fh * 0.03) ** 2))
            star = gl * F.edge * 3 + gl ** 3 * 0.9
            img = add(img, EMBER_CORE, star * math.sin(math.pi * g))
        alpha = np.maximum(alpha, bl)

        # Robe hem dissolves into smoke, and the dissolve drifts.
        hn = np.roll(self.hem_noise, -int(t * h), axis=0)
        hem = smoothstep(0.62, 0.98, F.vv + (hn - 0.5) * 0.35)
        body = F.body * (1 - hem)
        tatter = F.body * hem * smoothstep(0.55, 0.75, hn) * (1 - smoothstep(0.9, 1.08, F.vv))  # wisps
        cloth = CLOTH * (0.55 + 0.45 * F.folds[..., None])
        cloth = cloth * (1 - 0.45 * np.clip(F.vv, 0, 1)[..., None])
        img = comp(img, cloth, body)
        img = comp(img, SMOKE * 0.9, tatter * 0.6)
        # Rim light from the embers behind: hot low down, gold near the hood.
        lowness = np.clip(F.vv, 0, 1)[..., None]
        rim_col = GOLD * (1 - lowness) + EMBER * lowness
        img = add(img, rim_col, F.rim * (0.55 + 0.25 * breath) * (1 - hem))
        img = add(img, EMBER_DEEP, F.rim_wide * 0.18 * (1 - hem))
        img = add(img, GOLD, F.seams * 0.75 * (1 - hem))
        alpha = np.maximum(alpha, body + tatter * 0.6)

        # The face: a void, with depth.
        img = comp(img, VOID, F.face_soft)
        img = comp(img, VOID * 0, F.face * 0.9)

        # Eyes: core, iris and bloom. They breathe and flare.
        e = 0.9 + 0.3 * breath + 1.1 * flare
        iris = F.eye_iris
        img = add(img, eye_color * 0.9, iris * e)
        img = add(img, EMBER_CORE, F.eye_core * (0.8 + 0.6 * flare))
        bloom_s = blur(iris, fh * 0.012) * 1.6
        bloom_w = blur(iris, fh * 0.05) * 3.0
        img = add(img, eye_color, bloom_s * e * 0.9 + bloom_w * e * 0.55)
        alpha = np.maximum(alpha, np.clip(bloom_w * e * 0.6, 0, 1))

        # The shaft and the hand, in front of the robe.
        img = comp(img, rgb("#241a16"), F.shaft_m)
        img = add(img, EMBER, blur(F.shaft_m, fh * 0.004) * F.rim_wide * 0.4)
        img = add(img, GOLD, F.seams * F.shaft_m * 0.9)
        img = comp(img, rgb("#120d0c"), F.grip * F.shaft_m)
        img = add(img, GOLD, F.grip_lines * 0.6)
        alpha = np.maximum(alpha, F.shaft_m)

        # Near smoke, curling around the hem in front of the figure.
        if self.background:
            sa2 = np.roll(self.smoke_b, -int(t * 3 * h), axis=0)
            near = smoothstep(0.55, 0.95, sa2) * smoothstep(0.55, 1.0, self.yy)
            img = comp(img, SMOKE * 1.1, near * 0.55)
            img = add(img, EMBER_DEEP, near * 0.12)

        # Embers rising.
        E = self.embers
        life = (E["phase"] + t * E["cycles"]) % 1.0
        ey = 1.02 - life * 0.95
        ex = E["x"] + E["sway"] * np.sin(tau * (t * E["sway_k"] + E["phase"] * 3))
        fade = np.sin(np.pi * life) ** 1.5 * E["heat"]
        dots = Image.new("L", (w, h), 0)
        dd = ImageDraw.Draw(dots)
        for x, y, s, f in zip(ex * w, ey * h, E["size"], fade):
            r = s * 1.6
            dd.ellipse((x - r, y - r, x + r, y + r), fill=int(255 * min(1.0, f)))
        dots_a = np.asarray(dots, np.float32) / 255
        img = add(img, EMBER_CORE, dots_a * 0.9)
        img = add(img, EMBER, blur(dots_a, max(1.5, fh * 0.006)) * 2.2)
        if not self.background:
            alpha = np.maximum(alpha, np.clip(blur(dots_a, max(1.5, fh * 0.006)) * 2 + dots_a, 0, 1))

        # Bloom on everything bright.
        lum = img.max(axis=2)
        bright = np.clip(lum - 0.55, 0, None)
        bloom = blur_f(bright, fh * 0.02)
        img = add(img, EMBER * 0.7 + EMBER_CORE * 0.3, bloom * 0.8)

        if self.background:
            img *= self.vignette[..., None]
            # Fine grain, the same each loop so it never flickers at the seam.
            rng = np.random.default_rng(1000 + i)
            img += (rng.random((h, w), np.float32)[..., None] - 0.5) * 0.012

        img = np.clip(img, 0, 1)
        # Tone: gentle filmic curve.
        img = img ** 0.95
        out = (img * 255 + 0.5).astype(np.uint8)
        if alpha_out:
            a = (np.clip(alpha, 0, 1) * 255 + 0.5).astype(np.uint8)
            return Image.fromarray(np.dstack([out, a]), "RGBA")
        return Image.fromarray(out, "RGB")

    def eye_spots(self):
        """Normalised eye positions, for the live wallpaper's reactive glow."""
        return [{"x": x / self.w, "y": y / self.h} for x, y in self.fig.eyes]


# -- outputs -------------------------------------------------------------------

_SCENE = None


def _init(args):
    global _SCENE
    _SCENE = Scene(*args[0], **args[1])


def _render(job):
    i, path, kw = job
    _SCENE.frame(i, **kw).save(path, optimize=False, compress_level=1)
    return path


def render_frames(scene_args, scene_kw, frames, folder, kw=None, workers=None):
    folder.mkdir(parents=True, exist_ok=True)
    jobs = [(i, folder / f"f{i:04d}.png", kw or {}) for i in range(frames)]
    workers = workers or max(1, (os.cpu_count() or 2))
    with ProcessPoolExecutor(workers, initializer=_init, initargs=((scene_args, scene_kw),)) as pool:
        for _ in pool.map(_render, jobs, chunksize=2):
            pass
    return [j[1] for j in jobs]


def encode_mp4(folder, fps, out, crf=20):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(fps), "-i",
                    str(folder / "f%04d.png"), "-c:v", "libx264", "-preset", "slow", "-crf", str(crf),
                    "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(out)], check=True)


def wallpaper(frames, fps, scale):
    w, h = int(1920 * scale), int(1080 * scale)
    dest = ROOT / "packages/reaper-os-desktop"
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        render_frames((w, h, frames), {}, frames, tmp)
        encode_mp4(tmp, fps, dest / "wallpaper.mp4")
        shutil.copy(tmp / "f0000.png", tmp / "still.png")
        Image.open(tmp / f"f{int(frames * 0.55):04d}.png").save(dest / "wallpaper.png", optimize=True)
    scene = Scene(w, h, frames)
    (dest / "wallpaper.json").write_text(json.dumps({"loop_seconds": frames / fps,
                                                     "eyes": scene.eye_spots()}, indent=2) + "\n")
    print("wallpaper:", dest / "wallpaper.mp4")


def preview(frames, fps, scale, out):
    w, h = int(1920 * scale) // 2 * 2, int(1080 * scale) // 2 * 2
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        render_frames((w, h, frames), {}, frames, tmp)
        encode_mp4(tmp, fps, out, crf=23)
        Image.open(tmp / f"f{int(frames * 0.55):04d}.png").save(out.with_suffix(".png"))
    print("preview:", out)


def splash(frames, scale):
    """Transparent frames for the Plymouth theme (figure only, no backdrop)."""
    size = int(520 * scale)
    dest = ROOT / "packages/reaper-os-plymouth/reaper"
    for old in dest.glob("frame-*.png"):
        old.unlink()
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        kw = dict(figure_scale=0.58, figure_top=0.3)
        render_frames((size, size, frames), dict(background=False, **kw), frames, tmp,
                      kw={"alpha_out": True})
        for i in range(frames):
            Image.open(tmp / f"f{i:04d}.png").save(dest / f"frame-{i:02d}.png", optimize=True)
    # The boot progress line: an ember streak that the script stretches.
    yy, xx = np.mgrid[0:6, 0:400].astype(np.float32)
    a = np.exp(-((yy - 2.5) / 1.6) ** 2) * (0.35 + 0.65 * xx / 399)
    c = EMBER * (1 - xx[..., None] / 399) + EMBER_CORE * (xx[..., None] / 399)
    Image.fromarray(np.dstack([c * 255, a[..., None] * 255]).astype(np.uint8), "RGBA").save(dest / "bar.png")
    print("splash frames:", frames)


def bootmenu():
    """640x480 BIOS menu background: the reaper above the menu box."""
    w, h = 640, 480
    s = Scene(w, h, 60, figure_scale=0.3, figure_top=0.1)
    im = s.frame(33)
    shade = Image.new("L", (w, h), 0)
    ImageDraw.Draw(shade).rectangle((0, 168, w, h), fill=120)
    shade = shade.filter(ImageFilter.GaussianBlur(14))
    dark = Image.new("RGB", (w, h), (5, 4, 5))
    Image.composite(dark, im, shade).save(ROOT / "profile/syslinux/splash.png", optimize=True)
    print("boot menu splash")


def logo():
    """Reaper OS icons: the painted reaper at 128 px and up, the flat sigil below."""
    size = 1024
    s = Scene(size, size, 60, figure_scale=0.6, figure_top=0.26, background=False, runes=True)
    im = s.frame(33, alpha_out=True)
    disc = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(disc).ellipse((20, 20, size - 20, size - 20), fill=(13, 11, 12, 255),
                                 outline=(201, 162, 74, 255), width=14)
    mark = Image.alpha_composite(disc, im)
    circle = Image.new("L", (size, size), 0)
    ImageDraw.Draw(circle).ellipse((20, 20, size - 20, size - 20), fill=255)
    mark.putalpha(Image.fromarray(np.minimum(np.asarray(mark.getchannel("A")), np.asarray(circle))))
    dest = ROOT / "packages/reaper-os-desktop/icons"
    dest.mkdir(parents=True, exist_ok=True)
    for old in dest.glob("*.png"):
        old.unlink()
    for px in (16, 22, 24, 32, 48, 64):
        sigil(px).save(dest / f"reaper-os-{px}.png", optimize=True)
    for px in (128, 256, 512):
        mark.resize((px, px), Image.LANCZOS).save(dest / f"reaper-os-{px}.png", optimize=True)
    print("logo")


# -- the flat sigil (small icons) ----------------------------------------------

def sigil(size, disc=True):
    """Flat Reaper OS mark: a hood with ember eyes under a scythe blade.
    Drawn as shapes so it stays crisp down to 16 px."""
    ss = 4
    S = size * ss
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    col = lambda a, k=255: tuple(int(v * 255) for v in a) + (k,)
    P = lambda u, v: (u * S, v * S)
    if disc:
        d.ellipse((S * 0.02, S * 0.02, S * 0.98, S * 0.98), fill=col(OBSIDIAN),
                  outline=col(GOLD), width=max(ss, int(S * 0.04)))
    # Shaft: from the blade's root at top right down past the hood.
    d.line(P(0.66, 0.16) + P(0.76, 0.86), fill=col(GOLD), width=max(ss, int(S * 0.038)))
    # Blade: two arcs that meet in a point at the left tip.
    def arc(cx, cy, r, a0, a1, n=40):
        return [P(cx + r * math.cos(math.radians(a0 + (a1 - a0) * k / n)),
                  cy + r * math.sin(math.radians(a0 + (a1 - a0) * k / n))) for k in range(n + 1)]
    outer = arc(0.47, 0.5, 0.36, -58, -178)
    tip = outer[-1]
    inner = arc(0.51, 0.585, 0.37, -169, -63)
    d.polygon(outer + [tip] + inner, fill=col(BONE))
    d.line(inner, fill=col(EMBER), width=max(ss, int(S * 0.012)))
    # Hood: pointed peak, curved shoulders, wide hem.
    left = Figure.smooth([(0.5, 0.21), (0.43, 0.3), (0.395, 0.43), (0.33, 0.58),
                          (0.24, 0.72), (0.2, 0.83)], 10)
    right = [(1 - u, v) for u, v in reversed(left)]
    hood = [P(u, v) for u, v in left + right]
    d.polygon(hood, fill=col(rgb("#2b2326")), outline=col(GOLD), width=max(ss, int(S * 0.014)))
    face = [P(u, v) for u, v in Figure.smooth([(0.5, 0.29), (0.45, 0.36), (0.44, 0.46),
                                                (0.5, 0.54), (0.56, 0.46), (0.55, 0.36), (0.5, 0.29)], 8)]
    d.polygon(face, fill=col(VOID))
    # Eyes: angled ember slits with hot cores.
    for side in (-1, 1):
        ex, ey = 0.5 + side * 0.027, 0.435
        pts = []
        for k in range(24):
            t = 2 * math.pi * k / 24
            x, y = math.cos(t) * 0.028, math.sin(t) * 0.011 * (1 + 0.5 * math.cos(t) * side)
            rot = side * 0.35
            pts.append(P(ex + x * math.cos(rot) - y * math.sin(rot), ey + x * math.sin(rot) + y * math.cos(rot)))
        d.polygon(pts, fill=col(EMBER))
        d.ellipse(P(ex - 0.01, ey - 0.005) + P(ex + 0.01, ey + 0.005), fill=col(EMBER_CORE))
    out = im.resize((size, size), Image.LANCZOS)
    if size >= 48:
        # A little ember bloom around the eyes on larger sizes.
        a = np.asarray(out, np.float32) / 255
        eyes = np.clip((a[..., 0] - a[..., 2]) - 0.5, 0, 1) * 2
        bloom = blur(eyes, size * 0.03) * 1.5
        a[..., :3] += EMBER * bloom[..., None] * a[..., 3:4]
        out = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), "RGBA")
    return out


def noise_tex(size=256, seed=5):
    """Seamless (both ways) grey noise for the slash shader."""
    rng = np.random.default_rng(seed)
    out = np.zeros((size, size), np.float32)
    amp, total = 1.0, 0.0
    for o in range(5):
        n = 4 * 2 ** o
        g = rng.random((n, n)).astype(np.float32)
        big = np.tile(g, (3, 3))
        im = Image.fromarray(big, "F").resize((size * 3, size * 3), Image.BICUBIC)
        out += amp * np.asarray(im, np.float32)[size:2 * size, size:2 * size]
        total += amp
        amp *= 0.55
    out = (out - out.min()) / (out.max() - out.min())
    return Image.fromarray((out * 255).astype(np.uint8), "L")


def cover(w=1920, h=1080):
    """What the slash cuts through after login: the reaper over the void, and the name."""
    from PIL import ImageFont
    s = Scene(w, h, 60, figure_scale=0.5, figure_top=0.2)
    im = s.frame(33).convert("RGBA")
    # Darken toward the edges a touch more than the wallpaper does.
    d = ImageDraw.Draw(im)
    font = ImageFont.truetype("/usr/share/fonts/truetype/crosextra/Caladea-Bold.ttf", int(h * 0.05))
    text = "R E A P E R   O S"
    tw = d.textlength(text, font=font)
    y = int(h * 0.82)
    glow = Image.new("L", (w, h), 0)
    ImageDraw.Draw(glow).text(((w - tw) / 2, y), text, font=font, fill=255)
    halo = glow.filter(ImageFilter.GaussianBlur(h * 0.012))
    im.paste(Image.new("RGBA", (w, h), (255, 122, 47, 255)), (0, 0), halo.point(lambda v: int(v * 0.8)))
    im.paste(Image.new("RGBA", (w, h), (232, 220, 200, 255)), (0, 0), glow)
    return im.convert("RGB")


def glow_sprite(color, size=256):
    """A soft round glow with a hot centre, for the wallpaper's reactive eyes."""
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    r = np.hypot(xx - size / 2 + 0.5, yy - size / 2 + 0.5) / (size / 2)
    a = np.exp(-(r / 0.38) ** 2) * 0.8 + np.exp(-(r / 0.12) ** 2) * 0.6
    a = np.clip(a * (1 - smoothstep(0.85, 1.0, r)), 0, 1)
    core = np.exp(-(r / 0.1) ** 2)[..., None]
    rgbv = np.clip(color * (1 - core) + EMBER_CORE * core * (color.sum() > 1.2), 0, 1)
    out = np.dstack([rgbv * 255, a[..., None] * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("what", choices=("wallpaper", "splash", "bootmenu", "logo", "slash", "all", "preview"))
    ap.add_argument("--frames", type=int, default=None)
    ap.add_argument("--fps", type=int, default=30)
    ap.add_argument("--scale", type=float, default=1.0)
    ap.add_argument("--out", type=Path, default=Path("preview.mp4"))
    a = ap.parse_args()
    if a.what in ("wallpaper", "all"):
        wallpaper(a.frames or 240, a.fps, a.scale)
    if a.what in ("splash", "all"):
        splash(a.frames if a.what == "splash" and a.frames else 32, a.scale)
    if a.what in ("bootmenu", "all"):
        bootmenu()
    if a.what in ("logo", "all"):
        logo()
    if a.what in ("slash", "all"):
        q = ROOT / "packages/reaper-os-desktop/quickshell"
        noise_tex().save(q / "noise.png", optimize=True)
        cover().save(q / "cover.jpg", quality=92)
        for name, c in (("ember", EMBER), ("wound", WOUND), ("ash", rgb("#7d7478"))):
            glow_sprite(c).save(q / f"glow-{name}.png", optimize=True)
        print("slash and glow assets")
    if a.what == "preview":
        preview(a.frames or 120, a.fps, a.scale, a.out.resolve())


if __name__ == "__main__":
    main()
