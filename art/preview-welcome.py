"""Render the first-boot welcome's four pages and the key sheet over the
wallpaper, offscreen.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/preview-welcome.py OUTDIR
"""
import json
import sys
from pathlib import Path

from PySide6.QtCore import QSize, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
out = Path(sys.argv[1] if len(sys.argv) > 1 else "/tmp")
share = Path("/tmp/reaper-share")
(share).mkdir(exist_ok=True)
comp = share / "companion"
if not comp.exists():
    comp.symlink_to(pkg / "companion")
meta = json.loads((pkg / "companion/reaper.json").read_text())
W, H = 1280, 720
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Item {{
    width: {W}; height: {H}
    property string which: "welcome"
    Image {{ anchors.fill: parent; source: "{(pkg / 'wallpaper.png').as_uri()}"; smooth: false; fillMode: Image.PreserveAspectCrop }}
    Rectangle {{ anchors.fill: parent; color: "#131217"; opacity: 0.55 }}
    WelcomePanel {{
        objectName: "welcome"
        visible: parent.which === "welcome"
        x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2)
        share: "{share}"; reaperMeta: {json.dumps(meta)}; animate: false
    }}
    KeysPanel {{
        visible: parent.which === "keys"
        x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2)
    }}
}}
'''
h = Path("/tmp/preview-welcome.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(W, H))
v.show()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
from PySide6.QtCore import QObject
w = root.findChild(QObject, "welcome")
for p in range(4):
    w.setProperty("page", p)
    if p == 3:
        w.setProperty("soundOn", True)
    QTest.qWait(200)
    v.grabWindow().save(str(out / f"welcome-{p + 1}.png"))
root.setProperty("which", "keys")
QTest.qWait(200)
v.grabWindow().save(str(out / "keys.png"))
print("saved", out)
