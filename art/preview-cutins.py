"""Every unlock cut-in, frame by frame, on the real lock screen, as contact
sheets: /tmp/cutin-<scene>.png, one tile per few frames.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/preview-cutins.py [scene ...] [--every N]
"""
import json
import sys
from pathlib import Path

from PySide6.QtCore import QObject, QSize, QUrl
from PySide6.QtGui import QGuiApplication, QImage, QPainter
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
args = [a for a in sys.argv[1:] if not a.startswith("--")]
every = int(sys.argv[sys.argv.index("--every") + 1]) if "--every" in sys.argv else 4
if "--every" in sys.argv:
    args.remove(str(every))
scenes = args or ["slash", "stage", "banner", "fight", "battle"]
W, H = 960, 540
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Item {{
    width: {W}; height: {H}
    LockView {{
        id: lv; objectName: "lock"; anchors.fill: parent
        share: "{pkg}"; phase: "night"; reduced: true
        now: new Date(2026, 11, 13, 23, 47)
    }}
}}
'''
Path("/tmp/preview-cutins.qml").write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile("/tmp/preview-cutins.qml"))
for e in v.errors():
    print(e.toString())
v.resize(QSize(W, H))
lv = v.rootObject().findChild(QObject, "lock")
for name, d in (("nightMeta", "scene"), ("dayMeta", "scene-day"), ("duskMeta", "scene-dusk"), ("dawnMeta", "scene-dawn")):
    p = pkg / d / "scene.json"
    lv.setProperty(name, json.loads(p.read_text()) if p.exists() else None)
lv.setProperty("sprites", json.loads((pkg / "companion/reaper.json").read_text()))
v.show()
QTest.qWaitForWindowExposed(v)
QTest.qWait(1500)
ci = v.rootObject().findChild(QObject, "cutin")
ci.setProperty("manual", True)
lv.setProperty("reduced", False)
for sc in scenes:
    lv.setProperty("auth", "idle")
    QTest.qWait(600)
    lv.setProperty("cutin", sc)
    lv.setProperty("auth", "accepted")
    QTest.qWait(100)
    n = ci.property("frames")
    picks = list(range(0, n, every))
    tw, th = W // 2, H // 2
    cols = 4
    sheet = QImage(tw * cols, th * ((len(picks) + cols - 1) // cols), QImage.Format_RGB32)
    sheet.fill(0)
    painter = QPainter(sheet)
    for i, f in enumerate(picks):
        ci.setProperty("t", (f + 0.5) / n)
        QTest.qWait(60)
        img = v.grabWindow().scaled(tw, th)
        painter.drawImage((i % cols) * tw, (i // cols) * th, img)
        painter.setPen(0xffffff)
        painter.drawText((i % cols) * tw + 6, (i // cols) * th + 14, f"{sc} {f}")
    painter.end()
    out = f"/tmp/cutin-{sc}.png"
    sheet.save(out)
    print(out, n, "frames")
