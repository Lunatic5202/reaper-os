#!/usr/bin/env python3
"""Reaper OS stills cut from the graveyard scene, plus the icons.

    python3 art/os_art.py            # everything below
    python3 art/os_art.py bootmenu   # profile/syslinux/splash.png (640x480)
    python3 art/os_art.py cover      # the login cover the slash burns away
    python3 art/os_art.py lock       # the lock screen: the reaper asleep
    python3 art/os_art.py icons      # hicolor app icons
    python3 art/os_art.py portraits  # the reaper's face on notifications
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pixkit import CLEAR, C, bayer, despeckle, ellipse, neighbours4, poly, shift, text_mask, to_rgb, up  # noqa: E402
import graveyard as g  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
_COMP = None


_COMP_DAY = None


def comp():
    global _COMP
    if _COMP is None:
        _COMP = g.Composer()
    return _COMP


def comp_day():
    global _COMP_DAY
    if _COMP_DAY is None:
        _COMP_DAY = g.Composer(day=True)
    return _COMP_DAY


SKY_DOWN = {"sl0": "ink3", "ink3": "ink2", "ink2": "ink1", "ink1": "ink0"}


def darker_sky(c):
    """One step darker, only in the sky colours, so the scene reads as later."""
    out = c.copy()
    for a, b in SKY_DOWN.items():
        out[c == C(a)] = C(b)
    return out


def dark_band(c, y0, y1):
    """Fade to ink0 between rows y0 and y1 in ordered-dither steps."""
    h, w = c.shape
    yy = np.arange(h)[:, None]
    shade = np.clip((yy - y0) / max(1, y1 - y0), 0, 1)
    c[(shade > bayer(h, w)) | (yy >= y1)] = C("ink0")
    return c


def title(c, text, cx, y, scale=2):
    m = text_mask(text, scale)
    h, w = m.shape
    x = cx - w // 2
    shadow = np.zeros_like(c, bool)
    shadow[y + scale:y + scale + h, x + scale // 2 + 1:x + scale // 2 + 1 + w] = m
    c[shadow] = C("ru1")
    face = np.zeros_like(c, bool)
    face[y:y + h, x:x + w] = m
    c[face] = C("cr1")
    c[face & ~shift(face, 0, 1)] = C("cr2")
    return c


def bootmenu():
    """640x480 BIOS menu background: the reaper and the moon above, the menu
    in the dark ground below (rows 19 to 29 of 30)."""
    f = comp().frame(int(g.LOOP * 0.3))
    c = f[30:270, 100:420].copy()
    dark_band(c, 140, 152)
    up(to_rgb(c), 2).save(ROOT / "profile/syslinux/splash.png", optimize=True)
    print("bootmenu")


def cover():
    f = darker_sky(comp().frame(int(g.LOOP * 0.55)))
    title(f, "REAPER OS", 240, 246, 3)
    up(to_rgb(f), 4).save(ROOT / "packages/reaper-os-desktop/quickshell/cover.png", optimize=True)
    print("cover")


def lock():
    """While you're away he sits down in the grass and sleeps."""
    f = darker_sky(comp().frame(int(g.LOOP * 0.4), mood="sleeping"))
    dark_band(f, 228, 240)
    up(to_rgb(f), 4).save(ROOT / "packages/reaper-os-desktop/lock.png", optimize=True)
    # By day he naps in the afternoon light; the clock is drawn dark on the pale sky.
    f = comp_day().frame(int(g.LOOP * 0.4), mood="sleeping")
    dark_band(f, 228, 240)
    up(to_rgb(f), 4).save(ROOT / "packages/reaper-os-desktop/lock-day.png", optimize=True)
    print("lock")


def icon(n, raw=False):
    """The hooded head with ember eyes, a bone blade curving over it."""
    c = np.full((n, n), CLEAR, np.uint8)
    s = n / 32
    hood = ellipse(15 * s, 18 * s, 10.5 * s, 10.5 * s, n, n)
    hood |= poly([(8 * s, 11 * s), (3 * s, 13 * s), (1.5 * s, 18 * s), (6 * s, 16 * s)], n, n)
    hood |= poly([(5 * s, 26 * s), (26 * s, 26 * s), (29 * s, 31 * s), (2 * s, 31 * s)], n, n)
    hood = despeckle(hood)
    face = ellipse(17 * s, 19.5 * s, 6.2 * s, 5.6 * s, n, n) & hood
    blade = (ellipse(20 * s, 12 * s, 11 * s, 9 * s, n, n) & ~ellipse(17 * s, 14 * s, 11 * s, 9 * s, n, n)
             & (np.mgrid[0:n, 0:n][0] < 12 * s) & (np.mgrid[0:n, 0:n][1] > 8 * s))
    c[blade] = C("tp2")
    c[blade & ~shift(blade, 0, 1)] = C("cr1")
    c[hood] = C("ck2")
    out = ~hood
    c[hood & (shift(out, 0, -1) | shift(out, 1, 0))] = C("ck1")
    lit = hood & (shift(out, 0, 1) | shift(out, -1, 0))
    c[lit] = C("ru1")
    if n >= 32:
        c[lit & shift(out, 0, 1) & shift(out, 0, 2)] = C("ru2")
    c[face] = C("ink0")
    ey = round(19.5 * s)
    for ex in (round(14 * s), round(19 * s)):
        w = max(1, round(2 * s))
        c[ey:ey + w, ex:ex + w] = C("ru3")
        if n >= 32:
            c[ey, ex] = C("ru4")
    solid = c != CLEAR
    c[neighbours4(solid) & ~solid] = C("ink0")
    return c if raw else to_rgb(c, alpha=True)


def icons():
    dest = ROOT / "packages/reaper-os-desktop/icons"
    dest.mkdir(parents=True, exist_ok=True)
    i16, i32 = icon(16), icon(32)
    sizes = {16: (i16, 1), 32: (i32, 1), 48: (i16, 3), 64: (i32, 2), 128: (i32, 4), 256: (i32, 8), 512: (i32, 16)}
    for px, (src, k) in sizes.items():
        up(src, k).save(dest / f"reaper-os-{px}.png", optimize=True)
    for px in (22, 24):
        im = Image.new("RGBA", (px, px), (0, 0, 0, 0))
        im.paste(i16, ((px - 16) // 2, (px - 16) // 2))
        im.save(dest / f"reaper-os-{px}.png", optimize=True)
    print("icons")



def portraits():
    """Head-and-shoulders portraits of the reaper for notifications: calm for a
    normal one, eyes half shut for a low one, alert for a critical one. Each is
    a 2-frame sheet (the second frame blinks or flares) of 32x28 cells."""
    import reaper_sprite as rs
    dest = ROOT / "packages/reaper-os-desktop/notify"
    dest.mkdir(parents=True, exist_ok=True)
    cw, ch = 32, 28
    for name, mood, frames in (("normal", "idle", (0, 12)), ("low", "idle", (11, 12)), ("critical", "alert", (0, 3)), ("curious", "curious", (0, 6))):
        cells = []
        for i in frames:
            p = rs.pose_for(mood, i, rs.MOODS[mood][0])
            s = rs.build(mood, i)
            hx = rs.BX + p["jitter"] + p["lean"]
            hy = 17 + p["crouch"] + p["head_dy"] + p["bob"]
            x0, y0 = int(hx) - 16, int(hy) - 16
            cell = np.full((ch, cw), C("ink1"), np.uint8)
            crop = s[max(0, y0):y0 + ch, max(0, x0):x0 + cw]
            cell[max(0, -y0):max(0, -y0) + crop.shape[0], max(0, -x0):max(0, -x0) + crop.shape[1]][crop != CLEAR] = crop[crop != CLEAR]
            cells.append(cell)
        to_rgb(np.hstack(cells)).save(dest / f"portrait-{name}.png")
    print("portraits")


GRID_KEY = {"k": "ink0", "H": "cr2", "L": "cr1", "W": "cr0", "S": "tp2", "D": "tp1", "O": "oc1", "o": "oc2",
            "1": "ru1", "2": "ru2", "3": "ru3", "4": "ru4", "5": "cr2", "m": "sl1", "M": "sl2", "p": "tp0",
            "y": "oc3", "Y": "oc4", "i": "ink1", "c": "ck1"}


def grid(rows):
    a = np.full((len(rows), len(rows[0])), CLEAR, np.uint8)
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in GRID_KEY:
                a[y, x] = C(GRID_KEY[ch])
    return a


CANDLE = ["kHHHHHk", "kSWWLHk", "kSWWWLk", "kSWWWLk", "kDSWWLk", "kDSWWLk", "OOooooO"]
FLAMES = [["...2...", "..23...", "..342..", ".23542.", "..343..", "...2..."],
          ["....2..", "...32..", "..343..", ".23542.", "..343..", "...2..."],
          ["...2...", "...32..", "..243..", "..3543.", ".23432.", "...2..."],
          ["..2....", "..23...", "..343..", ".24532.", "..343..", "...2..."]]


def bar_sprites():
    """Sprites for the top bar: workspace candles (lit, smouldering, out),
    a cloth hem for the bar's lower edge, and small status glyphs."""
    dest = ROOT / "packages/reaper-os-desktop/bar"
    dest.mkdir(parents=True, exist_ok=True)
    wick = ["...k..."]
    lit = [grid(f + wick + CANDLE) for f in FLAMES]
    to_rgb(np.hstack(lit), alpha=True).save(dest / "candle-lit.png")
    ember = grid([".......", "....m..", "...M...", "...m...", ".......", ".......", "...2..."] + CANDLE)
    to_rgb(ember, alpha=True).save(dest / "candle-ember.png")
    out = grid(["......."] * 6 + wick + CANDLE)
    to_rgb(out, alpha=True).save(dest / "candle-out.png")
    # The hem: the bar hangs like the reaper's cloak, torn along the bottom.
    teeth = [3, 1, 2, 4, 1, 0, 2, 3, 1, 2, 0, 3, 2, 1, 4, 2]
    hem = np.full((5, 32), CLEAR, np.uint8)
    for i, t in enumerate(teeth):
        for x in (2 * i, 2 * i + 1):
            depth = t if x % 2 == 0 else max(0, t - 1)
            hem[0:depth + 1, x] = C("ink1")
    solid = hem != CLEAR
    edge = solid & ~shift(solid, 0, -1)
    hem[edge & (np.arange(5)[:, None] > 0)] = C("ink0")
    to_rgb(hem, alpha=True).save(dest / "hem.png")
    glyphs = {
        "speaker": ["...L.", "..LL.", "LLWL.", "LWWL.", "LLWL.", "..LL.", "...L."],
        "scroll": ["pDDDDDp.", ".WWWWWD.", ".WkkkWD.", ".WWWWWD.", ".WkkWWD.", ".WWWWWD.", "pDDDDDp."],
        "bolt": ["..y", ".y.", "yyy", ".y.", "y..", "..."],
        # Day and night for the mode switch: a sun with short rays, a crescent moon.
        "sun": ["...Y...", ".Y...Y.", "..yYy..", "YyYYYyY", "..yYy..", ".Y...Y.", "...Y..."],
        "moon": ["..HHH..", ".HHk...", "HHk....", "HHk....", "HHk....", ".HHk...", "..HHH.."],
        # Quick settings: the airwaves, the bluetooth rune, a bell for quiet,
        # and the music buttons.
        "wifi": [".LLLLLLL.", "L.......L", "..LLLLL..", ".L.....L.", "...LLL...", ".........", "....W...."],
        "bluetooth": ["...L...", "...LL..", ".L.L.L.", "..LLL..", "...L...", "..LLL..", ".L.L.L.", "...LL..", "...L..."],
        "bell": ["...L...", "..LLL..", ".LLWLL.", ".LLWLL.", ".LLLLL.", "LLLLLLL", ".......", "...L..."],
        # Sound: a note for the small sounds, gusts for the graveyard air.
        "note": ["...LL..", "...LWL.", "...L..L", "...L...", "...L...", ".LLL...", "LWLL...", ".LL...."],
        "wind": ["..LLLL...", "......L..", "LLLLLL...", ".........", "LLLLLLL..", ".......L.", "....LLL.."],
        "prev": ["L...L", "L..LL", "L.LLL", "L..LL", "L...L"],
        "play": [".L...", ".LL..", ".LLL.", ".LL..", ".L..."],
        "pause": [".L.L.", ".L.L.", ".L.L.", ".L.L.", ".L.L."],
        "next": ["L...L", "LL..L", "LLL.L", "LL..L", "L...L"],
        # Capture: a region's corners, a window, the whole screen, and the
        # ember dot that shows while the screen is being recorded.
        "region": ["LL.....LL", "L.......L", ".........", "....W....", ".........", "L.......L", "LL.....LL"],
        "window": ["LLLLLLLLL", "LLLLLLWLW", "L.......L", "L.......L", "L.......L", "LLLLLLLLL"],
        "screen": ["LLLLLLLLL", "L.......L", "L.......L", "L.......L", "LLLLLLLLL", "....L....", "..LLLLL.."],
        "rec": ["..222..", ".23332.", "2334332", "2345432", "2334332", ".23332.", "..222.."],
        # Mark up: a quill, a box, an arrow, the veil that hides (blocks),
        # a letter, and the crop corners.
        "mk-pen": ["......L", ".....LW", "....LW.", "...LW..", "..LW...", ".2L....", "2......"],
        "mk-box": ["LLLLLLL", "L.....L", "L.....L", "L.....L", "L.....L", "L.....L", "LLLLLLL"],
        "mk-arrow": ["...LLLL", ".....LL", "....L.L", "...L..L", "..L....", ".L.....", "L......"],
        "mk-veil": ["LL..LL.", "LL..LL.", "..LL..L", "..LL..L", "LL..LL.", "LL..LL.", "..LL..L"],
        "mk-text": ["LLLLLLL", "L..L..L", "...L...", "...L...", "...L...", "...L...", "..LLL.."],
        "mk-crop": [".L.....", "LLLLLL.", ".L...L.", ".L...L.", ".L...L.", ".LLLLLL", ".....L."],
        # Pick a colour off the screen: a dropper with an ember bead.
        "dropper": [".....LL", "....LLL", "...LWLL", "..LWL..", ".LWL...", ".2L....", "2......"],
        # Night light: a hanging lantern. Keep awake: an open eye.
        "lantern": ["...L...", "..LLL..", ".L...L.", ".L.W.L.", ".L.W.L.", ".L...L.", "..LLL..", "...L..."],
        # The phone in reach (KDE Connect): a handset, its screen dark.
        "phone": ["LLLLL", "LiiiL", "LiiiL", "LiiiL", "LiiiL", "LiiiL", "LLWLL", "LLLLL"],
        # A VPN switched on: a key.
        "key": [".........", ".LLL.....", "L...L....", "L.W.LLLLL", "L...L.L.L", ".LLL.....", "........."],
        # A hotspot: a mast sending out its waves.
        "caps": ["...L...", "..LWL..", ".LW.WL.", "LW...WL", "LLW.WLL", "..LWL..", "..LLL.."],
        "turn": ["..LLLL...", ".L....L..", "L......L.", "L.....LLL", "L......L.", ".L.......", "..LLL...."],
        "keys": [".LLLLLLL.", "L.......L", "L.W.W.W.L", "L.......L", "L.WWWWW.L", "L.......L", ".LLLLLLL."],
        "pad": ["LLLLLLLLL", "L.......L", "L....W..L", "L.......L", "LLLLLLLLL", "L...L...L", "LLLLLLLLL"],
        "beam": [".L.....L.", "L..L.L..L", "L.L.W.L.L", "L..L.L..L", ".L..W..L.", "....W....", "...WWW..."],
        # Airplane mode: a plane from above, nose up.
        "plane": ["....W....", "...LWL...", "LLLLWLLLL", ".LLLWLLL.", "....W....", "...LWL...", "..LL.LL.."],
        "eye": [".........", "..LLLLL..", ".L..W..L.", "L..WWW..L", ".L..W..L.", "..LLLLL..", "........."],
        # Power mode: a candle flame. The microphone: a capsule on a stand.
        "flame": ["..L....", "..LL...", "..LWL.L", ".LWWLL.", ".LWWWL.", "LWWWWWL", ".LWWWL.", "..LLL.."],
        "mic": ["..LLL..", "..LWL..", "..LWL..", "L.LLL.L", "L.....L", ".LLLLL.", "...L...", "..LLL.."],
        # The weather on the dashboard, all 9x8: clear by day and by night,
        # some cloud, overcast, fog, rain, snow and a storm.
        "wx-sun": ["....Y....", ".Y.....Y.", "...yYy...", "..yYYYy..", "Y.YYYYY.Y", "..yYYYy..", "...yYy...", ".Y.....Y."],
        "wx-moon": ["...HHH...", "..HHk....", ".HHk.....", ".HHk.....", ".HHk.....", "..HHk....", "...HHH...", "........."],
        "wx-partly": ["..Y.Y....", "...yYy...", "..yYYYLL.", "...yLLWWL", "..LLWWWWL", ".LWWWWWWL", "..LLLLLL.", "........."],
        "wx-cloud": [".........", "...LLL...", "..LWWWL..", ".LLWWWWL.", "LWWWWWWWL", "LWWWWWWWL", ".LLLLLLL.", "........."],
        "wx-fog": [".........", ".LLLLLL..", ".........", "..LLLLLLL", ".........", "LLLLLL...", ".........", "...LLLLL."],
        "wx-rain": ["...LLL...", "..LWWWL..", ".LWWWWWL.", "LLLLLLLLL", ".........", ".M..M..M.", "M..M..M..", "........."],
        "wx-snow": ["...LLL...", "..LWWWL..", ".LWWWWWL.", "LLLLLLLLL", ".........", ".W...W...", "...W...W.", ".W...W..."],
        "wx-storm": ["..LWWWL..", ".LWWWWWL.", "LLLLLLLLL", ".....YY..", "....YY...", "...YYYY..", "....YY...", "...Y....."],
    }
    for name, rows in glyphs.items():
        to_rgb(grid(rows), alpha=True).save(dest / f"{name}.png")
    # The hourglass timer, 7x9, in four stages as the sand runs down.
    glass = ["HHHHHHH", ".L...L.", ".L...L.", "..L.L..", ".......", "..L.L..", ".L...L.", ".L...L.", "HHHHHHH"]
    sand = [{1: ".L333L.", 2: ".L333L.", 3: "..L3L..", 4: "...3..."},
            {2: ".L333L.", 3: "..L3L..", 4: "...3...", 7: ".L333L."},
            {3: "..L3L..", 4: "...3...", 6: ".L333L.", 7: ".L333L."},
            {5: "..L3L..", 6: ".L333L.", 7: ".L333L.", 4: "...L..."}]
    for i, fill in enumerate(sand):
        rows = [fill.get(y, r) for y, r in enumerate(glass)]
        to_rgb(grid(rows), alpha=True).save(dest / f"hourglass-{i}.png")
    # Focus: the hourglass's lantern, its flame burning down in four stages.
    lamp = ["...L...", "..LLL..", ".L...L.", ".L...L.", ".L...L.", ".L...L.", ".L...L.", "..LLL..", "...L..."]
    burn = [{2: ".L.2.L.", 3: ".L.3.L.", 4: ".L343L.", 5: ".L353L.", 6: ".L232L."},
            {3: ".L.2.L.", 4: ".L.3.L.", 5: ".L343L.", 6: ".L232L."},
            {5: ".L.3.L.", 6: ".L242L."},
            {6: ".L.2.L."}]
    for i, fill in enumerate(burn):
        rows = [fill.get(y, r) for y, r in enumerate(lamp)]
        to_rgb(grid(rows), alpha=True).save(dest / f"focus-{i}.png")
    print("bar sprites")


SESSION_GLYPHS = {
    "lock": ["..XXXXX..", ".X.....X.", ".X.....X.", "XXXXXXXXX", "XXXX.XXXX", "XXXX.XXXX", "XXXXXXXXX", "XXXXXXXXX"],
    "logout": ["XXXXX....", "X...X....", "X...X..X.", "X...XXXXX", "X...X..X.", "X...X....", "XXXXX....", "........."],
    "restart": ["..XXXX.X.", ".X....XX.", "X....XXX.", "X........", "X.......X", "X.......X", ".X.....X.", "..XXXXX.."],
    "poweroff": ["....X....", "..X.X.X..", ".X..X..X.", "X...X...X", "X.......X", "X.......X", ".X.....X.", "..XXXXX.."],
    # Sleep: a crescent moon. Hibernate: frost, the long winter sleep.
    "sleep": ["...XXX...", ".XXX.....", ".XX......", "XXX......", "XXX......", ".XX.....X", ".XXX..XX.", "...XXXX.."],
    "hibernate": ["....X....", ".X..X..X.", "..X.X.X..", "...XXX...", "XXXX.XXXX", "...XXX...", "..X.X.X..", ".X..X..X."],
}


def session_sprites():
    """Gravestones for the power menu, each engraved with its glyph: lock, log
    out, restart, shut down, sleep and hibernate. 24x32, lit from the right like everything else."""
    dest = ROOT / "packages/reaper-os-desktop/session"
    dest.mkdir(parents=True, exist_ok=True)
    W, H = 24, 32
    yy, xx = np.mgrid[0:H, 0:W]
    B = bayer(H, W)
    for i, (name, rows) in enumerate(SESSION_GLYPHS.items()):
        m = ((yy >= 11) & (xx >= 1) & (xx <= 22) & (yy <= 29)) | (np.hypot(xx - 11.5, yy - 11.5) <= 10.6)
        m &= yy <= 29
        m = despeckle(m)
        c = np.full((H, W), CLEAR, np.uint8)
        c[m] = C("sl1")
        out = ~m
        c[m & shift(out, -1, 0)] = C("sl3")                    # lit right edge
        c[m & shift(out, 0, 1) & (xx > 8)] = C("sl3")           # lit top
        c[m & shift(out, 1, 0)] = C("ink3")                     # shadowed left
        tex = np.random.default_rng(60 + i).random((H, W))
        c[m & (c == C("sl1")) & (tex < 0.10)] = C("sl2")
        c[m & (c == C("sl1")) & (tex > 0.93)] = C("sl0")
        # Engraving: cut in dark, the lower right lip catching the light.
        g = np.zeros((H, W), bool)
        for y, r in enumerate(rows):
            for x, ch in enumerate(r):
                if ch == "X":
                    g[8 + y, 7 + x] = True
        c[g] = C("ink2")
        c[shift(g, 1, 1) & ~g & m] = C("sl3")
        # Grass and moss at the foot.
        foot = m & (yy >= 27)
        c[foot & (B < 0.6)] = C("oc1")
        c[(yy == 29) & m] = C("oc0")
        rng = np.random.default_rng(80 + i)
        for _ in range(11):
            x = int(rng.integers(0, W))
            hgt = int(rng.choice([1, 2, 2, 3, 4]))
            lean = int(rng.choice([-1, 0, 0, 1]))
            for k in range(hgt):
                y, xx_ = 31 - k, x + (lean if k >= 2 else 0)
                if 0 <= y < H and 0 <= xx_ < W:
                    c[y, xx_] = C("oc3") if k == hgt - 1 and hgt > 2 else C("oc2") if k == hgt - 1 else C("oc1")
        # A one-pixel ink outline.
        o = shift(m, 1, 0) | shift(m, -1, 0) | shift(m, 0, 1) | shift(m, 0, -1)
        c[o & ~m & (c == CLEAR)] = C("ink0")
        to_rgb(c, alpha=True).save(dest / f"stone-{name}.png")
    print("session stones")


if __name__ == "__main__":
    jobs = {"bootmenu": bootmenu, "cover": cover, "lock": lock, "icons": icons, "portraits": portraits, "bar": bar_sprites, "session": session_sprites}
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    for name, job in jobs.items():
        if what in (name, "all"):
            job()
