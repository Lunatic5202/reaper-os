"""Walk the first-boot welcome and the key sheet the way a person would,
offscreen: keys forward and back, picking day or night and sound, skipping,
a click on the way on, and Esc on the key sheet.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-welcome.py
"""
import sys
from pathlib import Path

from PySide6.QtCore import QObject, QPoint, QSize, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Item {{
    width: 700; height: 600
    property var log: []
    function note(s) {{ log = log.concat([s]) }}
    WelcomePanel {{
        id: w
        objectName: "welcome"
        share: "{pkg}"; animate: false
        onModeChosen: id => note("mode " + id)
        onSoundChosen: (ui, amb) => note("sound " + ui + " " + amb)
        onFinished: note("done")
        Component.onCompleted: forceActiveFocus()
    }}
    KeysPanel {{
        id: k
        objectName: "keys"
        y: 300
        onClosed: note("keys closed")
    }}
}}
'''
h = Path("/tmp/test-welcome.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(700, 600))
v.show()
v.requestActivate()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
w = root.findChild(QObject, "welcome")
keys = root.findChild(QObject, "keys")
fails = []


def want(cond, what):
    if not cond:
        fails.append(what)


def log():
    v_ = root.property("log")
    return v_.toVariant() if hasattr(v_, "toVariant") else list(v_)


def key(k):
    QTest.keyClick(v, k)
    QTest.qWait(20)


want(w.property("page") == 0, "starts on the first page")
key(Qt.Key_Right)
want(w.property("page") == 1, "Right goes on")
key(Qt.Key_Down)
want(log()[-1:] == ["mode day"], "Down picks day: %s" % log())
key(Qt.Key_Down)
want(log()[-1:] == ["mode night"], "Down again picks night")
key(Qt.Key_Left)
want(w.property("page") == 0, "Left goes back")
key(Qt.Key_Return); key(Qt.Key_Return); key(Qt.Key_Return)
want(w.property("page") == 3, "Enter goes on to sound")
key(Qt.Key_Down)
want(log()[-1:] == ["sound true false"], "Down picks quiet clicks: %s" % log()[-1:])
key(Qt.Key_Down)
want(log()[-1:] == ["sound true true"], "and then the ambience")
# A click on the last page's "begin" finishes it.
go = root.findChild(QObject, "welcomeNext")
from PySide6.QtCore import QPointF
p = go.mapToScene(QPointF(go.property("width") / 2, go.property("height") / 2))
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p.x()), int(p.y())))
QTest.qWait(30)
want(log()[-1:] == ["done"], "a click on begin finishes it")
# Esc skips from the start.
w.setProperty("page", 0)
w.forceActiveFocus()
key(Qt.Key_Escape)
want(log()[-1:] == ["done"] and log().count("done") == 2, "Esc skips")
keys.forceActiveFocus()
key(Qt.Key_Escape)
want(log()[-1:] == ["keys closed"], "Esc closes the key sheet")

if fails:
    print("\n".join(fails))
    sys.exit(1)
print("welcome answers: forward, back, day or night, sound, click, skip; key sheet closes")
