"""Use the capture panel offscreen the way a person would: arrows, a number
key, Enter, a click on a tile, the colour picker, the record tiles when wf-recorder is missing,
the stop tile while recording, and Esc. With a path, also save a picture.

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-capture.py [shot.png]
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
    width: p.width + 40; height: p.height + 40; color: "#2a2a30"
    property var log: []
    function note(s) {{ log = log.concat([s]) }}
    CapturePanel {{
        id: p
        objectName: "panel"
        x: 20; y: 20
        barDir: "{pkg / 'bar'}"; animate: false
        onChosen: id => note(id)
        onClosed: note("close")
    }}
}}
'''
h = Path("/tmp/test-capture.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.setResizeMode(QQuickView.SizeViewToRootObject)
v.show()
v.requestActivate()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
panel = root.findChild(QQuickItem, "panel")
panel.forceActiveFocus()
QTest.qWait(100)


def find(name, item=None):
    item = item or v.contentItem()
    if item.objectName() == name:
        return item
    for c in item.childItems():
        got = find(name, c)
        if got is not None:
            return got
    return None


def click(name):
    it = find(name)
    assert it is not None, name
    p = it.mapToScene(QPointF(it.width() / 2, it.height() / 2))
    QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p.x()), int(p.y())))
    QTest.qWait(30)


def key(k):
    QTest.keyClick(v, k)
    QTest.qWait(20)


key(Qt.Key_Return)                     # region
key(Qt.Key_Right); key(Qt.Key_Return)  # window
key(Qt.Key_Left); key(Qt.Key_Left)     # wraps round to the colour picker
key(Qt.Key_Return)
key(Qt.Key_5)                          # record screen
key(Qt.Key_3)                          # screen
click("capture-record-region")
if len(sys.argv) > 1:
    panel.setProperty("selected", 0)
    QTest.qWait(60)
    v.grabWindow().save(sys.argv[1])
# Without wf-recorder the record tiles say so and do nothing.
panel.setProperty("canRecord", False)
QTest.qWait(30)
key(Qt.Key_4)
assert "wf-recorder" in panel.property("hint"), panel.property("hint")
# While recording, one stop tile with the time.
panel.setProperty("canRecord", True)
panel.setProperty("recording", True)
panel.setProperty("recordSecs", 75)
QTest.qWait(30)
assert find("capture-record-region") is None
stop = find("capture-stop")
assert stop is not None
click("capture-stop")
key(Qt.Key_5)                          # the picker is last while recording too
key(Qt.Key_Escape)
got = root.property("log").toVariant()
want = ["region", "window", "colour", "record-screen", "screen", "record-region", "stop", "colour", "close"]
if got != want:
    print("got ", got)
    print("want", want)
    sys.exit(1)
print("capture panel answers: arrows, numbers, clicks, no recorder, stop, Esc")
