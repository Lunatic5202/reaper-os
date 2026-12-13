#!/usr/bin/env python3
"""Render Scene.qml through real Qt (offscreen) to check the layers line up.

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/preview-scene.py OUTDIR [W H PARALLAX TICK MOOD SCENEDIR]

KEEPSAKES="candles flowers seed" in the environment shows the hill's keepsakes;
WEATHER=rain|storm|snow|fog (and WEATHER_AMOUNT=0..1) the weather outside.

Reads the art straight from the package folders, not /usr/share."""
import json
import os
import sys
from pathlib import Path

from PySide6.QtCore import QSize, QTimer, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView

root = Path(__file__).resolve().parent.parent
pkg = root / "packages/reaper-os-desktop"
out = Path(sys.argv[1])
w, h = (int(sys.argv[2]), int(sys.argv[3])) if len(sys.argv) > 3 else (1920, 1080)
par = float(sys.argv[4]) if len(sys.argv) > 4 else 0.0
tick = int(sys.argv[5]) if len(sys.argv) > 5 else 0
mood = sys.argv[6] if len(sys.argv) > 6 else "idle"
scene_dir = sys.argv[7] if len(sys.argv) > 7 else "scene"
kc, kf, ks = (os.environ.get("KEEPSAKES", "0 0 0").split() + ["0", "0", "0"])[:3]
out.mkdir(parents=True, exist_ok=True)
meta = json.loads((pkg / scene_dir / "scene.json").read_text())
sprites = json.loads((pkg / "companion/reaper.json").read_text())
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Item {{
    width: {w}; height: {h}
    Rectangle {{ anchors.fill: parent; color: "#131217" }}
    Scene {{
        objectName: "scene"; anchors.fill: parent
        dir: "{pkg / scene_dir}"; companionDir: "{pkg / 'companion'}"
        meta: {json.dumps(meta)}; sprites: {json.dumps(sprites)}
        parallax: {par}; running: false; tick: {tick}; mood: "{mood}"
        candles: {int(kc)}; flowers: {int(kf)}; keepsakeSeed: {int(ks)}
        lantern: {"true" if os.environ.get("LANTERN") else "false"}
        snow: {"true" if os.environ.get("SNOW") else "false"}
        season: "{os.environ.get("SEASON", "autumn")}"
        weather: "{os.environ.get("WEATHER", "")}"
        weatherAmount: {float(os.environ.get("WEATHER_AMOUNT", "1"))}
    }}
}}
'''
(out / "harness.qml").write_text(qml)
app = QGuiApplication(sys.argv)
view = QQuickView()
view.setSource(QUrl.fromLocalFile(str(out / "harness.qml")))
for e in view.errors():
    print("QML:", e.toString())
view.resize(QSize(w, h))
view.show()
QTimer.singleShot(1500, lambda: (view.grabWindow().save(str(out / "scene.png")), app.quit()))
app.exec()
