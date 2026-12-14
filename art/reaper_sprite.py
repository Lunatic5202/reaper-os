#!/usr/bin/env python3
"""The reaper, Reaper OS's companion: a small hooded figure with a tattered
cape and a wooden scythe, built pixel by pixel at his native size (72x60 cells)
from the moodboard palette. Seven moods, told only through the cape, the eyes
and the scythe:

    idle       breathes, cape stirs in the wind, blinks now and then
    sleeping   sits hunched, eyes shut, scythe laid in the grass
    curious    tilts his hood one way, then the other, one eye wider
    working    sweeps the scythe low and steady, eyes narrowed
    excited    hops, cape flaring wide, scythe raised
    concerned  hunched and wrapped tight, eyes drooping, a small tremble
    alert      stands tall, cape snapping up, scythe ready, eyes wide
    rain       hood pulled low, cloak wrapped tight, water dripping off the
               brim, the hem and the blade
    snow       snow settled on his hood, shoulders and blade; his breath
               clouds, and now and then he shakes it off

    python3 art/reaper_sprite.py            # sheets + JSON into the overlay and desktop
    python3 art/reaper_sprite.py preview    # /tmp/reaper-moods.png, every frame at 4x
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pixkit import (CLEAR, C, PALETTE, bayer, despeckle, ellipse, line, neighbours4, poly,  # noqa: E402
                    shift, smooth_pts, to_rgb, up)

ROOT = Path(__file__).resolve().parent.parent
CW, CH = 72, 60          # one sprite cell
GROUND = 56              # feet rest on this row
BX = 32                  # body centre x when standing

# Moods: frame count and frames per second.
MOODS = {
    "idle": (16, 6),
    "sleeping": (12, 4),
    "curious": (12, 6),
    "working": (8, 8),
    "excited": (8, 10),
    "concerned": (12, 6),
    "alert": (8, 8),
    "rain": (12, 6),
    "snow": (16, 6),
    "listening": (10, 8),
}

# Eye glyphs, left eye then right eye, rows top to bottom. 1 = ember, 2 = bright
# core, 3 = dim ember, 4 = dark ember.
EYES = {
    "open":    (["11", "12"], ["11", "12"]),
    "half":    (["11"], ["11"]),
    "shut":    (["444"], ["444"]),
    "sleep":   (["4", "44"], ["4", "44"]),
    "wide":    (["11", "22", "11"], ["11", "22", "11"]),
    "focus":   (["121"], ["121"]),
    "worried": (["01", "11"], ["10", "11"]),
    "sad":     (["03", "33"], ["30", "33"]),
    "angry":   (["10", "12"], ["01", "21"]),
    "big":     (["11", "22", "11"], ["1"]),
    "bigr":    (["1"], ["11", "22", "11"]),
}


def pose_for(mood, i, n):
    """The pose parameters for frame i of n."""
    t = i / n
    p = dict(bob=0, lean=0, head_dy=0, crouch=0, tip=0, cape_lift=0.35, cape_len=17, cape_wave=t,
             cape_amp=1.6, body_w=0, eyes="open", eye_dx=0, scythe="hold", angle=6, hand=(BX + 9, 35),
             sit=False, sparks=0, jitter=0, hood_droop=0, wet=False, snowcap=0, flakes=0, breath=0)
    if mood == "idle":
        # A steady night breeze: the cloak drifts back and ripples.
        p.update(cape_lift=0.55, cape_len=18, cape_amp=1.8)
        p["bob"] = 1 if i % 8 in (3, 4, 5) else 0
        p["eyes"] = "half" if i in (11, 13) else "shut" if i == 12 else "open"
        p["tip"] = 1 if i % 8 in (4, 5, 6) else 0
    elif mood == "sleeping":
        p.update(sit=True, crouch=9, lean=2, head_dy=2, hood_droop=2, eyes="sleep", scythe="ground",
                 cape_lift=0.0, cape_len=12, cape_amp=0.5, cape_wave=t * 0.5)
        p["bob"] = 1 if i in (5, 6, 7, 8) else 0
        p["head_dy"] += 1 if i in (6, 7) else 0
    elif mood == "curious":
        tilt = [0, 1, 2, 2, 2, 2, 1, 0, -1, -2, -1, 0][i]
        p.update(lean=1 + tilt, tip=-tilt, angle=12, hand=(BX + 9, 35))
        p["eyes"] = "big" if tilt > 0 else "bigr" if tilt < 0 else "open"
        if i in (4,):
            p["eyes"] = "half"
        p["eye_dx"] = 1 if tilt > 0 else 0
        p["bob"] = -1 if i in (2, 9) else 0
    elif mood == "working":
        sweep = math.sin(2 * math.pi * t)
        p.update(scythe="sweep", angle=40 + 52 * sweep, lean=round(1.5 * sweep), eyes="focus",
                 cape_lift=0.45 + 0.25 * sweep, cape_amp=2.4, cape_wave=t * 2)
        p["hand"] = (BX + 9 + round(2 * sweep), 36 - round(1.5 * sweep))
        p["bob"] = 1 if i in (3, 4) else 0
    elif mood == "excited":
        hop = [0, -2, -4, -5, -4, -2, 0, 1][i]
        p.update(bob=hop, cape_lift=1.0, cape_len=21, cape_amp=3.0, cape_wave=t * 2, eyes="wide",
                 angle=-14 + 10 * math.sin(2 * math.pi * t), hand=(BX + 9, 31), sparks=1 + (i % 3 == 0),
                 tip=2 if hop < -2 else 0)
        p["crouch"] = 1 if hop == 1 else 0
    elif mood == "concerned":
        p.update(crouch=2, lean=1, head_dy=2, hood_droop=1, cape_lift=0.0, cape_len=9, cape_amp=0.6,
                 body_w=-2, angle=-4, hand=(BX + 7, 33), eyes="worried" if i % 6 else "sad",
                 cape_wave=t)
        p["eye_dx"] = -1 if 6 <= i < 10 else 0
        p["jitter"] = [0, 0, 1, 0, 0, 0, 0, -1, 0, 0, 0, 0][i]
    elif mood == "alert":
        p.update(head_dy=-1, cape_lift=0.95, cape_len=19, cape_amp=2.6, cape_wave=t * 2, eyes="angry",
                 angle=38, hand=(BX + 10, 34), scythe="ready")
        p["bob"] = [-2, -1, 0, 0, 0, 0, 0, 0][i]
        if i in (5,):
            p["eyes"] = "wide"
    elif mood == "rain":
        # Hunched against it, hood down over his eyes, cloak clutched shut.
        p.update(crouch=1, head_dy=1, hood_droop=2, cape_lift=0.1, cape_len=13, cape_amp=0.7, body_w=-1,
                 angle=2, hand=(BX + 8, 34), eyes="half", wet=True, cape_wave=t)
        p["bob"] = 1 if i in (5, 6) else 0
        if i == 9:
            p["eyes"] = "shut"
    elif mood == "snow":
        # Still in the cold, snow gathering on him; his breath clouds; at the
        # end of the loop a shiver throws the snow off, and it settles again.
        p.update(cape_lift=0.25, cape_len=15, cape_amp=0.9, body_w=-1, hood_droop=1, cape_wave=t * 0.6,
                 snowcap=2, angle=4)
        p["breath"] = {2: 1, 3: 2, 4: 3, 8: 1, 9: 2, 10: 3}.get(i, 0)
        if i in (11, 12, 13):
            p["jitter"] = [1, -1, 1][i - 11]
            p["tip"] = [1, -1, 1][i - 11]
            p["eyes"] = "shut"
            p["snowcap"] = 1
            p["flakes"] = i - 10
        elif i in (14, 15):
            p["snowcap"] = 1
        if i == 6:
            p["eyes"] = "half"
    elif mood == "listening":
        # Music playing: eyes closed, a nod on each beat (about 96 a minute),
        # swaying from one foot to the other, the scythe's tip tapping along.
        beat = i % 5
        p.update(cape_lift=0.4, cape_len=17, cape_amp=1.4, cape_wave=t, angle=8, eyes="shut")
        p["lean"] = -1 if i < 5 else 1
        p["head_dy"] = 1 if beat in (0, 1) else 0
        p["bob"] = 1 if beat == 1 else 0
        p["tip"] = 1 if beat in (0, 1) else 0
        if beat == 3:
            p["eyes"] = "half"
    return p


def tatter(pts_a, pts_b, teeth, depth, phase, w, h):
    """A ragged hem between two points: triangular tatters of varying depth."""
    (x0, y0), (x1, y1) = pts_a, pts_b
    out = []
    for k in range(teeth + 1):
        f = k / teeth
        x, y = x0 + (x1 - x0) * f, y0 + (y1 - y0) * f
        out.append((x, y))
        if k < teeth:
            fm = (k + 0.5) / teeth
            d = depth * (0.55 + 0.45 * math.sin(k * 2.3 + phase * 2 * math.pi))
            out.append((x0 + (x1 - x0) * fm, y0 + (y1 - y0) * fm + d))
    return out


def cape_ribbons(p, bx, sh_y, hem, w, h):
    """The cloak's back, moved the way cloth moves in wind: it is pinned down
    the spine like a flag on its pole, and every wave starts there, small,
    and runs out to the torn free edge, growing as it goes. Lower rows lag a
    little behind the rows above them, so the wave sweeps across the cloak
    at an angle instead of in lockstep. Each bit of cloth is shaded by which
    way the wave tilts it: lit where it faces up toward the moon, dark where
    it turns away, so the folds themselves are seen travelling outward.

    Returns the cape mask and the lit and shadowed parts of it."""
    L, lift, amp, wave = p["cape_len"], p["cape_lift"], p["cape_amp"], p["cape_wave"]
    cape = np.zeros((h, w), bool)
    lit = np.zeros((h, w), bool)
    dark = np.zeros((h, w), bool)
    crest = np.zeros((h, w), bool)
    deep = np.zeros((h, w), bool)
    x0, y0, x1, y1 = bx - 3, sh_y + 1, bx - 5, hem - 1
    th0 = math.radians(78 - 66 * lift)          # hanging, or lifted toward level
    bend = math.radians(14 * (1 - lift) + 4)     # gravity curls the free edge down
    pole = max(1.0, math.hypot(x1 - x0, y1 - y0))
    for vi in range(int(pole * 3) + 1):
        v = vi / (pole * 3)
        px, py = x0 + (x1 - x0) * v, y0 + (y1 - y0) * v
        # Shorter at the shoulders, longest mid-back; the free edge is torn,
        # and the tears stay the same from frame to frame.
        lv = L * (0.5 + 0.6 * math.sin(math.pi * (0.25 + 0.6 * v))) + 2
        # Tears end in points: a sawtooth of uneven teeth along the edge.
        tooth = (v * 6.5 + 0.35 * math.sin(v * 11.0)) % 1.0
        lv *= 1 - (0.10 + 0.08 * math.sin(v * 23.0)) * abs(tooth * 2 - 1) * 2.2
        lam = 0.9 * L + 6
        x, y = px, py
        u = 0.0
        while u <= lv:
            f = u / lv
            th = th0 + bend * f * f
            ph = 2 * math.pi * (wave - u / lam) - v * 1.3
            off = amp * 1.7 * (u / (L + 2)) ** 1.15 * math.sin(ph)
            nx, ny = -math.sin(th), -math.cos(th)
            qx, qy = int(round(x + nx * off)), int(round(y + ny * off))
            if 0 <= qx < w and 0 <= qy < h:
                cape[qy, qx] = True
                tilt = math.cos(ph) * min(1.0, amp * 0.6) * min(1.0, f * 2.5)
                if tilt > 0.4:
                    lit[qy, qx] = True
                    if tilt > 0.8:
                        crest[qy, qx] = True
                elif tilt < -0.4:
                    dark[qy, qx] = True
                    if tilt < -0.8:
                        deep[qy, qx] = True
            x -= math.cos(th) * 0.4
            y += math.sin(th) * 0.4
            u += 0.4
    return cape, (lit & ~dark, crest & ~dark), (dark, deep)


def build(mood, i):
    n = MOODS[mood][0]
    p = pose_for(mood, i, n)
    w, h = CW, CH
    bx = BX + p["jitter"]
    bob = p["bob"]
    hem = GROUND - 3 + min(0, bob)
    hx = bx + p["lean"]
    hy = 17 + p["crouch"] + p["head_dy"] + bob
    top = hy + 8 - p["head_dy"]              # shoulders

    # -- masks, back to front --
    # Cape: four tapered, torn ribbons streaming back from the shoulders.
    L, lift, amp = p["cape_len"], p["cape_lift"], p["cape_amp"]
    cape = np.zeros((h, w), bool)
    cape_back = np.zeros((h, w), bool)
    cape_turn = np.zeros((h, w), bool)
    sh_y = hy + 8
    if p["sit"]:
        cape |= poly([(bx - 5, sh_y), (bx - 9, sh_y + 6), (bx - 14, hem - 2), (bx - 17, hem + 2),
                      (bx - 12, hem + 1), (bx - 9, hem + 2), (bx - 4, hem)], w, h)
    else:
        cape, cape_back, cape_turn = cape_ribbons(p, bx, sh_y, hem, w, h)
    # Body: a bell of cloth, narrow under the hood, wide and torn at the hem.
    bw = 12 + p["body_w"] + (4 if p["sit"] else 0)
    neck = 4 + p["body_w"] // 2
    body_pts = [(hx - neck, sh_y - 2), (hx + neck, sh_y - 2), (bx + neck + 2, sh_y + 4)]
    body_pts += tatter((bx + bw, hem), (bx - bw, hem), 7, 3.0, p["cape_wave"] * 0.5 + 0.3, w, h)
    body_pts += [(bx - neck - 3, sh_y + 4)]
    body = poly(body_pts, w, h)

    # Hood: a big rounded cowl, its point flopping back, a short capelet on the shoulders.
    droop = p["hood_droop"]
    hood = ellipse(hx + 0.5, hy, 8.2, 8.0, w, h)
    tilt = p["tip"]
    tip_pts = [(hx - 3, hy - 7.5), (hx + 1, hy - 8.4), (hx - 4 + tilt, hy - 11 + droop),
               (hx - 9 + tilt, hy - 11.5 + droop * 1.5), (hx - 13 + tilt, hy - 9 + droop * 2),
               (hx - 11 + tilt, hy - 8.5 + droop * 2), (hx - 7, hy - 5)]
    hood |= poly(smooth_pts(tip_pts, 3), w, h)
    capelet = tatter((hx + 9, hy + 5), (hx - 9, hy + 5), 5, 2.4, p["cape_wave"] * 0.3 + 0.6, w, h)
    hood |= poly([(hx - 8, hy + 1), (hx + 8, hy + 1)] + capelet, w, h)
    face = ellipse(hx + 3.0, hy + 2.2 + droop * 0.5, 4.6, 4.8, w, h) & hood
    face &= ~ellipse(hx + 3.0, hy - 3.4 + droop, 7.0, 3.0, w, h)  # the brim shades the top

    feet = np.zeros((h, w), bool)
    if not p["sit"]:
        for fx in (bx - 5, bx + 3):
            feet[hem + 1:GROUND, fx:fx + 3] = True
    else:
        feet |= ellipse(bx + 1, hem - 0.5, bw, 3.0, w, h)

    # The scythe.
    shaft = np.zeros((h, w), bool)
    blade = np.zeros((h, w), bool)
    blade_edge = np.zeros((h, w), bool)
    hand_x, hand_y = p["hand"]
    hand_x += p["jitter"] + (p["lean"] if p["scythe"] != "ground" else 0) // 2
    hand_y += bob + p["crouch"] // 2
    if p["scythe"] == "ground":
        y0 = GROUND - 1
        shaft = line([(bx + 4, y0), (bx + 31, y0 - 1)], w, h)
        bxs, bys = bx + 31, y0 - 1
        outer = [(bxs, bys - 1), (bxs - 4, bys - 5), (bxs - 10, bys - 6), (bxs - 15, bys - 4)]
        inner = [(bxs - 14, bys - 3), (bxs - 10, bys - 4), (bxs - 5, bys - 3), (bxs - 1, bys + 1)]
        blade = poly(smooth_pts(outer, 3) + smooth_pts(inner, 3), w, h)
        blade_edge = poly(smooth_pts(inner, 3) + [(bxs - 2, bys), (bxs - 13, bys - 2)], w, h) & blade
    else:
        a = math.radians(p["angle"])
        ux, uy = math.sin(a), -math.cos(a)
        up_len, down_len = 21, 18
        top_x, top_y = hand_x + ux * up_len, hand_y + uy * up_len
        bot_x, bot_y = hand_x - ux * down_len, hand_y - uy * down_len
        if p["scythe"] == "hold" and p["angle"] < 20:
            bot_y = min(bot_y, GROUND - 1)
        shaft = line([(bot_x, bot_y), (top_x, top_y)], w, h)
        shaft |= shift(shaft, 1, 0) & line([(bot_x, bot_y + 2), (top_x, top_y + 3)], w, h, width=3)
        # Blade: a crescent leaving the shaft top, curving forward and down.
        px_, py_ = -uy, ux        # perpendicular, pointing "forward" when upright
        def at(s, o):
            return (top_x + px_ * s + ux * o, top_y + py_ * s + uy * o)
        outer = [at(-2, 1.4), at(3, 3.6), at(9, 3.4), at(14, 1.0), at(17.5, -3.4), at(19, -8.0)]
        inner = [at(17.2, -4.6), at(13.6, -1.0), at(9, 0.6), at(4, 0.6), at(0, -1.4)]
        blade = poly(smooth_pts(outer, 3) + smooth_pts(inner, 3), w, h)
        blade_edge = poly(smooth_pts(inner, 3) + [at(3, 0.8), at(8, 0.9), at(12, -0.6)], w, h) & blade

    sleeve = np.zeros((h, w), bool)
    hand = np.zeros((h, w), bool)
    if p["scythe"] != "ground":
        sx, sy = bx + 4, top + 4
        sleeve = line([(sx, sy), (hand_x - 1, hand_y)], w, h, width=4)
        hand[hand_y - 1:hand_y + 1, round(hand_x) - 1:round(hand_x) + 1] = True
    else:
        # Hands folded on his knees.
        hand[hem - 4:hem - 3, bx + 2:bx + 5] = True
        sleeve = line([(bx - 4, top + 5), (bx + 2, hem - 4)], w, h, width=3)
        sleeve |= line([(bx + 6, top + 5), (bx + 4, hem - 4)], w, h, width=3)

    # -- colour --
    c = np.full((h, w), CLEAR, np.uint8)
    B = bayer(h, w)

    def shade_cloth(mask, base, dark, light, rim, rim2, inside, side_rim=True, moon=None):
        """Flat base, a shadow edge on the left and bottom, rim light where the
        moon catches the top (and, for the near cloth, the right) edges."""
        mask = despeckle(mask)
        c[mask] = base
        outside = ~inside
        up_open = shift(outside, 0, 1)
        right_open = shift(outside, -1, 0)
        lit = mask & (up_open | (right_open if side_rim else False))
        lit &= np.arange(h)[:, None] < hem - 3      # the torn hem stays in shadow
        dim = mask & (shift(outside, 0, -1) | shift(outside, 1, 0)) & ~lit
        c[dim] = dark
        c[lit] = rim
        # The moon is high and to the right: the edges that face straight up
        # take its cold light, the edges that face sideways keep the ember rim.
        if moon is not None:
            c[lit & up_open & ~right_open] = moon
        # A one-pixel lighter band under the rim, solid, no checkerboard.
        inner = mask & ~lit & ~dim & shift(lit & up_open, 0, 1)
        c[inner] = light
        if rim2 is not None:
            crest = lit & up_open & (shift(outside, -1, 0) | shift(outside, 1, 0) | shift(outside, 0, 2))
            c[crest] = rim2 if moon is None else C("sl5")
        return mask

    silhouette = cape | body | hood | feet | sleeve | hand | shaft | blade
    cape_m = shade_cloth(cape & ~body, C("ck1"), C("ck0"), C("ck2"), C("ru1"), None, cape | body, side_rim=False, moon=C("sl2"))
    # The folds: cloth tilted toward the moon a step lighter, cloth turned
    # away a step darker. Edges keep the rim light drawn above.
    if isinstance(cape_back, tuple):
        (lit_m, crest_m), (dark_m, deep_m) = cape_back, cape_turn
        base = cape_m & (c == C("ck1"))
        c[base & lit_m] = C("ck2")
        c[base & crest_m] = C("ck3")
        c[base & dark_m] = C("ck0")
        c[base & deep_m] = C("ink1")
    if p["sit"]:
        c[feet & ~body] = C("ck1")
    else:
        c[feet] = C("ck0")
    body_m = shade_cloth(body, C("ck2"), C("ck1"), C("ck3"), C("ru1"), C("ru2"), body | hood | cape_m, moon=C("sl3"))
    # Form: the side of the robe away from the moon is one solid step darker,
    # its edge a soft curve, and the hood throws shade over the shoulders.
    yy_, xx_ = np.mgrid[0:h, 0:w]
    split = bx - 4 + 1.5 * np.sin((yy_ - top) * 0.35 + 2 * math.pi * p["cape_wave"] * 0.5)
    c[body_m & (c == C("ck2")) & (xx_ < split)] = C("ck1")
    c[body_m & (yy_ >= hy + 6) & (yy_ <= hy + 7) & (c == C("ck2"))] = C("ck1")
    # Folds hang from the shoulders and swing a little with the wind: a deep
    # crease, and the lit lip of cloth beside it on the moon side.
    sway = p["cape_amp"] * 0.35 * math.sin(2 * math.pi * p["cape_wave"])
    for fx, k in ((bx - 7, -1.0), (bx + 1, 0.3), (bx + 6, 1.1)):
        pts = [(fx, top + 6), (fx + k * 1.2 + sway * 0.5, (top + hem) / 2), (fx + k * 2.6 + sway, hem - 2)]
        fold = line(smooth_pts(pts, 3), w, h) & body_m & ((c == C("ck2")) | (c == C("ck1")))
        c[fold] = C("ck0") if c[fold].size and k < 0 else C("ck1")
        if k > 0:
            lip = shift(fold, 1, 0) & body_m & (c == C("ck2")) & (yy_ < hem - 5)
            c[lip] = C("ck3")
    # The hem sits in shadow.
    low = body_m & (np.arange(h)[:, None] >= hem - 2) & (c == C("ck2"))
    c[low] = C("ck1")

    shade_cloth(sleeve & ~hood, C("ck2"), C("ck1"), C("ck3"), C("ru1"), None, sleeve | hood | body)
    hood_m = shade_cloth(hood, C("ck2"), C("ck1"), C("ck3"), C("ru1"), C("ru2"), hood, moon=C("sl4"))
    c[face] = C("ink0")
    face_rim = hood_m & ~face & neighbours4(face) & (shift(face, -1, 0) | shift(face, 0, 1))
    c[face_rim & (c == C("ck2"))] = C("ck1")

    # Eyes.
    left, right = EYES[p["eyes"]]
    ex = round(hx) + 0 + p["eye_dx"]
    ey = round(hy + 2 + p["hood_droop"] * 0.5)
    code = {"1": C("ru2"), "2": C("ru3"), "3": C("ru1"), "4": C("ru1")}
    if p["eyes"] in ("excited",):
        code["2"] = C("ru4")
    for glyph, ox in ((left, 0), (right, 4)):
        for gy, row in enumerate(glyph):
            for gx, ch in enumerate(row):
                if ch != "0":
                    yy, xx = ey + gy - len(glyph) // 2, ex + ox + gx
                    if 0 <= yy < h and 0 <= xx < w and face[yy, xx]:
                        c[yy, xx] = code[ch]

    # Scythe: wood shaft with a lit side, bone-pale blade with a sharp edge.
    c[shaft] = C("oc1")
    c[shaft & ~shift(shaft, -1, 0)] = C("oc2")       # the side facing the moon
    if p["scythe"] != "ground":
        # Collar where blade meets wood.
        tx, ty = round(hand_x + math.sin(math.radians(p["angle"])) * 21), round(hand_y - math.cos(math.radians(p["angle"])) * 21)
        c[ty:ty + 2, tx:tx + 1] = C("ink1")
    c[blade] = C("tp2")
    c[blade & ~shift(blade, 0, 1)] = C("cr1")       # top edge catches light
    c[blade_edge] = C("cr0")
    c[blade & ~shift(blade, 0, -1) & ~blade_edge] = C("tp1")
    c[blade & shift(blade_edge, 0, -1) & (B < 0.35)] = C("cr2")
    # Moonlight runs along the edge: a short bright glint that travels from the
    # heel of the blade to its point over the loop, and rests off the blade
    # for part of it so it reads as a catch of light, not a lamp.
    if blade_edge.any():
        ys, xs = np.nonzero(blade_edge)
        order = np.argsort(xs + ys * 0.01) if p["scythe"] == "ground" else np.argsort(-ys * 0.6 + xs)
        g = (i / n) * 1.6 - 0.3
        if 0 <= g <= 1:
            k0 = int(g * (len(order) - 1))
            for d in (-1, 0, 1):
                k = order[max(0, min(len(order) - 1, k0 + d))]
                c[ys[k], xs[k]] = C("cr2")
            ky, kx = ys[order[k0]], xs[order[k0]]
            for dy, dx in ((-1, 0), (0, 1)):
                if 0 <= ky + dy < h and 0 <= kx + dx < w and blade[ky + dy, kx + dx]:
                    c[ky + dy, kx + dx] = C("cr2")
    # Rust stain on the blade, like the moodboard.
    stain = blade & ellipse(np.mean(np.nonzero(blade)[1]) if blade.any() else 0,
                            np.mean(np.nonzero(blade)[0]) if blade.any() else 0, 2.2, 1.6, w, h)
    c[stain & (B < 0.4)] = C("ru1")
    c[hand] = C("tp2")
    c[hand & shift(hand, 0, 1) & ~shift(hand, 0, -1)] = C("tp1")

    # Sparks for excitement: a few loose pixels thrown off the cape.
    if p["sparks"]:
        rng = np.random.default_rng(i * 7 + 3)
        for _ in range(2 + p["sparks"]):
            sx = int(bx - 6 - rng.integers(4, L + 4))
            sy = int(top - 4 + rng.integers(-6, 10))
            if 0 <= sx < w and 0 <= sy < h and c[sy, sx] == CLEAR:
                c[sy, sx] = C("ru3") if rng.random() < 0.5 else C("ru2")

    # Snow settled on everything that faces up: the hood, the shoulders, the
    # blade. Deeper on the crown of the hood; thinner just after he shakes.
    if p["snowcap"]:
        solid = c != CLEAR
        open_up = solid & shift(~solid, 0, 1)
        caps = open_up & (hood | blade | shaft | (body & (np.arange(h)[:, None] < top + 4)) | sleeve) & ~face
        c[caps] = C("cr1")
        if p["snowcap"] >= 2:
            deep = shift(caps, 0, 1) & hood & ~face & (c != CLEAR)
            c[deep & (B < 0.6)] = C("cr0")
            c[shift(caps, 0, 1) & ~hood & solid & (B < 0.25)] = C("cr0")

    # Soaked: the ember rim on the cloth goes cold, wet cloth catching the
    # grey of the sky instead, and the folds run dark.
    if p["wet"]:
        cloth = (hood | body | cape | sleeve) & ~face
        c[cloth & (c == C("ru1"))] = C("sl2")
        c[cloth & (c == C("ru2"))] = C("sl3")
        c[cloth & (c == C("ck3"))] = C("ck2")

    # One-pixel dark outline round the whole figure.
    solid = c != CLEAR
    outline = neighbours4(solid) & ~solid
    c[outline] = C("ink0")

    # Loose pixels drawn after the outline: water, flakes, breath.
    def dot(x, y, ink):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < w and 0 <= y < h and c[y, x] in (CLEAR, C("ink0")):
            c[y, x] = ink
    if p["wet"]:
        # Drops gather and fall from the brim of the hood, the hem and the
        # blade's point, each on its own count, two pixels long as they fall.
        hc = np.nonzero(hood.any(axis=0))[0]
        brim_x = int(hc.max()) if len(hc) else int(hx + 8)
        brim_y = int(np.nonzero(hood[:, brim_x])[0].max()) + 1 if len(hc) else int(hy + 5)
        hem_l, hem_r = bx - bw + 2, bx + bw - 3
        tip = None
        if blade.any():
            ys_, xs_ = np.nonzero(blade)
            k = np.argmax(ys_ - xs_ * 0.2) if p["scythe"] != "ground" else np.argmax(xs_)
            tip = (xs_[k], ys_[k] + 1)
        for (x0, y0), off, fall in (((brim_x, brim_y), 0, 8), ((hem_l, hem + 1), 4, 4),
                                    ((hem_r, hem + 1), 8, 4), (tip, 2, 10)):
            if x0 is None or (x0, y0) == (None, None):
                continue
            ph = (i + off) % 12
            if ph < 4:          # a bead swelling at the edge
                dot(x0, y0, C("sl4") if ph < 2 else C("sl5"))
            elif ph < 8:        # falling
                d = (ph - 4) * fall / 3
                dot(x0, y0 + d, C("sl5"))
                dot(x0, y0 + d - 1, C("sl3"))
    if p["breath"]:
        # A little cloud of breath out of the hood, drifting and thinning.
        fx, fy = hx + 9 + p["breath"], hy + 4 - p["breath"] // 2
        puff = {1: [(0, 0), (1, 0)], 2: [(0, 0), (1, 0), (1, -1), (2, 0)], 3: [(1, -1), (3, 0), (2, -2)]}[p["breath"]]
        for dx, dy in puff:
            dot(fx + dx, fy + dy, C("sl4") if p["breath"] < 3 else C("sl3"))
    if p["flakes"]:
        rng = np.random.default_rng(170 + i)
        for _ in range(5 + 3 * p["flakes"]):
            ang = rng.uniform(-math.pi * 0.95, -math.pi * 0.05)
            r = 7 + p["flakes"] * 3 + rng.uniform(0, 4)
            dot(hx + math.cos(ang) * r * 1.2, hy + 2 + math.sin(ang) * r * 0.7 + p["flakes"] * 2,
                C("cr1") if rng.random() < 0.6 else C("cr0"))
    return c


def sheet(mood):
    n, fps = MOODS[mood]
    frames = [build(mood, i) for i in range(n)]
    return np.hstack(frames), n, fps


def write_all():
    dests = [ROOT / "packages/reaper-os-desktop/companion", ROOT / "art/out/companion"]
    meta = {"cell": [CW, CH], "ground": GROUND, "scale": 3, "moods": {}}
    for d in dests:
        d.mkdir(parents=True, exist_ok=True)
    for mood in MOODS:
        s, n, fps = sheet(mood)
        im = to_rgb(s, alpha=True)
        for d in dests:
            im.save(d / f"reaper-{mood}.png", optimize=True)
        meta["moods"][mood] = {"frames": n, "fps": fps}
    for d in dests:
        (d / "reaper.json").write_text(json.dumps(meta, indent=2) + "\n")
    print("companion sprites")


def preview(k=4, path="/tmp/reaper-moods.png"):
    rows = []
    maxn = max(n for n, _ in MOODS.values())
    for mood in MOODS:
        s, n, _ = sheet(mood)
        pad = np.full((CH, CW * (maxn - n)), CLEAR, np.uint8)
        rows.append(np.hstack([s, pad]))
    grid = np.vstack(rows)
    bg = np.full(grid.shape, C("ink2"), np.uint8)
    bg[grid != CLEAR] = grid[grid != CLEAR]
    up(to_rgb(bg), k).save(path)
    print(path)


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "preview":
        preview()
    else:
        write_all()
