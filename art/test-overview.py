"""Use the window overview offscreen the way a person would: arrows and Tab
across windows, Up and Down across workspaces, Enter, Delete, a number key,
a click on a window and on an empty workspace, and Esc. With a path, also
save a picture.

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-overview.py [shot.png]
"""
import json
import sys
from pathlib import Path

from PySide6.QtCore import QPoint, QPointF, Qt, QUrl, QSize
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView, QQuickItem
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
wins = [
    {"title": "Reaper OS - Mozilla Firefox", "cls": "firefox", "ws": 1, "x": 0.0, "y": 0.0, "w": 0.6, "h": 1.0, "focused": False},
    {"title": "~/reaper-os", "cls": "foot", "ws": 1, "x": 0.6, "y": 0.0, "w": 0.4, "h": 0.5, "focused": True},
    {"title": "nvim shell.qml", "cls": "foot", "ws": 1, "x": 0.6, "y": 0.5, "w": 0.4, "h": 0.5, "focused": False},
    {"title": "Hymn for the Hollow", "cls": "mpv", "ws": 3, "x": 0.1, "y": 0.1, "w": 0.8, "h": 0.8, "focused": False},
    {"title": "Steam", "cls": "steam", "ws": 4, "x": -1, "y": -1, "w": -1, "h": -1, "focused": False},
    {"title": "Friends List", "cls": "steam", "ws": 4, "x": -1, "y": -1, "w": -1, "h": -1, "focused": False},
]
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Rectangle {{
    width: 1300; height: 300; color: "#2a2a30"
    property var log: []
    function note(s) {{ log = log.concat([s]) }}
    OverviewPanel {{
        id: p
        objectName: "panel"
        x: 10; y: 10
        animate: false
        windows: {json.dumps(wins)}
        activeWorkspace: 1
        availableWidth: 1280
        onWindowChosen: i => note("go " + i)
        onWindowClosed: i => note("close " + i)
        onWorkspaceChosen: id => note("ws " + id)
        onClosed: note("esc")
        Component.onCompleted: {{ startAtFocused(); forceActiveFocus() }}
    }}
}}
'''
h = Path("/tmp/test-overview.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(1300, 300))
v.show()
v.requestActivate()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
panel = root.findChild(QQuickItem, "panel")
QTest.qWait(150)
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


def click(name, fx=0.5, fy=0.5, button=Qt.LeftButton):
    it = find(name)
    assert it is not None, name
    p = it.mapToScene(QPointF(it.width() * fx, it.height() * fy))
    QTest.mouseClick(v, button, Qt.NoModifier, QPoint(int(p.x()), int(p.y())))
    QTest.qWait(30)


def key(k):
    QTest.keyClick(v, k)
    QTest.qWait(20)


assert panel.property("current") == 1, panel.property("current")   # starts on the focused one
key(Qt.Key_Return)                      # go 1
key(Qt.Key_Right); key(Qt.Key_Return)   # go 2
key(Qt.Key_Down); key(Qt.Key_Return)    # go 3 (workspace 3's window)
key(Qt.Key_Down); key(Qt.Key_Delete)    # close 4 (first on workspace 4)
key(Qt.Key_Up); key(Qt.Key_Up)          # back to workspace 1's first
assert panel.property("current") == 0, panel.property("current")
key(Qt.Key_Left); key(Qt.Key_Return)    # wraps to the last: go 5
key(Qt.Key_2)                           # ws 2
click("window-3")                       # go 3
click("window-0", button=Qt.MiddleButton)  # close 0
click("workspace-5", 0.5, 0.3)          # ws 5
key(Qt.Key_Escape)
got = root.property("log").toVariant()
want = ["go 1", "go 2", "go 3", "close 4", "go 5", "ws 2", "go 3", "close 0", "ws 5", "esc"]
if got != want:
    print("got ", got)
    print("want", want)
    sys.exit(1)
print("overview answers: arrows, workspaces, enter, delete, numbers, clicks, Esc")
