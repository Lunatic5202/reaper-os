"""Click through the dashboard offscreen the way a person would: the calendar's
arrows and month name, the music buttons and the seek line, a notification,
"clear" and Esc, and check that each answers. With a path, also save a
picture of it.

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-dashboard.py [shot.png]
"""
import sys
from pathlib import Path

from PySide6.QtCore import QPoint, QPointF, Qt, QUrl, QSize
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView, QQuickItem
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Rectangle {{
    width: 640; height: 372; color: "#2a2a30"
    property var log: []
    function note(s) {{ log = log.concat([s]) }}
    DashboardPanel {{
        id: p
        objectName: "panel"
        x: 20; y: 20
        share: "{pkg}"; animate: false
        now: new Date(2026, 11, 13, 13, 45)
        who: "lunatic"
        hasPlayer: true; title: "Hymn for the Hollow"; artist: "Candle Choir"; playing: true
        art: "{(pkg / 'wallpaper.png').as_uri()}"
        position: 74; length: 212; uptime: 11520
        cpu: 0.34; mem: 0.27; memText: "4.1/15G"; disk: 0.61; diskText: "289/476G"; temp: 88
        notes: [
            {{ app: "Reaper OS", summary: "A new Reaper OS is out", body: "", urgency: 1, at: new Date(2026, 11, 13, 13, 40) }},
            {{ app: "Firefox", summary: "Download finished", body: "", urgency: 0, at: new Date(2026, 11, 13, 12, 2) }},
            {{ app: "Battery", summary: "Battery at 8%", body: "", urgency: 2, at: new Date(2026, 11, 13, 11, 15) }}
        ]
        onPrevious: note("prev")
        onPlayPause: note("play")
        onNext: note("next")
        onSeek: s => note("seek " + Math.round(s))
        onNoteCleared: i => note("note " + i)
        onAllCleared: note("clear")
        onCloseRequested: note("close")
        Component.onCompleted: forceActiveFocus()
    }}
}}
'''
h = Path("/tmp/test-dashboard.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(640, 372))
v.show()
v.requestActivate()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
panel = root.findChild(QQuickItem, "panel")
QTest.qWait(200)
if len(sys.argv) > 1:
    v.grabWindow().save(sys.argv[1])


def find(name, item=None):
    item = item or v.contentItem()
    if item.objectName() == name:
        return item
    for c in item.childItems():
        got = find(name, c)
        if got is not None:
            return got
    return None


def at(name, fx=0.5, fy=0.5):
    it = find(name)
    assert it is not None, name
    p = it.mapToScene(QPointF(it.width() * fx, it.height() * fy))
    return QPoint(int(p.x()), int(p.y()))


def click(name, fx=0.5, fy=0.5):
    QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, at(name, fx, fy))
    QTest.qWait(30)


def month():
    return panel.property("month")


click("prevMonth")
click("prevMonth")
assert month() == -2, month()
click("nextMonth")
assert month() == -1, month()
click("monthName")
assert month() == 0, month()
click("music-playPause")
click("music-next")
click("seek", 0.5)
it = find("notes")
p = it.mapToScene(QPointF(it.width() * 0.4, (11 + 12 + 6) * 2))
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p.x()), int(p.y())))
QTest.qWait(30)
click("clearAll")
QTest.keyClick(v, Qt.Key_Right)
assert month() == 1, month()
QTest.keyClick(v, Qt.Key_Home)
assert month() == 0, month()
QTest.keyClick(v, Qt.Key_Escape)
QTest.qWait(30)
got = root.property("log").toVariant()
want = ["play", "next", "seek 106", "note 1", "clear", "close"]
if got != want:
    print("got ", got)
    print("want", want)
    sys.exit(1)
print("dashboard answers: calendar, music, seek, notices, clear, keys")
