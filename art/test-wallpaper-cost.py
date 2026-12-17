"""The graveyard drawn at art size and blown up (DayNight.lowRes) must look
exactly like drawing every layer at screen size, and cost less to draw.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a -s "-screen 0 2000x1200x24" \\
        python3 art/test-wallpaper-cost.py

Under xvfb Mesa draws on the CPU, as in a VM with no graphics card.
"""
import json
import sys
import time
from pathlib import Path

from PySide6.QtCore import QObject, QSize, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
app = QGuiApplication(sys.argv)
problems = []


def view(w, h, weather):
    qml = Path(f"/tmp/test-wallpaper-cost-{w}.qml")
    qml.write_text(f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Item {{ width: {w}; height: {h}
    DayNight {{ objectName: "scenes"; anchors.fill: parent; share: "{pkg}"; running: false; weather: "{weather}" }}
}}
''')
    v = QQuickView()
    v.setSource(QUrl.fromLocalFile(str(qml)))
    for e in v.errors():
        problems.append(e.toString())
    v.resize(QSize(w, h))
    dn = v.rootObject().findChild(QObject, "scenes")
    dn.setProperty("nightMeta", json.loads((pkg / "scene/scene.json").read_text()))
    dn.setProperty("sprites", json.loads((pkg / "companion/reaper.json").read_text()))
    v.show()
    QTest.qWaitForWindowExposed(v)
    QTest.qWait(1200)
    return v, dn


def cost(dn, low):
    dn.setProperty("lowRes", low)
    dn.setProperty("running", True)
    QTest.qWait(500)
    c0, t0 = time.process_time(), time.time()
    QTest.qWait(4000)
    c1, t1 = time.process_time(), time.time()
    dn.setProperty("running", False)
    QTest.qWait(300)
    return (c1 - c0) / (t1 - t0)


for w, h, weather in ((1366, 768, "storm"), (1280, 800, "snow"), (1920, 1080, "")):
    v, dn = view(w, h, weather)
    dn.setProperty("lowRes", False)
    QTest.qWait(400)
    full = v.grabWindow()
    dn.setProperty("lowRes", True)
    QTest.qWait(400)
    low = v.grabWindow()
    if full.size() != low.size():
        problems.append(f"{w}x{h}: sizes differ")
    elif full != low:
        n = sum(1 for y in range(0, h, 2) for x in range(0, w, 2) if full.pixel(x, y) != low.pixel(x, y))
        problems.append(f"{w}x{h} {weather or 'clear'}: {n} sampled pixels differ drawn at art size")
    if w == 1920:
        a, b = cost(dn, False), cost(dn, True)
        print(f"1920x1080 animated: {a:.0%} of a core at screen size, {b:.0%} at art size")
        if b > 0.8 * a:
            problems.append(f"drawing at art size isn't cheaper: {b:.0%} against {a:.0%}")
    v.close()

if problems:
    print(*problems, sep="\n")
    sys.exit(1)
print("wallpaper: drawn at art size, the same pixels at 1366x768 in a storm, 1280x800 in snow and 1920x1080, for less work")
