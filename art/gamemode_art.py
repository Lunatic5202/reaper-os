"""The game mode cut-in: a small plate in the corner where the reaper snuffs
out his lantern, settles down to sleep and wishes you good hunting. One sheet,
frames side by side, played once at FPS when a game goes fullscreen.

    python3 art/gamemode_art.py           write the sheet into the desktop package
    python3 art/gamemode_art.py preview   /tmp/gamemode.png, every frame at 3x
"""
import json
import sys
from pathlib import Path

import numpy as np

import pixkit as P
from pixkit import C, CLEAR
import reaper_sprite as R
from graveyard import LANTERN, LANTERN_FLAMES, FLAME_KEY

W, H = 136, 66
FPS = 12
OPEN, HOLD_LIT, SNUFF, SLEEP, CLOSE = 4, 8, 5, 11, 4
N = OPEN + HOLD_LIT + SNUFF + SLEEP + CLOSE          # 32 frames, 2.7 s
GROUND = 59
RX, RY = -6, 3                                        # where the reaper's cell sits
LX = 60                                               # the lantern, by his feet
TX = 74                                               # the words

IDLE = R.sheet("idle")[0]
SLEEPING = R.sheet("sleeping")[0]


def cell(sheet, i):
    w = R.CW
    n = sheet.shape[1] // w
    return sheet[:, (i % n) * w:(i % n + 1) * w]


def plate():
    c = np.full((H, W), C("ink1"), np.uint8)
    c[0, :] = c[-1, :] = c[:, 0] = c[:, -1] = C("sl0")
    # The ground he stands on: a band of dark earth with a few ochre tufts.
    c[GROUND + 1:H - 1, 1:W - 1] = C("ink2")
    c[GROUND + 1, 1:W - 1] = C("oc0")
    for x in range(3, W - 3, 7):
        c[GROUND, x + (x // 7) % 3] = C("oc1")
    # Stepped corners, two pixels then one, like the rest of the desktop's frames.
    for (y, x0, x1) in [(0, 0, 3), (1, 0, 2), (2, 0, 1)]:
        for ys in (y, H - 1 - y):
            c[ys, x0:x1] = CLEAR
            c[ys, W - x1:W - x0] = CLEAR
    for (y, x) in [(0, 3), (1, 2), (2, 1), (3, 0)]:
        for ys in (y, H - 1 - y):
            c[ys, x] = C("sl0")
            c[ys, W - 1 - x] = C("sl0")
    return c


def lantern(c, flame):
    """flame: an index into LANTERN_FLAMES, 'small', 'ember' or None."""
    x, y = LX, GROUND - 8
    for yy, row in enumerate(LANTERN):
        for xx, ch in enumerate(row):
            if ch == "k":
                c[y + yy, x + xx] = C("ink0")
    c[y + 2, x + 1:x + 4] = C("ink3")
    if flame is None:
        return
    if flame == "small":
        rows = ["...", "...", ".b.", "cdc"]
    elif flame == "ember":
        rows = ["...", "...", "...", ".a."]
    else:
        rows = LANTERN_FLAMES[flame]
    for yy, row in enumerate(rows):
        for xx, ch in enumerate(row):
            if ch != ".":
                c[y + 3 + yy, x + 1 + xx] = C(FLAME_KEY[ch])


def glow(c, strength):
    """Warm light on the ground by the lantern: a flat band, a dither strip at its ends."""
    if strength <= 0:
        return
    y = GROUND + 1
    mid = LX + 2
    for dx in range(-6, 7):
        x = mid + dx
        if abs(dx) <= 2 * strength:
            c[y, x] = C("oc2")
        elif abs(dx) <= 4 * strength or (abs(dx) <= 6 and (x + y) % 2 == 0):
            c[y, x] = C("oc1")


def smoke(c, t):
    """A thread of smoke after the flame goes out, t frames on."""
    x, y = LX + 2, GROUND - 9
    for k in range(min(t, 4)):
        yy = y - k * 2 - (t - k) // 2
        xx = x + (1 if (k + t) % 3 == 0 else 0) - (1 if k == 3 else 0)
        if 1 < yy:
            c[yy, xx] = C("sl3" if k < 2 else "sl1")


def words(c, typed, flick):
    a = P.text_mask("GAME MODE")
    ys, xs = np.where(a)
    for y, x in zip(ys, xs):
        c[20 + y, TX + x] = C("sl2")
    text = "GOOD HUNTING"
    x = TX
    for i, ch in enumerate(text[:typed]):
        m = P.text_mask(ch)
        ys, xs = np.where(m)
        col = C("ru3") if (i == typed - 1 and flick) else C("cr0")
        for y, xx in zip(ys, xs):
            c[30 + y, x + xx] = col
        x += m.shape[1] + 1
    # A rust rule that draws itself under the words.
    full = sum(P.text_mask(ch).shape[1] + 1 for ch in text) - 1
    rule = int(full * min(1.0, typed / len(text)))
    if rule:
        c[37, TX:TX + rule] = C("ru1")


def reveal(c, frac, from_left=True):
    """Unfold or fold the plate: only a part of its width shows, with a lit seam."""
    w = max(2, int(round(W * frac)))
    out = np.full_like(c, CLEAR)
    if from_left:
        out[:, :w] = c[:, :w]
        edge = w - 1
    else:
        out[:, :w] = c[:, :w]
        edge = w - 1
    for y in range(3, H - 3):
        if out[y, edge] != CLEAR:
            out[y, edge] = C("sl1")
    return out


def blend(a, b, t):
    """Ordered-dither crossfade between two sprites, t from 0 (a) to 1 (b)."""
    th = P.bayer(*a.shape)
    out = a.copy()
    take = th < t
    out[take] = b[take]
    return out


def frame(i):
    c = plate()
    # Which part of the story this frame tells.
    lit_until = OPEN + HOLD_LIT
    snuffed = lit_until + SNUFF
    if i < lit_until:
        stamp = cell(IDLE, i)
        lamp = [0, 1, 0, 2, 0, 3, 0, 4, 1, 0, 2, 0][i % 12]
        glow(c, 1)
    elif i < snuffed:
        k = i - lit_until
        # He watches the flame die, then sinks down to sleep.
        stamp = cell(IDLE, i)
        if k >= SNUFF - 2:
            stamp = blend(cell(IDLE, i), cell(SLEEPING, 0), (k - (SNUFF - 3)) / 3)
        lamp = "small" if k == 0 else "ember" if k < 3 else None
        if k == 0:
            glow(c, 0.5)
        if k >= 1:
            smoke(c, k)
    else:
        k = i - snuffed
        stamp = cell(SLEEPING, k)
        lamp = None
        smoke(c, SNUFF + k)
    P.stamp(c, stamp, RX, RY)
    lantern(c, lamp)   # in front of the reaper
    typed = max(0, min(12, i - OPEN - 1))
    words(c, typed, flick=(0 < typed < 12 and i % 2 == 0))
    if i < OPEN:
        return reveal(c, [0.18, 0.45, 0.75, 0.96][i])
    if i >= N - CLOSE:
        return reveal(c, [0.92, 0.64, 0.34, 0.1][i - (N - CLOSE)])
    return c


def sheet():
    return np.hstack([frame(i) for i in range(N)])


def main():
    out = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop/gamemode"
    s = sheet()
    if len(sys.argv) > 1 and sys.argv[1] == "preview":
        frames = [P.up(P.to_rgb(frame(i), alpha=True), 3) for i in range(N)]
        from PIL import Image
        cols = 4
        rows = (N + cols - 1) // cols
        im = Image.new("RGBA", (cols * W * 3 + (cols + 1) * 6, rows * H * 3 + (rows + 1) * 6), (60, 60, 60, 255))
        for i, f in enumerate(frames):
            im.paste(f, (6 + (i % cols) * (W * 3 + 6), 6 + (i // cols) * (H * 3 + 6)), f)
        im.save("/tmp/gamemode.png")
        return
    out.mkdir(parents=True, exist_ok=True)
    P.to_rgb(s, alpha=True).save(out / "gamemode.png")
    (out / "gamemode.json").write_text(json.dumps({"cell": [W, H], "frames": N, "fps": FPS}) + "\n")


if __name__ == "__main__":
    main()
