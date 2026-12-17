"""The power menu, offscreen: sleep stands where the computer can sleep,
hibernate only where it can hibernate, every stone is fully up once the menu
has opened however many stand, and Enter on a stone chooses it. With a path,
it saves session.png there.

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-session.py [/tmp/session.png]
"""
import sys
from pathlib import Path

from PySide6.QtCore import QMetaObject, Q_ARG, Q_RETURN_ARG, QUrl, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Rectangle {{
    width: 680; height: 260; color: "#0b0a0e"
    property string picked: ""
    Column {{
        x: 10; y: 10; spacing: 6
        SessionPanel {{ objectName: "all"; dir: "{pkg / 'session'}"; barDir: "{pkg / 'bar'}"; animate: false; canHibernate: true; focus: true
                        onChosen: id => parent.parent.picked = id }}
        SessionPanel {{ objectName: "plain"; dir: "{pkg / 'session'}"; barDir: "{pkg / 'bar'}"; animate: false; canSleep: false; scale: 0.5; transformOrigin: Item.TopLeft }}
    }}
}}
'''
h = Path("/tmp/test-session.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.show()
QTest.qWait(200)
root = v.rootObject()
full = root.findChild(object, "all")
plain = root.findChild(object, "plain")
bad = 0


def ids(panel):
    return [i["id"] for i in panel.property("items").toVariant()]


def check(cond, what):
    global bad
    print(("ok " if cond else "FAIL ") + what)
    bad |= not cond


check(ids(full) == ["lock", "sleep", "hibernate", "logout", "restart", "poweroff"], "sleep and hibernate stand where they can")
check(ids(plain) == ["lock", "logout", "restart", "poweroff"], "neither where it can't")
up = [QMetaObject.invokeMethod(full, "risen", Q_RETURN_ARG("QVariant"), Q_ARG("QVariant", i)) for i in range(6)]
check(all(abs(u - 1) < 1e-9 for u in up), "every stone is fully up once open")
full.forceActiveFocus()
QTest.keyClick(v, Qt.Key_Right)
QTest.keyClick(v, Qt.Key_Right)
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(50)
check(root.property("picked") == "hibernate", "Enter on the third stone hibernates")
if len(sys.argv) > 1:
    v.grabWindow().save(sys.argv[1])
sys.exit(1 if bad else 0)
