#!/usr/bin/env python3
"""Render the login slash through real Qt (offscreen) over a picture, to PNG frames.

    xvfb-run -a python3 art/preview-slash.py packages/reaper-os-desktop/quickshell desktop.png out/ 84 1280 720

Needs PySide6 and an OpenGL driver (Mesa llvmpipe is fine): set QSG_RHI_BACKEND=opengl."""
import sys, os
from pathlib import Path
from PySide6.QtCore import QUrl, QSize, QTimer
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView

qdir, under, out, n, w, h = Path(sys.argv[1]).resolve(), sys.argv[2], Path(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5]), int(sys.argv[6])
out.mkdir(parents=True, exist_ok=True)
app = QGuiApplication(sys.argv)
view = QQuickView()
qml = f'''
import QtQuick
import "{qdir.as_uri()}"
Item {{
    width: {w}; height: {h}
    Image {{ anchors.fill: parent; source: "{Path(under).as_uri()}"; fillMode: Image.PreserveAspectCrop }}
    SlashEffect {{ id: fx; objectName: "fx"; anchors.fill: parent }}
}}
'''
(out / "harness.qml").write_text(qml)
view.setSource(QUrl.fromLocalFile(str(out / "harness.qml")))
for e in view.errors():
    print("QML:", e.toString())
view.resize(QSize(w, h))
view.show()
fx = view.rootObject().findChild(object, "fx")
state = {"i": 0}
def step():
    i = state["i"]
    if i >= n:
        app.quit(); return
    fx.setProperty("progress", i / (n - 1))
    QTimer.singleShot(30, lambda: (view.grabWindow().save(str(out / f"f{i:04d}.png")), state.update(i=i + 1), QTimer.singleShot(1, step)))
QTimer.singleShot(400, step)
app.exec()
