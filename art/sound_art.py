"""Make Reaper OS's sounds from scratch: short pixel-ish UI sounds and two
looping graveyard ambiences. Nothing sampled; every sound is synthesised here,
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
    length = max(len(t) for _, t in tracks)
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


if __name__ == "__main__":
    ui_sounds()
    ambiences()
    for f in sorted(OUT.glob("*.wav")):
        print(f"{f.name:22s} {f.stat().st_size // 1024:5d} KB")
