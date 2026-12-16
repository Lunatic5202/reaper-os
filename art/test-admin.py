"""Use the admin password prompt offscreen: type a password and press Enter
(it goes out and the box empties), a wrong one says so, Esc refuses, the
buttons do the same, and while Polkit checks nothing can be typed. With a
path, also save a picture.

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-admin.py [shot.png]
"""
import sys
from pathlib import Path

from PySide6.QtCore import Qt, QUrl, QSize, QPointF, QPoint
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView, QQuickItem
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Rectangle {{
    width: 640; height: 360; color: "#2a2a30"
    property var log: []
    function say(s) {{ log = log.concat([s]) }}
    AdminPanel {{
        id: p
        objectName: "panel"
        x: 40; y: 40
        animate: false
        message: "Authentication is required to change how full the battery charges"
        who: "Lunatic"
        prompt: "Password: "
        onSubmitted: t => say("submit " + t)
        onCancelled: say("cancel")
        Component.onCompleted: reset()
    }}
}}
'''
h = Path("/tmp/test-admin.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(640, 360))
v.show()
v.requestActivate()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
panel = root.findChild(QQuickItem, "panel")
box = root.findChild(QQuickItem, "admin-input")
QTest.qWait(50)
bad = []


def want(ok, what):
    if not ok:
        bad.append(what)


def log():
    return list(root.property("log").toVariant() if hasattr(root.property("log"), "toVariant") else root.property("log"))


def typed(s):
    for ch in s:
        QTest.keyClick(v, ch)
    QTest.qWait(10)


def click(name):
    it = root.findChild(QQuickItem, name)
    c = it.mapToScene(QPointF(it.width() / 2, it.height() / 2))
    QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(c.x()), int(c.y())))
    QTest.qWait(30)


want(root.findChild(QQuickItem, "admin-who").property("text") == "Allow it with Lunatic's password.", "says whose password")
typed("hunter2")
want(box.property("text") == "hunter2" and box.property("displayText") == "*******", "the password shows as stars: " + box.property("displayText"))
if len(sys.argv) > 1:
    v.grabWindow().save(sys.argv[1])
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(log() == ["submit hunter2"], "Enter hands it over: " + str(log()))
want(box.property("text") == "", "and the box empties at once")
panel.setProperty("failed", True)
QTest.qWait(20)
want(root.findChild(QQuickItem, "admin-note").property("text") == "That wasn't it. Try again.", "a wrong password says so")
panel.setProperty("waiting", True)
QTest.qWait(20)
typed("x")
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(box.property("text") == "" and log() == ["submit hunter2"], "nothing goes while Polkit checks")
panel.setProperty("waiting", False)
panel.setProperty("failed", False)
QTest.qWait(20)
typed("abc")
click("admin-allow")
want(log()[-1] == "submit abc", "Allow hands it over too: " + str(log()))
typed("zz")
QTest.keyClick(v, Qt.Key_Escape)
QTest.qWait(20)
want(log()[-1] == "cancel" and box.property("text") == "", "Esc refuses and clears the box")
click("admin-refuse")
want(log()[-1] == "cancel", "so does Refuse")
panel.setProperty("echo", True)
panel.setProperty("prompt", "Verification code: ")
QTest.qWait(20)
typed("123")
want(box.property("displayText") == "123", "a prompt that wants to show what you type shows it")
if bad:
    print("\n".join(bad))
    sys.exit(1)
print("admin prompt: hand over, wrong password, waiting, allow, refuse, shown codes: ok")
