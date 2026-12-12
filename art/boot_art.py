#!/usr/bin/env python3
"""Reaper OS boot art, in the moodboard's pixel style.

The splash tells the moodboard's evolution row: an ember flickers on a patch of
grass before the moon, swells and becomes a small hooded wisp holding the
flame, the wisp grows into the reaper (cape snapping up as he arrives), and he
then idles while the system starts. Plymouth plays the arrival once and loops
his idle.

    python3 art/boot_art.py splash     # Plymouth frames, bar, entry, bullet
    python3 art/boot_art.py preview    # /tmp/boot-strip.png, every frame
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pixkit import (CLEAR, C, bayer, despeckle, ellipse, neighbours4, poly, ramp,  # noqa: E402
                    shift, stamp, to_rgb, up)
import reaper_sprite as rs  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
SW, SH = 96, 72              # the splash stage, in art pixels
GROUND = 62                  # feet rest on this row
CX = 42                      # body centre x
FRAMES = 64
INTRO = 48                   # frames 0..47 play once, 48..63 loop
LOOP_FROM = INTRO

# Arrival timeline (frame ranges).
FLAME = range(0, 14)
TO_WISP = range(14, 20)
WISP = range(20, 32)
TO_REAPER = range(32, 40)
ARRIVE = range(40, 48)       # the alert pose: cape snaps up as he arrives
IDLE = range(48, 64)


# -- the ember ------------------------------------------------------------------

def flame(t, height=12.0, width=7.0, seed=0):
    """A teardrop of fire in hard bands. t is the flicker phase (0..1)."""
    h, w = int(height) + 6, int(width) + 8
    c = np.full((h, w), CLEAR, np.uint8)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    base = h - 2
    hf = height * (1 + 0.10 * math.sin(2 * math.pi * t * 2) + 0.05 * math.sin(2 * math.pi * t * 5 + seed))
    v = (base - yy) / hf                                  # 0 at the base, 1 at the tip
    sway = 1.6 * math.sin(2 * math.pi * (t * 2)) * np.clip(v, 0, 1) ** 1.6
    cx = w / 2 + sway
    vv = np.clip(v, 0, 1)
    hw = width / 2 * (1 - vv) ** 0.85 * np.clip((v + 0.22) / 0.34, 0, 1) ** 0.55
    inside = (np.abs(xx + 0.5 - cx) <= hw) & (v >= -0.12) & (v <= 1)
    inside = despeckle(inside)
    heat = 1 - np.abs(xx + 0.5 - cx) / np.maximum(hw, 0.5) * 0.75 - vv * 0.85
    col = ramp(np.clip(heat * 1.15, 0, 1), [C("ru1"), C("ru2"), C("ru3"), C("ru4"), C("cr2")], sharp=3.2)
    c[inside] = col[inside]
    # A loose tongue that breaks from the tip now and then.
    if (t * 4) % 1 < 0.5:
        ty = int(base - hf - 2 - (t * 8) % 2)
        tx = int(round(w / 2 + sway[min(max(ty, 0), h - 1), 0] * 0 + 1.5 * math.sin(2 * math.pi * t * 2)))
        if 0 <= ty < h - 1:
            c[ty:ty + 2, tx] = C("ru2")
            c[ty + 1, tx] = C("ru1")
    return c


# -- the wisp -------------------------------------------------------------------

WW, WH = 30, 30


def wisp(i):
    """The small hooded figure, a lantern-flame held out in one hand."""
    c = np.full((WH, WW), CLEAR, np.uint8)
    w, h = WW, WH
    bob = round(math.sin(2 * math.pi * i / 12))
    gy = WH - 2                                            # ground row
    bx = 12
    hy = 13 + bob * 0.5
    hood = ellipse(bx + 0.5, hy, 5.4, 5.2, w, h)
    tip = poly([(bx - 4, hy - 3), (bx - 8, hy - 1 + bob * 0.3), (bx - 9, hy + 2), (bx - 5, hy + 1)], w, h)
    hood |= tip
    body = poly([(bx - 4, hy + 3), (bx + 4, hy + 3), (bx + 7, gy - 1), (bx + 4, gy), (bx + 2, gy - 1),
                 (bx - 1, gy), (bx - 3, gy - 1), (bx - 6, gy), (bx - 7, gy - 1)], w, h)
    face = ellipse(bx + 2.0, hy + 1.0, 3.0, 2.6, w, h) & hood
    arm = poly([(bx + 3, hy + 6), (bx + 8, hy + 7), (bx + 8, hy + 9), (bx + 3, hy + 9)], w, h)
    hand = ellipse(bx + 9, hy + 8, 1.4, 1.4, w, h)

    def cloth(mask, base, dark, lightc, rim, inside):
        mask = despeckle(mask)
        c[mask] = base
        out = ~inside
        lit = mask & (shift(out, 0, 1) | shift(out, -1, 0))
        lit &= np.arange(h)[:, None] < gy - 3
        dim = mask & (shift(out, 0, -1) | shift(out, 1, 0)) & ~lit
        c[dim] = dark
        c[lit] = rim
        c[mask & ~lit & ~dim & shift(lit & shift(out, 0, 1), 0, 1)] = lightc
        return mask

    cloth(body, C("ck2"), C("ck1"), C("ck3"), C("ru1"), body | hood)
    c[body & (np.arange(h)[:, None] >= gy - 2) & (c == C("ck2"))] = C("ck1")
    cloth(arm & ~hood, C("ck2"), C("ck1"), C("ck3"), C("ru1"), arm | hood | body)
    cloth(hood, C("ck2"), C("ck1"), C("ck3"), C("ru1"), hood)
    c[hood & neighbours4(hood) & ~shift(hood, 0, 1)] = C("ru1")
    c[face] = C("ink0")
    blink = i % 12 == 7
    ey = int(round(hy + 1))
    for ex in (bx + 1, bx + 3):
        if face[ey, ex]:
            c[ey, ex] = C("ru1") if blink else C("ru3")
    c[hand] = C("tp2")
    # Outline, then the little flame above the hand (it carries its own light).
    solid = c != CLEAR
    c[neighbours4(solid) & ~solid] = C("ink0")
    f = flame((i % 12) / 12, height=5, width=3.4, seed=1)
    stamp(c, f, bx + 9 - f.shape[1] // 2, int(hy + 7) - f.shape[0] + 1)
    return c


# -- the stage ------------------------------------------------------------------

def moon_layer():
    c = np.full((SH, SW), CLEAR, np.uint8)
    mx, my, mr = 64.0, 25.0, 17.0
    yy, xx = np.mgrid[0:SH, 0:SW].astype(np.float32)
    d = np.hypot(xx + 0.5 - mx, yy + 0.5 - my)
    disc = d <= mr
    # Lit from the upper right: a flat face with a dithered terminator low left.
    lx, ly = (xx + 0.5 - mx) / mr, (yy + 0.5 - my) / mr
    v = np.clip(0.75 + 0.35 * lx - 0.25 * ly, 0, 1)
    col = ramp(v, [C("tp1"), C("tp2"), C("cr0"), C("cr1")], sharp=3.0)
    c[disc] = col[disc]
    for cx_, cy_, r in ((58, 21, 3.2), (69, 31, 2.4), (62, 33, 1.6), (71, 18, 1.5)):
        cr = ellipse(cx_, cy_, r, r, SW, SH) & disc
        c[cr] = C("tp2")
        c[cr & ~shift(cr, 1, 1) & disc] = C("tp1")
    # One long tapered cloud drifting across the lower moon, lit along its top.
    for (x0, x1, y, th) in ((44, 90, 34, 1.5), (60, 84, 38, 1.0)):
        f = np.clip((xx - x0) / (x1 - x0), 0, 1)
        half = th * np.clip(np.sin(np.pi * f), 0, 1) ** 0.7
        mid = y + 0.6 * np.sin(f * 5)
        cloud = (xx >= x0) & (xx <= x1) & (np.abs(yy + 0.5 - mid) <= half)
        cloud = despeckle(cloud)
        c[cloud] = C("sl0")
        c[cloud & ~shift(cloud, 0, 1) & disc] = C("sl2")
        c[cloud & ~shift(cloud, 0, 1) & ~disc] = C("sl1")
    return c


def ground_layer(t):
    """A patch of dark earth with ochre grass that sways, fading out at the sides."""
    c = np.full((SH, SW), CLEAR, np.uint8)
    yy, xx = np.mgrid[0:SH, 0:SW].astype(np.float32)
    B = bayer(SH, SW)
    hump = GROUND + 1 + ((xx - CX) / 30) ** 2 * 3
    edge = np.clip(1 - np.abs(xx - CX) / 40, 0, 1)
    earth = (yy >= hump) & (yy < GROUND + 7) & (edge * 1.4 > B)
    c[earth] = C("ink2")
    c[earth & (yy < hump + 1)] = C("oc0")
    rng = np.random.default_rng(5)
    for _ in range(46):
        x = float(rng.normal(CX, 15))
        if abs(x - CX) > 36:
            continue
        hb = rng.integers(3, 7) * (1 - abs(x - CX) / 46)
        root = GROUND + 1 + ((x - CX) / 30) ** 2 * 3
        ph = rng.random()
        lean = 0.6 * math.sin(2 * math.pi * (t + ph * 0.3)) + rng.normal(0, 0.4)
        top_col = C("oc3") if x > CX + 2 else C("oc2")
        for k in range(int(hb) + 1):
            f = k / max(hb, 1)
            px, py = int(round(x + lean * f * f * 2)), int(round(root - k))
            if 0 <= px < SW and 0 <= py < SH:
                c[py, px] = top_col if f > 0.6 else (C("oc1") if f > 0.25 else C("oc0"))
    return c


def dissolve(a, b, p, from_bottom=False):
    """Swap sprite a for sprite b over p in 0..1, in ordered-dither steps."""
    h, w = a.shape
    B = bayer(h, w)
    if from_bottom:
        rows = np.linspace(1, 0, h)[:, None]
        thr = np.clip(p * 1.6 - rows * 0.6, 0, 1)
    else:
        thr = np.full((h, w), p, np.float32)
    show_b = B < thr
    out = np.where(show_b, b, a)
    # Sparks on the seam where the change is happening.
    seam = (b != CLEAR) & (np.abs(B - thr) < 0.07) & (thr > 0) & (thr < 1)
    out[seam] = C("ru3")
    return out


def reveal(a, b, p):
    """b rises out of a from the ground up, behind a ragged line of fire that
    climbs its silhouette; a stays above the line."""
    h, w = a.shape
    sil = b != CLEAR
    rows = np.nonzero(sil.any(axis=1))[0]
    top, bottom = rows.min(), rows.max()
    base = bottom + 1 - p * (bottom - top + 3)
    xs = np.arange(w)
    rng = np.random.default_rng(int(p * 100))
    cut = np.round(base + 1.4 * np.sin(xs * 0.8 + p * 9) + rng.integers(-1, 2, w)).astype(int)
    below = np.arange(h)[:, None] >= cut[None, :]
    out = np.where(below, np.where(sil, b, CLEAR), a).astype(np.uint8)
    edge = sil & below & ~shift(below, 0, 1)
    out[edge] = C("ru3")
    out[shift(edge, 0, 1) & sil & below] = C("ru1")
    # Tongues licking up from the line.
    tongue = shift(edge, 0, -1) & (rng.random((h, w)) < 0.35) & (out == CLEAR) | (shift(edge, 0, -1) & (a != CLEAR) & (rng.random((h, w)) < 0.35))
    out[tongue] = C("ru2")
    out[shift(tongue, 0, -1) & (rng.random((h, w)) < 0.3) & (out == CLEAR)] = C("ru4")
    return out


def at_stage(sprite, x, y):
    c = np.full((SH, SW), CLEAR, np.uint8)
    stamp(c, sprite, x, y)
    return c


def reaper_stage(mood, i):
    s = rs.build(mood, i)
    return at_stage(s, CX - rs.BX, GROUND - rs.GROUND)


def flame_stage(i, grow=0.0):
    f = flame((i % 7) / 7 + i * 0.013, height=9 + 5 * grow, width=6 + 2 * grow, seed=i % 3)
    return at_stage(f, CX - f.shape[1] // 2, GROUND - f.shape[0] + 2)


def wisp_stage(i):
    return at_stage(wisp(i), CX - 12, GROUND - WH + 2)


def embers(i, n=4, rise=1.0):
    """Loose sparks drifting up from the ground; a fixed set that loops."""
    c = np.full((SH, SW), CLEAR, np.uint8)
    rng = np.random.default_rng(9)
    for k in range(n):
        x0 = CX + rng.integers(-14, 14)
        speed = rng.uniform(0.6, 1.2) * rise
        ph = rng.random() * 40
        y = GROUND - 2 - ((i * speed + ph) % 34)
        x = x0 + round(1.5 * math.sin((i + ph) / 3))
        if 0 <= y < SH and 0 <= x < SW:
            c[int(y), int(x)] = C("ru3") if (i + k) % 5 else C("ru4")
    return c


def figure(i):
    if i in FLAME:
        return flame_stage(i, grow=max(0, (i - 8) / 6))
    if i in TO_WISP:
        p = (i - TO_WISP.start + 1) / (len(TO_WISP) + 1)
        return reveal(flame_stage(i, grow=1.0 + p), wisp_stage(0), p)
    if i in WISP:
        return wisp_stage(i - WISP.start)
    if i in TO_REAPER:
        p = (i - TO_REAPER.start + 1) / (len(TO_REAPER) + 1)
        return reveal(wisp_stage(i - WISP.start), reaper_stage("alert", 0), p)
    if i in ARRIVE:
        return reaper_stage("alert", i - ARRIVE.start)
    return reaper_stage("idle", i - IDLE.start)


def frame(i):
    c = moon_layer()
    for layer in (ground_layer((i % 16) / 16), figure(i), embers(i, n=5 if i < INTRO else 3)):
        stamp(c, layer, 0, 0)
    return c


# -- outputs ------------------------------------------------------------------

def splash():
    dest = ROOT / "packages/reaper-os-plymouth/reaper"
    for old in list(dest.glob("frame-*.png")) + list(dest.glob("small-*.png")):
        old.unlink()
    for i in range(FRAMES):
        im = to_rgb(frame(i), alpha=True)
        up(im, 3).save(dest / f"frame-{i:02d}.png", optimize=True)
        up(im, 2).save(dest / f"small-{i:02d}.png", optimize=True)
    # Progress: two rows of fire, uniform along x so the script can stretch it.
    bar = np.zeros((2, 1), np.uint8)
    bar[0, 0], bar[1, 0] = C("ru3"), C("ru1")
    up(to_rgb(bar, alpha=True), 3).save(dest / "bar.png")
    track = np.full((4, 66), C("ink0"), np.uint8)
    track[1:3, 1:65] = C("ck1")
    up(to_rgb(track, alpha=True), 3).save(dest / "track.png")
    # The disk password box: a notched pixel frame, and a rust diamond bullet.
    e = np.full((12, 84), C("ink1"), np.uint8)
    e[0, :], e[-1, :], e[:, 0], e[:, -1] = C("tp0"), C("tp0"), C("tp0"), C("tp0")
    e[1, 1:-1] = C("ink3")
    for y, x in ((0, 0), (0, -1), (-1, 0), (-1, -1)):
        e[y, x] = CLEAR
    up(to_rgb(e, alpha=True), 3).save(dest / "entry.png")
    b = np.full((3, 3), CLEAR, np.uint8)
    b[1, :], b[:, 1] = C("ru2"), C("ru2")
    b[1, 1] = C("ru4")
    up(to_rgb(b, alpha=True), 3).save(dest / "bullet.png")
    print("splash")


def preview(path="/tmp/boot-strip.png"):
    rows = []
    for r in range(0, FRAMES, 16):
        rows.append(np.hstack([np.where(frame(i) == CLEAR, C("ink1"), frame(i)) for i in range(r, r + 16)]))
    up(to_rgb(np.vstack(rows)), 2).save(path)
    print(path)


if __name__ == "__main__":
    {"splash": splash, "preview": preview}[sys.argv[1] if len(sys.argv) > 1 else "splash"]()
