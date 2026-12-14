"""The graveyard under fractional scaling: at 125% and 150% every art pixel
has to cover a whole number of the screen's real pixels, all on one grid,
or the pixel art comes out in uneven stripes.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a -s "-screen 0 2400x1400x24" \
        python3 art/test-scaling.py [scale ...] [shot.png]

Draws DayNight (the wallpaper and the lock screen's scene) at 1280x720
logical pixels and checks where the colour changes: across a row it may only
change on the art grid, never between.
"""
import json
import math
import os
import subprocess
import sys
from pathlib import Path

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
args = sys.argv[1:]
shot = next((a for a in args if a.endswith(".png")), None)
scales = [a for a in args if not a.endswith(".png")]

if not os.environ.get("REAPER_SCALE_CHILD"):
    # One process per scale: Qt reads the scale factor once, at start.
    bad = 0
    for s in scales or ["1.5", "1.25", "1"]:
        env = {**os.environ, "QT_SCALE_FACTOR": s, "REAPER_SCALE_CHILD": "1"}
        r = subprocess.run([sys.executable, "-u", __file__] + ([shot.replace(".png", f"-{s}.png")] if shot else []),
                           env=env)
        bad |= r.returncode
    sys.exit(bad)

from PySide6.QtCore import QObject, QSize, QUrl  # noqa: E402
from PySide6.QtGui import QGuiApplication  # noqa: E402
from PySide6.QtQuick import QQuickView  # noqa: E402
from PySide6.QtTest import QTest  # noqa: E402

W, H = 1280, 720


def meta(d):
    p = pkg / d / "scene.json"
    return json.loads(p.read_text()) if p.exists() else None


qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Item {{
    width: {W}; height: {H}
    // The bar and a few panels: their art pixel has to be whole real pixels too.
    BarContent {{ objectName: "bar"; width: parent.width; dir: "{pkg / 'bar'}"; animate: false; visible: false }}
    CapturePanel {{ objectName: "capture"; barDir: "{pkg / 'bar'}"; animate: false; visible: false }}
    NotesPanel {{ objectName: "notes"; visible: false }}
    SessionPanel {{ objectName: "session"; visible: false }}
    DayNight {{
        objectName: "scenes"
        anchors.fill: parent
        share: "{pkg}"
        running: false
    }}
}}
'''
h = Path("/tmp/test-scaling.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(W, H))
dn = v.rootObject().findChild(QObject, "scenes")
night = meta("scene")
dn.setProperty("nightMeta", night)
dn.setProperty("sprites", json.loads((pkg / "companion/reaper.json").read_text()))
v.show()
QTest.qWaitForWindowExposed(v)
QTest.qWait(1500)
img = v.grabWindow()
scale = float(os.environ["QT_SCALE_FACTOR"])
problems = []
dpr = dn.property("dpr")
if abs(dpr - scale) > 1e-6:
    problems.append(f"the scene's dpr is {dpr}, the screen's {scale}")
for name, base in (("bar", 2), ("capture", 2), ("notes", 2), ("session", 3)):
    k = v.rootObject().findChild(QObject, name).property("k")
    real = k * scale
    if abs(real - round(real)) > 1e-6 or round(real) < base:
        problems.append(f"{name}: an art pixel is {real:g} real pixels")
wd, hd = img.width(), img.height()
if abs(wd - W * scale) > 1 or abs(hd - H * scale) > 1:
    problems.append(f"grabbed {wd}x{hd}, want {W * scale:g}x{H * scale:g}")
kd = max(1, math.ceil(max(wd / night["visible"], hd / night["height"])))


def residues(line, n):
    out = {}
    for i in range(1, n):
        if line(i) != line(i - 1):
            out[i % kd] = out.get(i % kd, 0) + 1
    return out


def grid(img, when, slack=0.0):
    cols, rows = {}, {}
    for y in range(5, hd - 5, max(1, hd // 60)):
        for r, c in residues(lambda x: img.pixel(x, y), wd).items():
            cols[r] = cols.get(r, 0) + c
    for x in range(5, wd - 5, max(1, wd // 60)):
        for r, c in residues(lambda y: img.pixel(x, y), hd).items():
            rows[r] = rows.get(r, 0) + c
    for what, got in (("across", cols), ("down", rows)):
        main = max(got.values()) if got else 0
        if len(got) != 1 and sum(got.values()) - main > slack * main:
            problems.append(f"{when}, {what}: colour changes off the {kd}-pixel grid: {dict(sorted(got.items()))}")


grid(img, "night")
# Settings > Screens can keep him off one screen: only his patch of grass changes.
dn.setProperty("showReaper", False)
QTest.qWait(300)
bare = v.grabWindow()
diff = sum(1 for y in range(0, hd, 3) for x in range(0, wd, 3) if bare.pixel(x, y) != img.pixel(x, y))
if not 0 < diff < (wd // 3) * (hd // 3) * 0.05:
    problems.append(f"the reaper switched off changed {diff} sampled pixels")
dn.setProperty("showReaper", True)
QTest.qWait(300)
if v.grabWindow() != img:
    problems.append("the reaper didn't come back as he was")
# Night turning to day: the dither between them keeps to the same grid.
dn.setProperty("dayMeta", meta("scene-day"))
dn.setProperty("day", True)
QTest.qWait(1400)
if not dn.property("changing"):
    problems.append("night to day: no change under way")
mid = v.grabWindow()
# The dither is drawn through the shrunk layer; a stray column or two of
# texels may land a pixel over for those few seconds, never more.
grid(mid, "night to day", slack=0.005)
if shot:
    mid.save(shot.replace('.png', '-change.png'))
    img.save(shot)
    print(shot)
if problems:
    print(f"at {scale:g}:", *problems, sep="\n  ")
    sys.exit(1)
print(f"scaling {scale:g}: every art pixel {kd}x{kd} real pixels, on one grid, night turning to day too; bar and panels whole; the reaper keeps off a screen when asked")
