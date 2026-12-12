"""Try the lock screen the way a person would, offscreen: type, rub out,
press Enter, get it wrong, get it right. Checks the dots, the reaper's mood
and what gets submitted, and can save a picture of the lock.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-lock.py [shot.png] [phase]
"""
import json
import sys
from pathlib import Path

from PySide6.QtCore import Qt, QUrl, QSize
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
shot = sys.argv[1] if len(sys.argv) > 1 else None
phase = sys.argv[2] if len(sys.argv) > 2 else "night"
W, H = (1920, 1080) if shot else (960, 540)


def meta(d):
    p = pkg / d / "scene.json"
    return json.loads(p.read_text()) if p.exists() else None


qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Item {{
    width: {W}; height: {H}
    property var log: []
    LockView {{
        id: lv
        objectName: "lock"
        anchors.fill: parent
        share: "{pkg}"
        phase: "{phase}"
        reduced: true
        now: new Date(2026, 11, 12, 23, 47)
        onSubmitted: p => parent.log = parent.log.concat(["submit " + p])
    }}
}}
'''
h = Path("/tmp/test-lock.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(W, H))
from PySide6.QtCore import QObject
lv = v.rootObject().findChild(QObject, "lock")
for name, d in (("nightMeta", "scene"), ("dayMeta", "scene-day"), ("duskMeta", "scene-dusk"), ("dawnMeta", "scene-dawn")):
    lv.setProperty(name, meta(d))
lv.setProperty("sprites", json.loads((pkg / "companion/reaper.json").read_text()))
v.show()
v.requestActivate()
QTest.qWaitForWindowExposed(v)
lv.forceActiveFocus()
QTest.qWait(200)

problems = []


def keys(text):
    for ch in text:
        QTest.keyClick(v, ch)


def expect(what, got, want):
    if got != want:
        problems.append(f"{what}: got {got!r}, want {want!r}")


expect("asleep at first", lv.property("mood"), "sleeping")
if shot:
    QTest.qWait(1200)
    v.grabWindow().save(shot)
    print(shot)
keys("abc")
expect("typed", lv.property("typed"), "abc")
expect("stirs as you type", lv.property("mood"), "curious")
QTest.keyClick(v, Qt.Key_Backspace)
expect("rubbed out", lv.property("typed"), "ab")
if shot:
    QTest.qWait(300)
    v.grabWindow().save(shot.replace(".png", "-typing.png"))
QTest.keyClick(v, Qt.Key_Return)
log = v.rootObject().property("log")
log = log.toVariant() if hasattr(log, "toVariant") else log
expect("submitted", list(log), ["submit ab"])
lv.setProperty("auth", "checking")
expect("works while checking", lv.property("mood"), "working")
keys("zz")
expect("no typing while checking", lv.property("typed"), "ab")
lv.setProperty("auth", "failed")
expect("cleared after a wrong password", lv.property("typed"), "")
expect("worried", lv.property("mood"), "concerned")
lv.setProperty("auth", "idle")
QTest.keyClick(v, Qt.Key_Return)
expect("Enter on nothing sends nothing", len(list(v.rootObject().property("log").toVariant())), 1)
keys("x")
QTest.keyClick(v, Qt.Key_Escape)
expect("Esc clears", lv.property("typed"), "")
lv.setProperty("auth", "accepted")
expect("wakes glad", lv.property("mood"), "excited")

if problems:
    print("\n".join(problems))
    sys.exit(1)
print("lock answers: typing, rubbing out, Enter, wrong, right")
