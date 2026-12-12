"""Render the whole desktop through real Qt (offscreen): the graveyard, the top
bar, a notification and the launcher, laid out as on a 1920x1080 screen.

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/preview-desktop.py OUT.png [launcher]

Reads the art straight from the package folders, not /usr/share. Only the pure
QtQuick halves (Scene, BarContent, NotificationCard, LauncherPanel) load here;
the Quickshell wrappers that feed them need a real Hyprland session."""
import json
import sys
from pathlib import Path

from PySide6.QtCore import QSize, QTimer, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView

root = Path(__file__).resolve().parent.parent
pkg = root / "packages/reaper-os-desktop"
out = Path(sys.argv[1])
launcher = len(sys.argv) > 2 and sys.argv[2] == "launcher"
w, h = 1920, 1080
# The bar looks for the 16px icon under its installed name.
icons = Path("/tmp/reaper-preview-icons")
icons.mkdir(exist_ok=True)
(icons / "reaper-os.png").write_bytes((pkg / "icons/reaper-os-16.png").read_bytes())
meta = json.loads((pkg / "scene/scene.json").read_text())
sprites = json.loads((pkg / "companion/reaper.json").read_text())
apps = [("Firefox", "Web Browser"), ("Files", "File Manager"), ("Fiery", "Notes"), ("kitty", "Terminal"),
        ("Krita", "Paint"), ("Settings", ""), ("Spotify", "Music"), ("Steam", "Games")]
apps_js = ",".join(f'{{name: "{a}", generic: "{g}", keywords: [], icon: ""}}' for a, g in apps)
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Item {{
    width: {w}; height: {h}
    Rectangle {{ anchors.fill: parent; color: "#131217" }}
    Scene {{
        anchors.fill: parent
        dir: "{pkg / 'scene'}"; companionDir: "{pkg / 'companion'}"
        meta: {json.dumps(meta)}; sprites: {json.dumps(sprites)}
        parallax: -0.5; running: false; tick: 40; mood: "idle"
    }}
    Rectangle {{ anchors.fill: parent; color: "#80131217"; visible: {str(launcher).lower()} }}
    BarContent {{
        width: parent.width
        dir: "{pkg / 'bar'}"; iconDir: "{icons}"
        activeWorkspace: 2; occupied: [1, 2, 4]
        now: new Date(2026, 11, 12, 21, 40)
        battery: 76; updates: 12; volume: 0.6; animate: false
    }}
    NotificationCard {{
        x: parent.width - width - 12; y: 48
        appName: "reaperd"; summary: "12 updates are waiting"
        body: "Nothing urgent. They'll keep until you're ready."
        portraitDir: "{pkg / 'notify'}"; animate: false; timeout: 0
    }}
    LauncherPanel {{
        visible: {str(launcher).lower()}
        x: Math.round((parent.width - width) / 4) * 2; y: 238
        apps: [{apps_js}]; portraitDir: "{pkg / 'notify'}"; animate: false
        Component.onCompleted: query = "f"
    }}
}}
'''
harness = Path("/tmp/desktop-harness.qml")
harness.write_text(qml)
app = QGuiApplication(sys.argv)
view = QQuickView()
view.setSource(QUrl.fromLocalFile(str(harness)))
for e in view.errors():
    print("QML:", e.toString())
view.resize(QSize(w, h))
view.show()
QTimer.singleShot(1800, lambda: (view.grabWindow().save(str(out)), app.quit()))
app.exec()
