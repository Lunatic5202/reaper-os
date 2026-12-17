"""Use the bar's tray offscreen: two apps sit in it, a left, middle and right
click each reach the bar's signal with the right button and a spot under the
bar for the menu, and an empty tray takes no room. The hourglass shows only
while it runs, with the time left, and a click on it stops it. What's playing
shows after the candles; a click plays or pauses, a right click skips. A
workspace with a window asking for you lights its candle. With a path, also save a
picture of the bar.

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-bar.py [shot.png [music.png]]
"""
import sys
from pathlib import Path

from PySide6.QtCore import QPoint, QPointF, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView, QQuickItem
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
icons = [(pkg / "icons" / n).as_uri() for n in ("reaper-os-16.png", "reaper-os-32.png")]
if len(icons) < 2:
    icons = [(pkg / "bar" / n).as_uri() for n in ("rec.png", "bolt.png")]
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Rectangle {{
    width: 900; height: 60; color: "#2a2a30"
    property var log: []
    BarContent {{
        id: b
        objectName: "bar"
        width: parent.width
        dir: "{pkg / 'bar'}"
        animate: false
        battery: 64
        tray: [{{ icon: "{icons[0]}", title: "one" }}, {{ icon: "{icons[1]}", title: "two" }}]
        onTrayClicked: (i, button, x, y) => log = log.concat([i + ":" + button + ":" + (y === b.bodyH) + ":" + (x > b.width / 2)])
        onHourglassClicked: log = log.concat(["hourglass"])
        onQuietClicked: log = log.concat(["quiet"])
        onPhoneClicked: log = log.concat(["phone"])
        onMusicClicked: button => log = log.concat(["music " + button])
        onAddonClicked: name => log = log.concat(["addon " + name])
    }}
}}
'''
h = Path("/tmp/test-bar.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.show()
QTest.qWait(300)
root = v.rootObject()
bar = root.findChild(QQuickItem, "bar")
tray = root.findChild(QQuickItem, "tray")
assert tray and tray.isVisible(), "tray not shown"

def slot(i):
    for c in tray.childItems():
        if c.objectName() == f"tray-{i}":
            return c
    raise AssertionError(f"no tray-{i}")

def click(item, button):
    p = item.mapToScene(QPointF(item.width() / 2, item.height() / 2))
    QTest.mouseClick(v, button, Qt.NoModifier, QPoint(int(p.x()), int(p.y())))
    QTest.qWait(50)

click(slot(0), Qt.LeftButton)
click(slot(1), Qt.MiddleButton)
click(slot(0), Qt.RightButton)
log = root.property("log").toVariant()
want = [f"0:{int(Qt.LeftButton.value)}:true:true", f"1:{int(Qt.MiddleButton.value)}:true:true", f"0:{int(Qt.RightButton.value)}:true:true"]
assert log == want, (log, want)
# The hourglass: hidden until it runs, then its sand and the time left.
hg = root.findChild(QQuickItem, "hourglass")
assert hg and not hg.isVisible(), "hourglass shown while stopped"
bar.setProperty("hourglassLeft", 1490)
bar.setProperty("hourglassProgress", 0.4)
QTest.qWait(50)
left = root.findChild(QQuickItem, "hourglass-left")
assert hg.isVisible() and left.property("text") == "25m", left.property("text")
if len(sys.argv) > 1:
    v.grabWindow().save(sys.argv[1])
bar.setProperty("hourglassLeft", 42)
QTest.qWait(20)
assert left.property("text") == "42s", left.property("text")
bar.setProperty("hourglassLeft", 5400)
QTest.qWait(20)
assert left.property("text") == "1h30", left.property("text")
click(hg, Qt.LeftButton)
assert root.property("log").toVariant()[-1] == "hourglass", "a click on the hourglass stops it"
# In use: the screen, a camera, the microphone; who, on hover.
pv = root.findChild(QQuickItem, "privacy")
assert pv and not pv.isVisible(), "the privacy row shows with nothing in use"
bar.setProperty("micApps", ["Discord"])
QTest.qWait(20)
assert pv.isVisible() and root.findChild(QQuickItem, "privacy-mic").isVisible(), "the mic shows while Discord listens"
assert not root.findChild(QQuickItem, "privacy-camera").isVisible() and not root.findChild(QQuickItem, "privacy-screen").isVisible()
bar.setProperty("cameraApps", ["Firefox"])
bar.setProperty("screenShared", True)
QTest.qWait(20)
pl = root.findChild(QQuickItem, "privacy-label")
assert pl.property("text") == "screen shared, notifications held · camera: Firefox · mic: Discord", pl.property("text")
assert not pl.isVisible(), "names only on hover"
c = pv.mapToScene(QPointF(pv.width() / 2, pv.height() / 2))
QTest.mouseMove(v, QPoint(int(c.x()), int(c.y())))
QTest.qWait(50)
assert pl.isVisible(), "hovering names who"
QTest.mouseMove(v, QPoint(5, 5))
bar.setProperty("micApps", [])
bar.setProperty("cameraApps", [])
bar.setProperty("screenShared", False)
QTest.qWait(20)
assert not pv.isVisible(), "gone when nothing's in use"
# A VPN switched on: a key, and its name on hover.
bar.setProperty("vpnOn", ["Office"])
QTest.qWait(20)
assert pv.isVisible() and root.findChild(QQuickItem, "privacy-vpn").isVisible(), "the key shows while a VPN is on"
assert not root.findChild(QQuickItem, "privacy-mic").isVisible()
assert pl.property("text") == "VPN: Office", pl.property("text")
bar.setProperty("vpnOn", [])
QTest.qWait(20)
assert not pv.isVisible(), "gone when the VPN is off"
# The hotspot on: a mast, and its name on hover.
bar.setProperty("hotspotOn", "Reaper-box")
QTest.qWait(20)
assert pv.isVisible() and root.findChild(QQuickItem, "privacy-hotspot").isVisible(), "the mast shows while the hotspot is on"
assert not root.findChild(QQuickItem, "privacy-vpn").isVisible()
assert pl.property("text") == "sharing your internet as Reaper-box", pl.property("text")
bar.setProperty("hotspotOn", "")
QTest.qWait(20)
assert not pv.isVisible(), "gone when the hotspot is off"
# Airplane mode: a plane, and the words on hover.
bar.setProperty("airplaneOn", True)
QTest.qWait(20)
assert pv.isVisible() and root.findChild(QQuickItem, "privacy-airplane").isVisible(), "the plane shows in airplane mode"
assert pl.property("text") == "airplane mode", pl.property("text")
bar.setProperty("airplaneOn", False)
QTest.qWait(20)
assert not pv.isVisible(), "gone when airplane mode is off"
# Quiet: the bell, with what it held or when it ends; a click ends it.
qt = root.findChild(QQuickItem, "quiet")
ql = root.findChild(QQuickItem, "quiet-label")
assert qt and not qt.isVisible(), "the bell shows while not quiet"
bar.setProperty("quiet", True)
QTest.qWait(20)
assert qt.isVisible() and not ql.isVisible(), "quiet until turned off: the bell alone"
bar.setProperty("quietUntil", "14:30")
QTest.qWait(20)
assert ql.isVisible() and ql.property("text") == "14:30", ql.property("text")
bar.setProperty("quietHeld", 3)
QTest.qWait(20)
assert ql.property("text") == "3", ql.property("text")
click(qt, Qt.LeftButton)
assert root.property("log").toVariant()[-1] == "quiet", "a click on the bell ends quiet"
bar.setProperty("quiet", False)
QTest.qWait(20)
# Focus: the same hourglass draws a lantern burning down.
img = [c for c in hg.childItems() if c.property("source") is not None][0]
assert "/hourglass-1.png" in img.property("source").toString(), img.property("source").toString()
bar.setProperty("hourglassFocus", True)
QTest.qWait(20)
assert "/focus-1.png" in img.property("source").toString(), img.property("source").toString()
bar.setProperty("hourglassFocus", False)
# The phone: hidden with none in reach, then its battery; low and not charging warns.
ph = root.findChild(QQuickItem, "phone")
assert ph and not ph.isVisible(), "phone shown with none in reach"
bar.setProperty("phoneName", "Pixel 9")
bar.setProperty("phoneBattery", 81)
bar.setProperty("phoneCharging", True)
QTest.qWait(50)
pb = root.findChild(QQuickItem, "phone-battery")
assert ph.isVisible() and pb.property("text") == "81%+", pb.property("text")
if len(sys.argv) > 3:
    v.grabWindow().save(sys.argv[3])
click(ph, Qt.LeftButton)
assert root.property("log").toVariant()[-1] == "phone", "a click on the phone opens KDE Connect"
bar.setProperty("phoneName", "")
QTest.qWait(20)
assert not ph.isVisible(), "the phone stays after it left"
# What's playing: hidden with nothing on; a click plays or pauses, a right click skips.
music = root.findChild(QQuickItem, "music")
assert music and not music.isVisible(), "music shown with nothing playing"
bar.setProperty("music", "Hymn for the Hollow \u00b7 Candle Choir")
bar.setProperty("musicPlaying", True)
QTest.qWait(50)
assert music.isVisible(), "the song isn't shown"
if len(sys.argv) > 2:
    v.grabWindow().save(sys.argv[2])
click(music, Qt.LeftButton)
click(music, Qt.RightButton)
got = root.property("log").toVariant()[-2:]
assert got == [f"music {int(Qt.LeftButton.value)}", f"music {int(Qt.RightButton.value)}"], got
bar.setProperty("tray", [])
QTest.qWait(50)
assert not tray.isVisible(), "empty tray still shown"
# Add-ons: the example moon widget loads beside the tray, takes the bar's
# font and pixel, and a click on it asks for its panel; a broken one is skipped.
ex = (pkg / "addons/example").as_uri()
broken = Path("/tmp/test-bar-broken.qml")
broken.write_text("import QtQuick\nItem { this is not qml }\n")
bar.setProperty("fontScale", 1.5)
bar.setProperty("addons", [{"name": "broken", "barUrl": broken.as_uri()}, {"name": "moon", "barUrl": ex + "/bar.qml"}])
QTest.qWait(200)
row = root.findChild(QQuickItem, "addons")
assert row and row.isVisible(), "add-on row not shown"
slots = {c.objectName(): c for c in row.childItems()}
moon = slots.get("addon-moon")
assert moon and moon.property("item") is not None, "the example add-on didn't load"
item = moon.property("item")
assert abs(item.property("pixel") - bar.property("k")) < 1e-6 and abs(item.property("fontScale") - 1.5) < 1e-6, (item.property("pixel"), item.property("fontScale"))
assert item.property("colors").toVariant()["cream"] == "#ebcfb1"
assert 0 <= item.property("lit") <= 1
assert moon.width() > 20, moon.width()
if len(sys.argv) > 4:
    v.grabWindow().save(sys.argv[4])
click(moon, Qt.LeftButton)
assert root.property("log").toVariant()[-1] == "addon moon", root.property("log").toVariant()[-1]
assert slots["addon-broken"].property("item") is None, "a broken add-on should just fail"
bar.setProperty("addons", [])
QTest.qWait(50)
assert not row.isVisible(), "empty add-on row still shown"
# A window asking for you on another workspace lights its candle; going there
# (or it being the one you're on) is just the lit candle.
bar.setProperty("activeWorkspace", 1)
bar.setProperty("occupied", [1, 2, 3])
bar.setProperty("urgent", [3])
QTest.qWait(50)
def find_item(o, name):
    for c in o.childItems():
        if c.objectName() == name:
            return c
        f = find_item(c, name)
        if f:
            return f
    return None
src = lambda i: find_item(root, "candle-%d" % i).property("source").toString()
assert src(3).endswith("candle-lit.png"), src(3)
assert src(2).endswith("candle-ember.png"), src(2)
assert src(4).endswith("candle-out.png"), src(4)
bar.setProperty("urgent", [])
QTest.qWait(50)
assert src(3).endswith("candle-ember.png"), "the call ends once you've been there"
print("bar tray, hourglass, quiet, mic, camera, screen, a VPN, the hotspot and airplane mode in use, focus, phone, music, add-ons and candles that call: ok")
