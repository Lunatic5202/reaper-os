"""Make Reaper OS's sounds from scratch: short pixel-ish UI sounds and two
looping graveyard ambiences, and a sound for each unlock cut-in timed to its
frames. Nothing sampled; every sound is synthesised here,
so they're ours. Writes 16-bit mono WAVs into packages/reaper-os-desktop/sound/.

    python3 art/sound_art.py

UI sounds are low and soft (struck stone and small bells, run through a
sample-and-hold for a little grit). The ambiences are 20-second loops whose
ends are crossfaded into their starts so they repeat without a seam.
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop/sound"


def write(name, samples, peak=0.7, tail=0.015):
    """Normalise to `peak` and fade the last `tail` seconds so nothing clicks off."""
    samples = list(samples)
    f = n(tail)
    for i in range(min(f, len(samples))):
        samples[-1 - i] *= i / f
    if tail:
        for i in range(min(n(0.003), len(samples))):   # and no click on
            samples[i] *= i / n(0.003)
    top = max(1e-9, max(abs(s) for s in samples))
    g = peak / top
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * g)) * 32767)) for s in samples))


def n(sec):
    return int(sec * RATE)


def bell(f, dur, decay, partials=((1, 1), (2.76, 0.35), (5.4, 0.12)), attack=0.004):
    """A small struck bell: inharmonic partials, each dying faster than the last."""
    out = []
    for i in range(n(dur)):
        t = i / RATE
        env = min(1, t / attack) * math.exp(-t / decay)
        out.append(env * sum(a * math.sin(2 * math.pi * f * m * t) * math.exp(-t * (m - 1) * 2.5)
                             for m, a in partials))
    return out


def grit(samples, hold=3):
    """Sample-and-hold: the faint step of an old sound chip."""
    out, last = [], 0.0
    for i, s in enumerate(samples):
        if i % hold == 0:
            last = s
        out.append(last)
    return out


def lowpass(samples, cutoff):
    a = 1 - math.exp(-2 * math.pi * cutoff / RATE)
    out, y = [], 0.0
    for s in samples:
        y += a * (s - y)
        out.append(y)
    return out


def mix(*tracks):
    length = max(at + len(t) for at, t in tracks)
    out = [0.0] * length
    for at, t in tracks:
        for i, s in enumerate(t):
            if at + i < length:
                out[at + i] += s
    return out


def pad(samples, sec):
    return samples + [0.0] * max(0, n(sec) - len(samples))


def thud(dur=0.35, f=58, rnd=None):
    """Stone set down on stone: a low sine knock under a short, dark noise burst."""
    rnd = rnd or random.Random(7)
    noise = lowpass([rnd.uniform(-1, 1) for _ in range(n(dur))], 500)
    out = []
    for i in range(n(dur)):
        t = i / RATE
        out.append(0.9 * math.sin(2 * math.pi * f * t * (1 - 0.3 * t)) * math.exp(-t / 0.09)
                   + 1.6 * noise[i] * math.exp(-t / 0.03))
    return out


def ui_sounds():
    # Panels: a short low ping as they open, the same falling as they close.
    write("open", grit(pad(bell(330, 0.28, 0.07), 0.3)), 0.55)
    write("close", grit(pad(bell(247, 0.22, 0.05), 0.25)), 0.45)
    # A notification: two soft bell notes, the second lower.
    write("notify", grit(mix((0, bell(392, 0.5, 0.12)), (n(0.11), bell(294, 0.6, 0.16)))), 0.55)
    # Critical: a low bell tolled twice.
    toll = bell(147, 1.1, 0.35, ((1, 1), (2.0, 0.5), (2.76, 0.3), (5.4, 0.1)))
    write("critical", grit(mix((0, toll), (n(0.55), toll))), 0.65)
    # The lock: a gravestone settling. Unlock: the same, then a rising bell.
    write("lock", thud(), 0.6)
    write("unlock", grit(mix((0, [s * 0.6 for s in thud(0.25, 70)]),
                             (n(0.08), bell(262, 0.45, 0.1)), (n(0.18), bell(392, 0.5, 0.12)))), 0.55)
    # A screenshot: a stone shutter, two dry clicks and a small bell under them.
    rnd = random.Random(21)
    def click(dur, cut):
        return lowpass([rnd.uniform(-1, 1) * math.exp(-i / RATE / (dur / 4)) for i in range(n(dur))], cut)
    write("shutter", grit(mix((0, click(0.05, 2600)), (n(0.07), [s * 0.8 for s in click(0.07, 1500)]),
                              (n(0.07), [s * 0.25 for s in bell(523, 0.3, 0.08)]))), 0.5)
    # A recording starts: the open ping a fifth higher; it stops: the close one.
    write("record", grit(pad(bell(494, 0.3, 0.07), 0.32)), 0.5)
    # A wrong password: one dull knock.
    write("wrong", grit(pad([s * (1 if (i // 110) % 2 == 0 else -1) * math.exp(-i / RATE / 0.05)
                             for i, s in enumerate([0.4] * n(0.14))], 0.18), 2), 0.35)


def seamless(samples, fade):
    """Crossfade the last `fade` seconds into the first, so the loop has no seam."""
    f = n(fade)
    body = samples[:-f]
    tail = samples[-f:]
    for i in range(f):
        k = i / f
        body[i] = body[i] * k + tail[i] * (1 - k)
    return body


def wind(sec, rnd, cutoff=220, gusts=0.09):
    """Brown-ish noise, swelling in slow gusts."""
    raw, y = [], 0.0
    for _ in range(n(sec)):
        y = 0.985 * y + rnd.uniform(-1, 1) * 0.12
        raw.append(y)
    body = lowpass(raw, cutoff)
    p1, p2 = rnd.uniform(0, 6.28), rnd.uniform(0, 6.28)
    out = []
    for i, s in enumerate(body):
        t = i / RATE
        g = 0.55 + 0.3 * math.sin(2 * math.pi * gusts * t + p1) + 0.15 * math.sin(2 * math.pi * gusts * 2.7 * t + p2)
        out.append(s * g)
    return out


def crackle(sec, rnd, rate=7.0):
    """Candle and torch crackle: sparse tiny pops, a few in quick clusters."""
    out = [0.0] * n(sec)
    t = 0.0
    while t < sec:
        t += rnd.expovariate(rate)
        burst = 1 if rnd.random() < 0.7 else rnd.randint(2, 4)
        for b in range(burst):
            at = n(t + b * rnd.uniform(0.008, 0.03))
            amp = rnd.uniform(0.15, 1.0)
            for j in range(n(0.004)):
                if at + j < len(out):
                    out[at + j] += amp * rnd.uniform(-1, 1) * math.exp(-j / (RATE * 0.0012))
    return lowpass(out, 3500)


def chirp(rnd):
    """One small bird call: two or three quick falling notes."""
    out = []
    base = rnd.uniform(2300, 3400)
    for k in range(rnd.randint(2, 3)):
        f0, f1 = base * rnd.uniform(1.0, 1.15), base * rnd.uniform(0.7, 0.85)
        d = rnd.uniform(0.05, 0.09)
        ph = 0.0
        for i in range(n(d)):
            u = i / n(d)
            ph += 2 * math.pi * (f0 + (f1 - f0) * u) / RATE
            out.append(math.sin(ph) * math.sin(math.pi * u) ** 2)
        out += [0.0] * n(rnd.uniform(0.03, 0.07))
    return out


def ambiences():
    sec, fade = 22, 2
    rnd = random.Random(1347)
    w = wind(sec, rnd)
    c = crackle(sec, rnd)
    night = [a * 1.0 + b * 0.05 for a, b in zip(w, c)]
    write("ambience-night", seamless(night, fade), 0.5, tail=0)

    rnd = random.Random(1520)
    breeze = wind(sec, rnd, cutoff=420, gusts=0.06)
    birds = [0.0] * n(sec)
    t = rnd.uniform(1, 3)
    while t < sec - fade - 1:
        for i, s in enumerate(chirp(rnd)):
            at = n(t) + i
            if at < len(birds):
                birds[at] += s
        t += rnd.uniform(3.5, 7.5)
    day = [a * 0.8 + b * 0.012 for a, b in zip(breeze, birds)]
    write("ambience-day", seamless(day, fade), 0.38, tail=0)


# -- unlock cut-ins: one sound per scene, timed to its frames (24 a second) --

FPS = 24


def at(frame):
    return n(frame / FPS)


def whoosh(dur, lo=300, hi=2400, rnd=None, rise=True):
    """Air torn past: noise through a band that sweeps up (or down)."""
    rnd = rnd or random.Random(3)
    raw = [rnd.uniform(-1, 1) for _ in range(n(dur))]
    out, y1, y2 = [], 0.0, 0.0
    for i, x in enumerate(raw):
        u = i / max(1, len(raw) - 1)
        f = lo + (hi - lo) * (u if rise else 1 - u)
        a1 = 1 - math.exp(-2 * math.pi * f / RATE)
        a2 = 1 - math.exp(-2 * math.pi * f * 0.35 / RATE)
        y1 += a1 * (x - y1)
        y2 += a2 * (x - y2)
        out.append((y1 - y2) * math.sin(math.pi * u) ** 1.5)
    return out


def hit(dur=0.32, f=64, crunch=1.0, seed=5):
    """A blow landing: a falling sine knock, a bright crack and a gritty tail."""
    rnd = random.Random(seed)
    out = []
    for i in range(n(dur)):
        t = i / RATE
        out.append(1.0 * math.sin(2 * math.pi * f * t * (1 - 0.8 * t)) * math.exp(-t / 0.08)
                   + crunch * rnd.uniform(-1, 1) * math.exp(-t / 0.018))
    return grit(out, 2)


def boom(dur=0.9, f=44, seed=8):
    """A big landing: a long low knock with a rumble under it."""
    rnd = random.Random(seed)
    rumble = lowpass([rnd.uniform(-1, 1) for _ in range(n(dur))], 160)
    out = []
    for i in range(n(dur)):
        t = i / RATE
        out.append(math.sin(2 * math.pi * f * t * (1 - 0.35 * t)) * math.exp(-t / 0.22)
                   + 2.2 * rumble[i] * math.exp(-t / 0.3)
                   + 0.7 * rnd.uniform(-1, 1) * math.exp(-t / 0.012))
    return out


def blip(f, dur=0.04, duty=0.5):
    """An old sound chip's square note, for type and ticks."""
    out = []
    for i in range(n(dur)):
        ph = (i * f / RATE) % 1
        out.append((1 if ph < duty else -1) * (1 - i / n(dur)) ** 1.5)
    return out


def pop(seed):
    """A firework: a thump, then a fizz of crackle."""
    rnd = random.Random(seed)
    head = [rnd.uniform(-1, 1) * math.exp(-i / RATE / 0.02) for i in range(n(0.08))]
    return mix((0, lowpass(head, 1800)), (n(0.05), [s * 0.8 for s in crackle(0.45, rnd, rate=60)]))


def slide(f0, f1, dur, duty=0.5):
    """A square note gliding between two pitches."""
    out, ph = [], 0.0
    for i in range(n(dur)):
        u = i / n(dur)
        ph += (f0 + (f1 - f0) * u) / RATE
        out.append((1 if ph % 1 < duty else -1) * (1 - u) ** 0.5)
    return out


def scale(track, g):
    return [s * g for s in track]


def cutin_sounds():
    """Each scene's events, by the frame LockCutIn.qml draws them on."""
    tail = 0.5
    # slash: the cut, the screen tearing open, the eyes, the words, the close.
    ev = [(at(0), whoosh(0.22, 600, 4200, random.Random(1))), (at(3), hit(0.4, 72, 1.3, 1)),
          (at(5), scale(whoosh(0.35, 120, 700, random.Random(2)), 0.8)),
          (at(14), scale(bell(110, 0.9, 0.3, ((1, 1), (2.0, 0.4), (3.0, 0.2))), 0.7))]
    ev += [(at(16 + i * 2), scale(blip(220 + i * 18, 0.05, 0.25), 0.25)) for i in range(7)]
    ev += [(at(28), hit(0.3, 80, 1.0, 2)), (at(33), hit(0.35, 66, 1.1, 3)),
           (at(40), scale(whoosh(0.15, 800, 300, random.Random(4), False), 0.8)), (at(42), boom(0.7, 50, 2))]
    write("cutin-slash", pad(mix(*ev), 50 / FPS + tail), 0.72)

    # stage: the letters land as a rising run, fireworks, the score counting up.
    notes = [262, 294, 330, 392, 440, 523, 587, 659, 784, 880, 1047]
    ev = [(at(6 + i * 2), scale(grit(bell(f, 0.25, 0.06)), 0.5)) for i, f in enumerate(notes)]
    ev += [(at(26), hit(0.3, 90, 0.7, 4))]
    ev += [(at(f), scale(pop(f), 0.55)) for f in (18, 24, 31, 36)]
    ev += [(at(30) + n(0.045) * k, scale(blip(1320, 0.02, 0.5), 0.12)) for k in range(int((42 - 30) / FPS / 0.045))]
    ev += [(at(34), scale(grit(mix((0, bell(784, 0.4, 0.1)), (n(0.08), bell(1047, 0.6, 0.15)))), 0.45))]
    write("cutin-stage", pad(mix(*ev), 52 / FPS + tail), 0.68)

    # banner: quiet on purpose, a low bell tolled once and the wind rising.
    rnd = random.Random(77)
    w = wind(58 / FPS + tail, rnd, cutoff=300, gusts=0.3)
    w = [s * math.sin(math.pi * min(1, i / len(w))) for i, s in enumerate(w)]
    toll = bell(98, 2.2, 0.8, ((1, 1), (2.0, 0.5), (2.76, 0.3), (5.4, 0.1)))
    ev = [(0, scale(w, 2.5)), (at(4), toll), (at(4), scale(bell(196, 1.6, 0.5), 0.3))]
    write("cutin-banner", pad(mix(*ev), 58 / FPS + tail), 0.6)

    # fight: VS, READY? GO!, the dash, three hits, K.O., the lock falling.
    ev = [(at(0), whoosh(0.3, 200, 1800, random.Random(9))), (at(12), hit(0.4, 70, 1.2, 9)),
          (at(24), scale(whoosh(0.25, 2000, 500, random.Random(10), False), 0.6)),
          (at(25), scale(slide(330, 440, 0.18, 0.25), 0.3)), (at(31), hit(0.3, 96, 1.0, 11)),
          (at(31), scale(slide(523, 784, 0.12, 0.25), 0.3)),
          (at(35), whoosh(0.18, 500, 3600, random.Random(12)))]
    ev += [(at(f), hit(0.22, 110 - k * 12, 1.2, 20 + k)) for k, f in enumerate((39, 41, 43))]
    ev += [(at(50), boom(1.0, 42, 5)), (at(50), scale(slide(392, 98, 0.6, 0.5), 0.25)),
           (at(52) + n(0.18), scale(hit(0.25, 150, 0.6, 30), 0.6))]
    write("cutin-fight", pad(mix(*ev), 66 / FPS + tail), 0.72)

    # battle: the swipe in, the text typing, the slash, the health draining,
    # the lock fainting.
    ev = [(at(0), scale(slide(196, 784, 0.3, 0.25), 0.3))]
    lines = [(10, 21), (24, 18), (40, 21), (52, 19)]
    for start, length in lines:
        for k in range((length + 2) // 3):
            ev.append((at(start + k), scale(blip(988, 0.025, 0.5), 0.18)))
    ev += [(at(34), whoosh(0.2, 700, 4000, random.Random(14))), (at(35), hit(0.28, 100, 1.1, 14)),
           (at(36), scale(slide(880, 220, (44 - 36) / FPS, 0.125), 0.22)),
           (at(46), scale(slide(523, 65, 0.5, 0.5), 0.3)), (at(48) + n(0.25), scale(hit(0.3, 60, 0.5, 15), 0.8))]
    write("cutin-battle", pad(mix(*ev), 68 / FPS + tail), 0.65)


if __name__ == "__main__":
    ui_sounds()
    ambiences()
    cutin_sounds()
    for f in sorted(OUT.glob("*.wav")):
        print(f"{f.name:22s} {f.stat().st_size // 1024:5d} KB")
