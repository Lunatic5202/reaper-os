"""The website's pictures of What's busy and the keys on the screen, each
panel alone on a clear background, at two screen pixels to the art pixel.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/shot-busy.py site/shots
"""
import json
import sys
from pathlib import Path

from PySide6.QtCore import QRect, QSize, QUrl
from PySide6.QtGui import QColor, QGuiApplication
from PySide6.QtQuick import QQuickItem, QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
out = Path(sys.argv[1] if len(sys.argv) > 1 else ".")
MB = 1024
rows = [
    {"pid": 1, "name": "Steam", "cpu": 41.2, "mem": 812 * MB, "endable": True},
    {"pid": 2, "name": "Firefox", "cpu": 17.6, "mem": 1730 * MB, "endable": True},
    {"pid": 3, "name": "Foot", "cpu": 9.4, "mem": 96 * MB, "endable": True, "title": "make -j8"},
    {"pid": 4, "name": "Discord", "cpu": 3.1, "mem": 640 * MB, "endable": True},
    {"pid": 5, "name": "Reaper OS desktop", "cpu": 2.2, "mem": 410 * MB, "endable": False},
    {"pid": 6, "name": "Hyprland", "cpu": 1.4, "mem": 180 * MB, "endable": False},
    {"pid": 7, "name": "Files", "cpu": 0.3, "mem": 74 * MB, "endable": True},
    {"pid": 8, "name": "Sound (PipeWire)", "cpu": 0.2, "mem": 18 * MB, "endable": False},
]
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Item {{
    width: 1200; height: 700
    BusyPanel {{
        objectName: "busy"
        x: 10; y: 10
        animate: false
        items: {json.dumps(rows)}
        selected: 1; pickedPid: 2
        cpuAll: 38; mem: 4.6 * 1024 * 1024; memTotal: 15.5 * 1024 * 1024
    }}
    OskPanel {{
        objectName: "osk"
        y: 420
        width: 1180; height: implicitHeight
        animate: false
    }}
}}
'''
h = Path("/tmp/shot-busy.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setColor(QColor(0, 0, 0, 0))
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(1200, 700))
v.show()
QTest.qWaitForWindowExposed(v)
QTest.qWait(300)
img = v.grabWindow()
root = v.rootObject()
for name, file in (("busy", "busy-dec22.png"), ("osk", "keys-dec22.png")):
    it = root.findChild(QQuickItem, name)
    p = it.mapToScene(it.boundingRect().topLeft())
    r = QRect(int(p.x()), int(p.y()), int(it.width()), int(it.height()))
    if name == "osk":
        # Just the keyboard, not the empty width around it.
        w = int(it.property("artW") * it.property("k"))
        r = QRect(int(p.x() + (it.width() - w) / 2), int(p.y()), w, int(it.height()))
    img.copy(r).save(str(out / file))
    print(out / file, r.width(), r.height())
