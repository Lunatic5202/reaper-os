"""Click through the panels the way a person would, offscreen, and check that
each answers: quick settings tiles (sound, night light, keep awake, power mode, the microphone, airplane mode, a VPN and the hotspot too), sliders, music buttons and Esc.

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-panels.py
"""
import sys
from pathlib import Path

from PySide6.QtCore import QPoint, Qt, QUrl, QSize
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView, QQuickItem
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Item {{
    width: 400; height: 460
    property var log: []
    function note(s) {{ log = log.concat([s]) }}
    QuickPanel {{
        id: p
        objectName: "panel"
        barDir: "{pkg / 'bar'}"; animate: false
        brightness: 0.5; hasPlayer: true; title: "x"; playing: true
        onWifiToggled: note("wifi")
        onWifiMore: note("wifi-more")
        onBtToggled: note("bt")
        onModeClicked: note("mode")
        onQuietToggled: note("quiet")
        onSoundsToggled: note("sounds")
        onAmbienceToggled: note("ambience")
        onNightLightClicked: note("nightlight")
        onAwakeToggled: note("awake")
        onPowerClicked: note("power")
        onMicToggled: note("mic")
        onVpnToggled: note("vpn")
        onVpnMore: note("vpn-more")
        onHotspotToggled: note("hotspot")
        onAirplaneToggled: note("airplane")
        onRotateToggled: note("rotate")
        onOskToggled: note("osk")
        power: "balanced"; hasMic: true
        onVolumeSet: v => note("vol " + v.toFixed(2))
        onBrightnessSet: v => note("light " + v.toFixed(2))
        onMuteToggled: note("mute")
        onPlayPause: note("play")
        onNext: note("next")
        onCloseRequested: note("close")
        Component.onCompleted: forceActiveFocus()
    }}
}}
'''
h = Path("/tmp/test-panels.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(400, 460))
v.show()
v.requestActivate()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
k = 2
pad, head = 6, 12
tile_y = (pad + head + 3) * k


def click(x, y, button=Qt.LeftButton):
    QTest.mouseClick(v, button, Qt.NoModifier, QPoint(int(x), int(y)))
    QTest.qWait(30)


tw, th = 68 * k, 22 * k
click(pad * k + tw / 2, tile_y + th / 2)                                  # Wi-Fi
click(pad * k + tw / 2, tile_y + th / 2, Qt.RightButton)                  # Wi-Fi, more
click(pad * k + tw + 4 * k + tw / 2, tile_y + th / 2)                     # Bluetooth
click(pad * k + tw / 2, tile_y + th + 4 * k + th / 2)                     # day or night
click(pad * k + tw + 4 * k + tw / 2, tile_y + th + 4 * k + th / 2)        # quiet
click(pad * k + tw / 2, tile_y + 2 * (th + 4 * k) + th / 2)               # sounds
click(pad * k + tw + 4 * k + tw / 2, tile_y + 2 * (th + 4 * k) + th / 2)  # ambience
click(pad * k + tw / 2, tile_y + 3 * (th + 4 * k) + th / 2)               # night light
click(pad * k + tw + 4 * k + tw / 2, tile_y + 3 * (th + 4 * k) + th / 2)  # keep awake
click(pad * k + tw / 2, tile_y + 4 * (th + 4 * k) + th / 2)               # power mode
click(pad * k + tw + 4 * k + tw / 2, tile_y + 4 * (th + 4 * k) + th / 2)  # microphone
sl_y = tile_y + (5 * 22 + 4 * 4 + 5) * k
track_x, track_w = pad * k + 11 * k, (26 * 4 - 1) * k
click(track_x + track_w * 0.5, sl_y + 6 * k)                              # volume to half
click(track_x + track_w * 0.25, sl_y + 13 * k + 6 * k)                    # brightness to a quarter
click(pad * k + 3 * k, sl_y + 6 * k)                                      # speaker: mute
art_h = pad + head + 3 + 22 * 5 + 4 * 4 + 5 + 13 * 2 + 4 + 27 + pad
media_y = (art_h - pad - 27) * k
right = (152 - pad) * k
click(right - 9 * k - 2 * k - 9 * k / 2, media_y + 3 * k + 9 * k / 2)    # play or pause
click(right - 9 * k / 2, media_y + 3 * k + 9 * k / 2)                    # next
QTest.keyClick(v, Qt.Key_Escape)
QTest.qWait(30)
got = root.property("log").toVariant()
want = ["wifi", "wifi-more", "bt", "mode", "quiet", "sounds", "ambience", "nightlight", "awake", "power", "mic", "vol 0.50", "light 0.23", "mute", "play", "next", "close"]
if got != want:
    print("got ", got)
    print("want", want)
    sys.exit(1)
panel = root.findChild(QQuickItem, "panel")


def texts(item):
    out = []
    for c in item.childItems():
        t = c.property("text")
        if isinstance(t, str):
            out.append(t)
        out += texts(c)
    return out


panel.setProperty("btOn", True)
panel.setProperty("btName", "Bone Buds")
panel.setProperty("btBattery", 80)
QTest.qWait(20)
if "80% · Bone Buds" not in texts(panel):
    print("the Bluetooth tile doesn't show the earbuds' battery first:", [t for t in texts(panel) if "Bone" in t])
    sys.exit(1)
panel.setProperty("btBattery", -1)
QTest.qWait(20)
if "Bone Buds" not in texts(panel):
    print("without a battery the tile shows just the name")
    sys.exit(1)
# A VPN and the hotspot: a sixth row, there only when there's something to switch.
h0 = panel.height()
if root.findChild(QQuickItem, "tile-vpn").isVisible() or root.findChild(QQuickItem, "tile-hotspot").isVisible():
    print("no VPN or hotspot tile without a VPN or a Wi-Fi adapter")
    sys.exit(1)
panel.setProperty("vpns", ["Office", "Home"])
panel.setProperty("hotspotCan", True)
QTest.qWait(200)
if panel.height() != h0 + (22 + 4) * k:
    print("the panel grows a row for them:", h0, panel.height())
    sys.exit(1)
if "off · 2 saved" not in texts(panel) or "Hotspot" not in texts(panel):
    print("the VPN and hotspot tiles:", texts(panel))
    sys.exit(1)
root.setProperty("log", [])
click(pad * k + tw / 2, tile_y + 5 * (th + 4 * k) + th / 2)               # VPN
click(pad * k + tw / 2, tile_y + 5 * (th + 4 * k) + th / 2, Qt.RightButton)
click(pad * k + tw + 4 * k + tw / 2, tile_y + 5 * (th + 4 * k) + th / 2)  # hotspot
if root.property("log").toVariant() != ["vpn", "vpn-more", "hotspot"]:
    print("the VPN and hotspot tiles answer:", root.property("log").toVariant())
    sys.exit(1)
panel.setProperty("vpnOn", ["Office"])
panel.setProperty("hotspotOn", True)
panel.setProperty("hotspotName", "Reaper-box")
QTest.qWait(20)
if "Office" not in texts(panel) or "Reaper-box" not in texts(panel):
    print("a VPN that's on and the hotspot show their names:", texts(panel))
    sys.exit(1)
# Airplane mode: its tile comes first in the row, and the hotspot moves down one.
panel.setProperty("airplaneCan", True)
QTest.qWait(200)
if panel.height() != h0 + 2 * (22 + 4) * k:
    print("airplane mode takes a tile and the hotspot a row more:", h0, panel.height())
    sys.exit(1)
root.setProperty("log", [])
click(pad * k + tw / 2, tile_y + 5 * (th + 4 * k) + th / 2)               # airplane
click(pad * k + tw / 2, tile_y + 6 * (th + 4 * k) + th / 2)               # hotspot, a row down
if root.property("log").toVariant() != ["airplane", "hotspot"]:
    print("the airplane tile answers:", root.property("log").toVariant())
    sys.exit(1)
panel.setProperty("airplaneOn", True)
QTest.qWait(20)
if "radios off" not in texts(panel):
    print("airplane mode on says so:", texts(panel))
    sys.exit(1)
# A 2-in-1: the rotation lock takes the hotspot's row-mate place.
panel.setProperty("rotateCan", True)
QTest.qWait(200)
if panel.height() != h0 + 2 * (22 + 4) * k or "turns with you" not in texts(panel):
    print("the rotation lock fills the row beside the hotspot:", h0, panel.height(), texts(panel))
    sys.exit(1)
root.setProperty("log", [])
click(pad * k + tw + 4 * k + tw / 2, tile_y + 6 * (th + 4 * k) + th / 2)  # rotation lock
if root.property("log").toVariant() != ["rotate"]:
    print("the rotation lock tile answers:", root.property("log").toVariant())
    sys.exit(1)
panel.setProperty("rotateLocked", True)
QTest.qWait(20)
if "held as it is" not in texts(panel):
    print("the rotation lock on says so:", texts(panel))
    sys.exit(1)
# A touchscreen: keys on the screen take a tile in the next row.
panel.setProperty("oskCan", True)
QTest.qWait(200)
if panel.height() != h0 + 3 * (22 + 4) * k or "Keys on screen" not in texts(panel):
    print("keys on screen take a new row:", h0, panel.height(), texts(panel))
    sys.exit(1)
root.setProperty("log", [])
click(pad * k + tw / 2, tile_y + 7 * (th + 4 * k) + th / 2)               # keys on screen
if root.property("log").toVariant() != ["osk"]:
    print("the keys on screen tile answers:", root.property("log").toVariant())
    sys.exit(1)
print("panels answer:", len(want) + 6, "actions; the earbuds' battery shows; airplane mode, a VPN, the hotspot, the rotation lock and keys on screen get tiles")
