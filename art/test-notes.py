"""Use the notes page offscreen the way a person would: type lines, keep a
dash going with Enter, end the list with Enter on an empty dash, tick and
untick a task with Ctrl+Enter, stamp the date with Ctrl+D, and close with
Esc. With a path, also save a picture.

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-notes.py [shot.png]
"""
import sys
from pathlib import Path

from PySide6.QtCore import Qt, QUrl, QSize
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView, QQuickItem
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Rectangle {{
    width: 640; height: 420; color: "#2a2a30"
    property var log: []
    property int edits: 0
    function note(s) {{ log = log.concat([s]) }}
    NotesPanel {{
        id: p
        objectName: "panel"
        x: 20; y: 20
        animate: false
        where: "Documents/reaper-notes.md"
        onEdited: edits++
        onClosed: t => note(t)
    }}
}}
'''
h = Path("/tmp/test-notes.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(640, 420))
v.show()
v.requestActivate()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
panel = root.findChild(QQuickItem, "panel")
QTest.qWait(50)
if len(sys.argv) > 1:
    v.grabWindow().save(sys.argv[1].replace(".png", "-empty.png"))
panel.setProperty("text", "Groceries\n")
QTest.qWait(20)
from PySide6.QtCore import QMetaObject
QMetaObject.invokeMethod(panel, "ready")
QTest.qWait(30)


def typed(s):
    for ch in s:
        if ch == "\n":
            QTest.keyClick(v, Qt.Key_Return)
        else:
            QTest.keyClick(v, ch)
    QTest.qWait(10)


def key(k, mod=Qt.NoModifier):
    QTest.keyClick(v, k, mod)
    QTest.qWait(15)


def text():
    return panel.property("text")


typed("- bread\nmilk\n")                       # the dash carries on
assert text() == "Groceries\n- bread\n- milk\n- ", repr(text())
key(Qt.Key_Return)                             # Enter on an empty dash ends the list
assert text() == "Groceries\n- bread\n- milk\n\n", repr(text())
typed("call the vet")
key(Qt.Key_Return, Qt.ControlModifier)         # a task
assert text().endswith("\n- [ ] call the vet"), repr(text())
key(Qt.Key_Return)                             # a new empty box follows
typed("post the form")
assert text().endswith("- [ ] call the vet\n- [ ] post the form"), repr(text())
key(Qt.Key_Return, Qt.ControlModifier)         # ticked
assert text().endswith("- [x] post the form"), repr(text())
count = panel.findChild(QQuickItem, "notes-count")
key(Qt.Key_Return, Qt.ControlModifier)         # and back
assert text().endswith("- [ ] post the form"), repr(text())
key(Qt.Key_Return, Qt.ControlModifier)
key(Qt.Key_Up)
key(Qt.Key_Return, Qt.ControlModifier)         # the line above, ticked too
assert "- [x] call the vet\n- [x] post the form" in text(), repr(text())
key(Qt.Key_Down); key(Qt.Key_End)
key(Qt.Key_Return, Qt.ShiftModifier)           # Shift+Enter: a plain new line
key(Qt.Key_D, Qt.ControlModifier)              # the date
last = text().split("\n")[-1]
assert any(ch.isdigit() for ch in last) and ":" in last, repr(last)
if len(sys.argv) > 1:
    QTest.qWait(60)
    v.grabWindow().save(sys.argv[1])
key(Qt.Key_Escape)
got = root.property("log").toVariant()
assert len(got) == 1 and got[0] == text(), got
assert root.property("edits") > 10
print("notes: dashes carry on, a list ends, tasks tick and untick, the date, Esc keeps the page")
