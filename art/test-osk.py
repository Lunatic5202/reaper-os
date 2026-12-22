"""Keys on the screen (OskPanel.qml) offscreen: what each key hands to wtype,
shift once and twice, ctrl for the next key, the digits page, del held down,
and hide. With a path, also save a picture of both pages.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-osk.py [osk.png]
"""
import sys
from pathlib import Path

from PySide6.QtCore import QPointF, QPoint, QSize, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickItem, QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Rectangle {{
    width: 1280; height: 420; color: "#2a2a30"
    property var log: []
    OskPanel {{
        id: k
        objectName: "osk"
        y: parent.height - height
        width: parent.width; height: implicitHeight
        animate: false
        onSend: args => log = log.concat([args.join(" ")])
        onHide: log = log.concat(["hide"])
    }}
}}
'''
h = Path("/tmp/test-osk.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for err in v.errors():
        print(err.toString())
    sys.exit(1)
v.resize(QSize(1280, 420))
v.show()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
osk = root.findChild(QQuickItem, "osk")
QTest.qWait(100)
fails = []


def want(cond, what):
    if not cond:
        fails.append(what)
        print("FAIL:", what)


def find(name, item=osk):
    if item.objectName() == name and item.isVisible():
        return item
    for ch in item.childItems():
        got = find(name, ch)
        if got is not None:
            return got
    return None


def tap(what, hold=0):
    it = find("key-" + what)
    if it is None:
        want(False, "no key " + what)
        return
    p = it.mapToScene(QPointF(it.width() / 2, it.height() / 2))
    pt = QPoint(int(p.x()), int(p.y()))
    if hold:
        QTest.mousePress(v, Qt.LeftButton, Qt.NoModifier, pt)
        QTest.qWait(hold)
        QTest.mouseRelease(v, Qt.LeftButton, Qt.NoModifier, pt)
    else:
        QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, pt)
    QTest.qWait(20)


def log():
    x = root.property("log")
    return x.toVariant() if hasattr(x, "toVariant") else list(x)


def last(n=1):
    return log()[-n:]


want(osk.height() > 0 and osk.height() < 260, "a keyboard along the bottom, not the whole screen: " + str(osk.height()))
tap("h")
tap("i")
want(last(2) == ["-- h", "-- i"], "letters type as text: " + str(last(2)))
tap("shift")
tap("r")
tap("i")
want(last(2) == ["-- R", "-- i"], "shift once: one capital: " + str(last(2)))
tap("shift")
tap("shift")
want(osk.property("shift") == 2, "shift twice: caps lock")
if len(sys.argv) > 1:
    QTest.qWait(50)
    v.grabWindow().save(sys.argv[1])
tap("p")
tap("p")
want(last(2) == ["-- P", "-- P"], "caps lock stays on: " + str(last(2)))
tap("shift")
want(osk.property("shift") == 0, "a third press: off")
tap("ctrl")
tap("c")
want(last() == ["-M ctrl -k c -m ctrl"], "ctrl then c: Ctrl+C: " + str(last()))
tap("c")
want(last() == ["-- c"], "ctrl is for one key only")
tap("space")
tap("enter")
tap("left")
want(last(3) == ["-k space", "-k Return", "-k Left"], "named keys: " + str(last(3)))
tap("del", hold=900)
dels = [x for x in log() if x == "-k BackSpace"]
want(len(dels) >= 4, "del held down repeats: " + str(len(dels)))
tap("page")
tap("7")
tap("@")
tap("tab")
tap("up")
want(last(4) == ["-- 7", "-- @", "-k Tab", "-k Up"], "the digits page: " + str(last(4)))
tap("shift") if find("key-shift") else None
want(find("key-shift") is None and find("key-esc") is not None, "the digits page has esc where shift was")
if len(sys.argv) > 1:
    v.grabWindow().save(sys.argv[1].replace(".png", "-123.png"))
tap("page")
want(find("key-q") is not None, "abc goes back to the letters")
tap("hide")
want(last() == ["hide"], "hide puts it away")

if fails:
    sys.exit(1)
print("keys on screen: letters, shift once and caps, ctrl for one key, named keys, del held, digits page, hide")
