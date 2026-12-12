"""Render the whole desktop through real Qt (offscreen): the graveyard, the top
bar, a notification and optionally the launcher, the power menu or the volume
popup, laid out as on a 1920x1080 screen.

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/preview-desktop.py OUT.png [day|dusk|dawn] [launcher[=QUERY]] [session] [osd] [settings[=nomusic]]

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
opts = sys.argv[2:]
tod = next((o for o in opts if o in ("day", "dusk", "dawn")), "night")
day = tod != "night"
launcher = next((o.split("=", 1)[1] if "=" in o else "f" for o in opts if o.startswith("launcher")), None)
session = "session" in opts
osd = "osd" in opts
settings = next((o.split("=", 1)[1] if "=" in o else "music" for o in opts if o.startswith("settings")), None)
scrim = launcher is not None or session
reveal = next((float(o.split("=", 1)[1]) for o in opts if o.startswith("reveal=")), 1.0)
w, h = 1920, 1080
# The bar looks for the 16px icon under its installed name.
icons = Path("/tmp/reaper-preview-icons")
icons.mkdir(exist_ok=True)
(icons / "reaper-os.png").write_bytes((pkg / "icons/reaper-os-16.png").read_bytes())
scene_dir = {"night": "scene", "day": "scene-day", "dusk": "scene-dusk", "dawn": "scene-dawn"}[tod]
meta = json.loads((pkg / scene_dir / "scene.json").read_text())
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
        dir: "{pkg / scene_dir}"; companionDir: "{pkg / 'companion'}"
        meta: {json.dumps(meta)}; sprites: {json.dumps(sprites)}
        parallax: -0.5; running: false; tick: 40; mood: "idle"
    }}
    Rectangle {{ anchors.fill: parent; color: "{'#c00b0a0d' if session else '#80131217'}"; visible: {str(scrim).lower()} }}
    BarContent {{
        width: parent.width
        dir: "{pkg / 'bar'}"; iconDir: "{icons}"
        activeWorkspace: 2; occupied: [1, 2, 4]
        now: new Date(2026, 11, 12, 21, 40)
        battery: 76; updates: 12; volume: 0.6; animate: false
        day: {str(tod in ('day', 'dusk')).lower()}; modeSetting: "auto"
    }}
    NotificationCard {{
        visible: {str(settings is None).lower()}
        x: parent.width - width - 12; y: 48
        appName: "reaperd"; summary: "12 updates are waiting"
        body: "Nothing urgent. They'll keep until you're ready."
        portraitDir: "{pkg / 'notify'}"; animate: false; timeout: 0
    }}
    LauncherPanel {{
        visible: {str(launcher is not None).lower()}
        x: Math.round((parent.width - width) / 4) * 2; y: 238
        apps: [{apps_js}]; portraitDir: "{pkg / 'notify'}"; animate: false
        actions: [{{id: "day", name: "Day", hint: "stay in daylight"}}, {{id: "night", name: "Night", hint: "stay in the dark"}},
                  {{id: "auto", name: "Follow the clock", hint: "day and night by the hour"}},
                  {{id: "companion", name: "Show or hide the reaper", hint: "the companion in the corner"}},
                  {{id: "lock", name: "Lock", hint: "he sleeps while you're away"}},
                  {{id: "power", name: "Power", hint: "log out, restart, shut down"}}]
        reveal: {reveal}
        Component.onCompleted: query = "{launcher or ''}"
    }}
    SessionPanel {{
        visible: {str(session).lower()}
        x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2)
        dir: "{pkg / 'session'}"; barDir: "{pkg / 'bar'}"; animate: false; selected: 3; reveal: {reveal}
    }}
    OsdPanel {{
        visible: {str(osd).lower()}
        x: Math.round((parent.width - width) / 2); y: parent.height - height - 72
        barDir: "{pkg / 'bar'}"; value: 0.62; animate: false; reveal: {reveal}
    }}
    QuickPanel {{
        visible: {str(settings is not None).lower()}
        x: parent.width - width - 12; y: 32 + 8
        barDir: "{pkg / 'bar'}"; animate: false; reveal: {reveal}
        wifiOn: true; wifiName: "graveyard-5g"; btOn: true; btName: "Bone Buds"
        modeSetting: "auto"; day: {str(day).lower()}; quiet: true; held: 3; sounds: true; ambience: true
        volume: 0.6; brightness: 0.8; battery: 76
        hasPlayer: {str(settings == "music").lower()}; title: "Requiem for the Lantern"; artist: "The Hollow Choir"
        playing: true; progress: 0.42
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
