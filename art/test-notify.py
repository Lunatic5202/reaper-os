"""A notification card, offscreen: "hush" shows only while you hover a card
whose app can be hushed, and pressing it hushes the app and sends the card
away. With a path, it saves notify-hush.png there.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-notify.py [/tmp/notify-hush.png]
"""
import sys
from pathlib import Path

from PySide6.QtCore import QObject, QPoint, QPointF, QSize, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Rectangle {{
    width: 400; height: 260; color: "#0b0a0e"
    property var log: []
    Column {{
        x: 20; y: 20; spacing: 10
        NotificationCard {{
            objectName: "card"
            width: 360
            portraitDir: "{pkg / 'notify'}"
            animate: false
            appName: "Discord"
            summary: "mara: are you on tonight?"
            body: "the raid starts at nine"
            timeout: 0
            canHush: true
            onHushed: log = log.concat(["hushed"])
            onDismissed: log = log.concat(["dismissed"])
        }}
        NotificationCard {{
            objectName: "plain"
            width: 360
            portraitDir: "{pkg / 'notify'}"
            animate: false
            appName: "Reaper OS"
            summary: "Updates are ready"
            timeout: 0
            canHush: false
        }}
    }}
}}
'''
h = Path("/tmp/test-notify.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(400, 260))
v.show()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
fails = []


def want(ok, what):
    if not ok:
        fails.append(what)


def hush_of(name):
    card = root.findChild(QObject, name)
    return card, next((c for c in card.childItems() if c.objectName() == "hush"), None)


def hover(item):
    p = item.mapToScene(QPointF(item.width() / 2, item.height() / 2))
    QTest.mouseMove(v, QPoint(int(p.x()), int(p.y())))
    QTest.qWait(40)


card, link = hush_of("card")
plain, plink = hush_of("plain")
want(link is not None and not link.isVisible(), "no hush until you hover")
hover(card)
want(link.isVisible(), "hush shows while you hover")
want(link.x() + link.width() <= card.width(), "it stays inside the card")
if len(sys.argv) > 1:
    v.grabWindow().save(sys.argv[1])
hover(plain)
want(not plink.isVisible(), "Reaper OS's own can't be hushed")
hover(card)
p = link.mapToScene(QPointF(link.width() / 2, link.height() / 2))
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p.x()), int(p.y())))
QTest.qWait(80)
log = root.property("log")
log = log.toVariant() if hasattr(log, "toVariant") else list(log)
want(log[:1] == ["hushed"] and "dismissed" in log and log.count("dismissed") == 1, f"hushed, then the card goes once: {log}")
for f in fails:
    print("FAIL", f)
if fails:
    sys.exit(1)
print("notifications: hush shows on hover, hushes the app and sends the card away")
