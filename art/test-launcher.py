"""Type into the launcher offscreen: apps by name, a sum, the hourglass timer
in minutes, seconds and hours, and ">" actions. With a path, save a picture
of the timer row.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-launcher.py [shot.png]
"""
import sys
from pathlib import Path

from PySide6.QtCore import QSize, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickItem, QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Rectangle {{
    width: 500; height: 360; color: "#0b0a0d"
    property var log: []
    LauncherPanel {{
        id: p
        objectName: "panel"
        x: 50; y: 20
        animate: false
        barDir: "{pkg / 'bar'}"
        apps: [{{ name: "Firefox", generic: "Web Browser", keywords: [], icon: "" }},
               {{ name: "Foot", generic: "Terminal", keywords: ["shell"], icon: "" }}]
        actions: [{{ id: "lock", name: "Lock", hint: "", keywords: ["screen"] }},
                  {{ id: "hourglass", name: "Hourglass", hint: "type timer 25", keywords: ["timer"] }}]
        onTimer: (s, f) => log = log.concat([(f ? "focus " : "timer ") + s])
        onCopy: t => log = log.concat(["copy " + t])
        onAct: id => log = log.concat(["act " + id])
        onFind: w => log = log.concat(["find " + w])
        onOpenFile: f => log = log.concat(["open " + f])
        Component.onCompleted: reset()
    }}
}}
'''
h = Path("/tmp/test-launcher.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(500, 360))
v.show()
v.requestActivate()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
p = root.findChild(QQuickItem, "panel")
fails = []


def rows(q):
    p.setProperty("query", q)
    QTest.qWait(10)
    return p.property("rows").toVariant()


def want(cond, what):
    if not cond:
        fails.append(what)


r = rows("fi")
want(r and r[0]["name"] == "Firefox", f"apps by name: {r}")
r = rows("2+3*4")
want(r == [{"kind": "sum", "name": "= 14", "value": "14"}], f"a sum: {r}")
for q, secs in [("timer 25", 1500), ("timer 90s", 90), ("Timer 1.5h", 5400), ("hourglass 10 min", 600), ("timer 45 seconds", 45)]:
    r = rows(q)
    want(len(r) == 1 and r[0]["kind"] == "timer" and r[0]["value"] == secs, f"{q}: {r}")
r = rows("timer 25")
want(r[0]["hint"] == "25 minutes", f"the hint says how long: {r}")
for q in ("timer 0", "timer 25 years", "timer", "timer 99h"):
    r = rows(q)
    want(not r or r[0]["kind"] != "timer", f"not a timer: {q}: {r}")
rows("timer 25")
if len(sys.argv) > 1:
    QTest.qWait(50)
    v.grabWindow().save(sys.argv[1])
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(root.property("log").toVariant()[-1:] == ["timer 1500"], f"Enter turns the hourglass: {root.property('log').toVariant()}")
for q, secs in [("focus", 1500), ("Focus 50", 3000), ("focus 1h", 3600)]:
    r = rows(q)
    want(len(r) == 1 and r[0]["kind"] == "timer" and r[0]["value"] == secs and r[0]["focus"] and r[0]["name"] == "Focus", f"{q}: {r}")
want(rows("focus 25")[0]["hint"] == "25 minutes, notifications wait", f"focus hint: {rows('focus 25')}")
want(not rows("timer 25")[0]["focus"], "a plain timer isn't for focus")
rows("focus 50")
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(root.property("log").toVariant()[-1:] == ["focus 3000"], f"Enter turns it for focus: {root.property('log').toVariant()}")
r = rows("> hour")
want(r and r[0]["id"] == "hourglass", f"the hourglass action: {r}")
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(p.property("query") == "timer ", f"picking it starts a timer for you to finish: {p.property('query')!r}")
rows("/thesis")
want(root.property("log").toVariant()[-1:] == ["find thesis"], f"/ looks for files: {root.property('log').toVariant()}")
p.setProperty("files", ["/home/ash/Documents/thesis-draft.odt", "/home/ash/thesis.md", "/home/ash/Documents/notes/Thesis plan.md"])
r = rows("/thesis")
want([x["name"] for x in r] == ["thesis-draft.odt", "thesis.md", "Thesis plan.md"] and r[0]["kind"] == "file", f"files found: {r}")
want([x["hint"] for x in r] == ["~/Documents", "~", "~/Documents/notes"], f"where they are: {[x['hint'] for x in r]}")
if len(sys.argv) > 2:
    QTest.qWait(50)
    v.grabWindow().save(sys.argv[2])
QTest.keyClick(v, Qt.Key_Down)
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(root.property("log").toVariant()[-1:] == ["open /home/ash/thesis.md"], f"Enter opens the file: {root.property('log').toVariant()}")
if fails:
    print("\n".join(fails))
    sys.exit(1)
print("launcher: apps, a sum, the hourglass in minutes, seconds and hours, focus, actions, files")
