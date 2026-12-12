"""Render a short reel of the desktop in motion through real Qt (offscreen):
the night graveyard (storm cloud, candles, embers), a workspace switch, the
launcher, the volume popup, the power menu, a notification, and the change to
day. Every frame is set from the clock in at(t), so the reel is exact, not a
screen recording; the timings match the shell's (Launcher.qml, Osd.qml,
SessionMenu.qml, Wallpaper.qml, DayNight.qml).

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/preview-motion.py OUTDIR [SECONDS]
    ffmpeg -framerate 30 -i OUTDIR/f%04d.png -c:v libx264 -pix_fmt yuv420p reel.mp4
"""
import json
import sys
from pathlib import Path

from PySide6.QtCore import QMetaObject, QSize, Q_ARG, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView

root = Path(__file__).resolve().parent.parent
pkg = root / "packages/reaper-os-desktop"
out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
seconds = float(sys.argv[2]) if len(sys.argv) > 2 else 14.0
fps = 30
w, h = 1920, 1080
icons = Path("/tmp/reaper-preview-icons")
icons.mkdir(exist_ok=True)
(icons / "reaper-os.png").write_bytes((pkg / "icons/reaper-os-16.png").read_bytes())
night = json.loads((pkg / "scene/scene.json").read_text())
day = json.loads((pkg / "scene-day/scene.json").read_text())
sprites = json.loads((pkg / "companion/reaper.json").read_text())
apps = [("Firefox", "Web Browser"), ("Files", "File Manager"), ("Fiery", "Notes"), ("kitty", "Terminal"),
        ("Krita", "Paint"), ("Settings", ""), ("Spotify", "Music"), ("Steam", "Games")]
apps_js = ",".join(f'{{name: "{a}", generic: "{g}", keywords: [], icon: ""}}' for a, g in apps)
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Item {{
    id: top
    width: {w}; height: {h}
    // Easing, as the shell uses it.
    function clamp01(x) {{ return Math.max(0, Math.min(1, x)) }}
    function outCubic(x) {{ x = clamp01(x); return 1 - Math.pow(1 - x, 3) }}
    function inCubic(x) {{ x = clamp01(x); return x * x * x }}
    function inOutSine(x) {{ x = clamp01(x); return -(Math.cos(Math.PI * x) - 1) / 2 }}
    // 0 -> 1 from t0 over d ms, back to 0 from t1 over d2 ms.
    function inOut(t, t0, d, t1, d2) {{
        if (t < t0) return 0
        if (t < t1) return outCubic((t - t0) * 1000 / d)
        return 1 - inCubic((t - t1) * 1000 / d2)
    }}
    function stepTo(t, marks, ms, from) {{     // glide from mark to mark
        let v = from
        for (const m of marks) if (t >= m[0]) v = v + (m[1] - v) * outCubic((t - m[0]) * 1000 / ms)
        return v
    }}

    function at(t) {{
        const tick = Math.floor(t * 12)
        const dayAmt = inOutSine((t - 11.2) / 2.4)
        nightScene.tick = tick; dayScene.tick = tick
        const par = t < 2 ? -0.5 : -0.5 + 0.5 * outCubic((t - 2) / 0.5)
        nightScene.parallax = par; dayScene.parallax = par
        nightScene.visible = dayAmt < 1
        dayScene.visible = dayAmt > 0
        dayScene.sweep = dayAmt
        bar.flameFrame = Math.floor(t / 0.16) % 4
        bar.activeWorkspace = t < 2 ? 2 : 3
        bar.day = dayAmt > 0.5
        // A notification slides in, and out again at the end.
        note.slide = t < 0.6 ? note.width : t < 12.4 ? note.width * (1 - outCubic((t - 0.6) / 0.22))
                                               : (note.width + 12) * inCubic((t - 12.4) / 0.16)
        // The launcher: open, type, walk the list, close.
        const lr = inOut(t, 3.2, 180, 5.4, 120)
        launcher.visible = lr > 0
        launcher.reveal = lr
        const q = t < 3.7 ? "" : t < 3.9 ? "f" : t < 4.1 ? "fi" : "fi"
        if (launcher.query !== q) launcher.query = q
        launcher.selected = t < 4.5 ? 0 : t < 4.8 ? 1 : 2
        launcher.selY = stepTo(t, [[4.5, 1], [4.8, 2]], 90, 0) * launcher.rowH
        launcher.shownHeight = launcher.fullHeight
        scrim.color = Qt.rgba(0x13 / 255, 0x12 / 255, 0x17 / 255, 0.5 * lr)
        // The volume popup: four notches up.
        const orv = inOut(t, 6.0, 140, 7.8, 260)
        osd.visible = orv > 0
        osd.reveal = orv
        osd.value = t < 6.2 ? 0.40 : t < 6.4 ? 0.45 : t < 6.6 ? 0.50 : t < 6.8 ? 0.55 : 0.60
        osd.shownValue = stepTo(t, [[6.2, 0.45], [6.4, 0.5], [6.6, 0.55], [6.8, 0.6]], 110, 0.4)
        osd.flick = Math.floor(t / 0.14) % 3 === 0
        // The power menu: stones rise, the candle walks, they sink.
        const sr = inOut(t, 8.0, 320, 10.2, 180)
        session.visible = sr > 0
        session.reveal = sr
        session.selected = t < 8.9 ? 0 : t < 9.4 ? 1 : 2
        session.candleX = stepTo(t, [[8.9, 1], [9.4, 2]], 140, 0) * (24 + 14) * session.k
        session.flame = Math.floor(t / 0.16) % 4
        dark.color = Qt.rgba(0x0b / 255, 0x0a / 255, 0x0d / 255, 0.75 * sr)
    }}

    Rectangle {{ anchors.fill: parent; color: "#131217" }}
    Scene {{
        id: nightScene
        anchors.fill: parent
        dir: "{pkg / 'scene'}"; companionDir: "{pkg / 'companion'}"
        meta: {json.dumps(night)}; sprites: {json.dumps(sprites)}
        running: false; ownClock: false; mood: "idle"
    }}
    Scene {{
        id: dayScene
        anchors.fill: parent
        dir: "{pkg / 'scene-day'}"; companionDir: "{pkg / 'companion'}"
        meta: {json.dumps(day)}; sprites: {json.dumps(sprites)}
        running: false; ownClock: false; mood: "idle"
        property real sweep: 0
        layer.enabled: true
        layer.effect: DitherEffect {{
            progress: dayScene.sweep
            cell: dayScene.k
            origin: Qt.point(dayScene.ox, dayScene.oy)
            axis: Qt.point(0.5, 0)
        }}
    }}
    Rectangle {{ id: scrim; anchors.fill: parent; color: "transparent" }}
    Rectangle {{ id: dark; anchors.fill: parent; color: "transparent" }}
    BarContent {{
        id: bar
        width: parent.width
        dir: "{pkg / 'bar'}"; iconDir: "{icons}"
        occupied: [1, 2, 4]
        now: new Date(2026, 11, 12, 21, 40)
        battery: 76; updates: 12; volume: 0.6; animate: false; modeSetting: "auto"
    }}
    NotificationCard {{
        id: note
        x: parent.width - width - 12; y: 48
        appName: "reaperd"; summary: "12 updates are waiting"
        body: "Nothing urgent. They'll keep until you're ready."
        portraitDir: "{pkg / 'notify'}"; animate: false; timeout: 0
    }}
    LauncherPanel {{
        id: launcher
        x: Math.round((parent.width - width) / 4) * 2; y: 238
        apps: [{apps_js}]; portraitDir: "{pkg / 'notify'}"; animate: false
    }}
    SessionPanel {{
        id: session
        x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2)
        dir: "{pkg / 'session'}"; barDir: "{pkg / 'bar'}"; animate: false
    }}
    OsdPanel {{
        id: osd
        x: Math.round((parent.width - width) / 2); y: parent.height - height - 72
        barDir: "{pkg / 'bar'}"; animate: false
    }}
}}
'''
harness = Path("/tmp/motion-harness.qml")
harness.write_text(qml)
app = QGuiApplication(sys.argv)
view = QQuickView()
view.setSource(harness.as_uri())
for e in view.errors():
    print("QML:", e.toString())
view.resize(QSize(w, h))
view.show()
rootObj = view.rootObject()
n = int(seconds * fps)
start = int(sys.argv[3]) if len(sys.argv) > 3 else 0
for i in range(start, n):
    QMetaObject.invokeMethod(rootObj, "at", Qt.DirectConnection, Q_ARG("QVariant", i / fps))
    app.processEvents()
    view.grabWindow().save(str(out / f"f{i:04d}.png"))
print("frames", n)
