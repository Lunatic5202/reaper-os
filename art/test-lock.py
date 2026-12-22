"""Try the lock screen the way a person would, offscreen: type, rub out,
press Enter, get it wrong, get it right. Checks the dots, the reaper's mood
and what gets submitted, and can save a picture of the lock.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-lock.py [shot.png] [phase]

With a shot it also saves a picture of each unlock cut-in, part way through,
next to it (shot-cutin-slash.png and so on).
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
        onSkipped: parent.log = parent.log.concat(["skip"])
        onMediaPrevious: parent.log = parent.log.concat(["prev"])
        onMediaToggle: parent.log = parent.log.concat(["toggle"])
        onMediaNext: parent.log = parent.log.concat(["next"])
        onWhoStep: d => parent.log = parent.log.concat(["who " + d])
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


# What came in while locked: a line per app, three at most, then the rest.
lv.setProperty("auth", "idle")
w = v.rootObject().findChild(QObject, "waiting")
expect("nothing waiting, nothing shown", w.property("visible"), False)
lv.setProperty("waiting", [{"app": "DISCORD", "count": 3, "urgent": False},
                           {"app": "BATTERY", "count": 1, "urgent": True}])
QTest.qWait(30)
expect("two apps waiting, shown", w.property("visible"), True)
lines = [c.property("text") for c in w.childItems() if c.property("visible") and c.property("text")]
expect("their lines", lines, ["3 from DISCORD", "1 from BATTERY"])
lv.setProperty("waiting", [{"app": a, "count": 2, "urgent": False} for a in ("MAIL", "CHAT", "CALENDAR", "STEAM")])
QTest.qWait(30)
lines = [c.property("text") for c in w.childItems() if c.property("visible") and c.property("text")]
expect("two, then how many more", lines, ["2 from MAIL", "2 from CHAT", "and 4 more"])
slab = v.rootObject().findChild(QObject, "waiting-slab")
expect("a slab behind them", slab.property("width") > w.property("width") and slab.property("visible"), True)
if shot:
    QTest.qWait(300)
    v.grabWindow().save(shot.replace(".png", "-waiting.png"))
lv.setProperty("waiting", [])

# What's playing: a line above the entry, back, play or pause and next.
from PySide6.QtCore import QPointF, QPoint
mr = v.rootObject().findChild(QObject, "media")
expect("nothing playing, nothing shown", mr.property("visible"), False)
lv.setProperty("media", {"title": "Firelink Shrine", "artist": "Motoi Sakuraba", "playing": True, "canPrev": False, "canNext": True})
QTest.qWait(30)
ml = v.rootObject().findChild(QObject, "media-line")
expect("the title and artist in the lock's letters", ml.property("text"), "FIRELINK SHRINE - MOTOI SAKURABA")
lv.setProperty("media", {"title": "Café Noir — Live", "artist": "Beyoncé", "playing": False, "canPrev": True, "canNext": True})
QTest.qWait(30)
expect("accents come off, a long line is cut", ml.property("text"), "CAFE NOIR - LIVE - BEYONCE")
expect("paused reads dimmer", ml.property("row"), 1)
lv.setProperty("media", {"title": "तुम ही हो", "artist": "अरिजीत सिंह", "playing": True, "canPrev": True, "canNext": True})
QTest.qWait(30)
expect("a script the letters can't draw says music is playing", ml.property("text"), "music playing")
lv.setProperty("media", {"title": "A very long title that goes on and on forever", "artist": "Someone", "playing": True, "canPrev": True, "canNext": False})
QTest.qWait(30)
expect("cut to fit", len(ml.property("text")) <= 36 and ml.property("text").endswith(".."), True)
def logged():
    got = v.rootObject().property("log")
    return list(got.toVariant() if hasattr(got, "toVariant") else got)
before = len(logged())
def walk_find(item, name):
    if item.objectName() == name and item.isVisible():
        return item
    for ch in item.childItems():
        got = walk_find(ch, name)
        if got is not None:
            return got
    return None
def tap(name):
    it = v.rootObject().findChild(QObject, name) or walk_find(v.rootObject(), name)
    p = it.mapToScene(QPointF(it.width() / 2, it.height() / 2))
    QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p.x()), int(p.y())))
    QTest.qWait(30)
for name in ("media-prev", "media-toggle", "media-next"):
    tap(name)
expect("back and play answer, next can't be used here", logged()[before:], ["prev", "toggle"])
expect("typing still goes to the password", (keys("q"), lv.property("typed"))[1], "q")
QTest.keyClick(v, Qt.Key_Escape)
QTest.qWait(1200)
car = [c for c in v.rootObject().findChildren(QObject) if c.metaObject().className().startswith("QQuickRectangle") and c.property("color") is not None and c.property("width") == lv.property("k") and abs(c.property("height") - 5 * lv.property("k")) < 1e-6]
expect("no caret left blinking in an empty entry", any(c.property("visible") for c in car), False)
mid = v.rootObject().findChild(QObject, "media-slab")
expect("a slab behind it", mid.property("visible") and mid.property("width") > mr.property("width"), True)
if shot:
    lv.setProperty("media", {"title": "Firelink Shrine", "artist": "Motoi Sakuraba", "playing": True, "canPrev": True, "canNext": True})
    QTest.qWait(300)
    v.grabWindow().save(shot.replace(".png", "-music.png"))
lv.setProperty("media", None)

# The battery, top right on a laptop only.
bat = v.rootObject().findChild(QObject, "battery")
expect("no battery on a desktop", bat.property("visible"), False)
lv.setProperty("battery", 45)
QTest.qWait(30)
fill = v.rootObject().findChild(QObject, "battery-fill")
expect("a laptop's battery shows", bat.property("visible"), True)
expect("its number", v.rootObject().findChild(QObject, "battery-level").property("text"), "45")
expect("half full", fill.property("cells"), 3)
lv.setProperty("battery", 3)
QTest.qWait(30)
expect("low but not empty", (fill.property("cells"), v.rootObject().findChild(QObject, "battery-level").property("row")), (1, 2))
lv.setProperty("charging", True)
QTest.qWait(30)
expect("charging isn't a warning", v.rootObject().findChild(QObject, "battery-level").property("row"), 1)
expect("on the screen's right", bat.property("x") + bat.property("width") <= lv.property("width") and bat.property("x") > lv.property("width") / 2, True)
if shot:
    lv.setProperty("battery", 72)
    lv.setProperty("charging", False)
    QTest.qWait(300)
    v.grabWindow().save(shot.replace(".png", "-battery.png"))
lv.setProperty("battery", -1)
lv.setProperty("charging", False)

# The cut-ins: each plays when it opens, unless motion is reduced, and a key skips.
ci = v.rootObject().findChild(QObject, "cutin")
expect("no cut-in with reduced motion", ci.property("playing"), False)
# A touchscreen: a tap brings keys on the screen, the entry moves up above
# them, and they type the password straight into it.
lv.setProperty("auth", "idle")
lv.setProperty("touch", True)
QTest.qWait(30)
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(W // 2, H // 3))
QTest.qWait(60)
lk = v.rootObject().findChild(QObject, "lock-keys")
expect("a tap shows keys on a touchscreen", lk.property("visible"), True)
before = len(logged())
for name in ("key-o", "key-k", "key-del", "key-k", "key-enter"):
    tap(name)
expect("the keys type into the entry and Enter sends it", logged()[before:], ["submit ok"])
if shot:
    v.grabWindow().save(shot.replace(".png", "-keys.png"))
tap("key-hide")
expect("hide puts them away", lk.property("visible"), False)
lv.setProperty("touch", False)
lv.setProperty("keysShown", False)
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(W // 2, H // 3))
QTest.qWait(30)
expect("without a touchscreen a click shows no keys", lk.property("visible"), False)
lv.setProperty("typed", "")
# At sign-in: whose account above the entry, Up and Down to step when there
# are several, and the arrows beside the name do the same.
lv.setProperty("media", None)
lv.setProperty("who", "lunatic")
lv.setProperty("whoSteps", True)
QTest.qWait(30)
wn = walk_find(v.rootObject(), "who-name")
expect("the name shows above the entry", wn is not None and wn.property("text"), "LUNATIC")
lv.forceActiveFocus()
keys("ab")
before = len(logged())
QTest.keyClick(v, Qt.Key_Down)
QTest.keyClick(v, Qt.Key_Up)
expect("Up and Down step through the accounts", logged()[before:], ["who 1", "who -1"])
expect("stepping clears what was typed", lv.property("typed"), "")
if shot:
    v.grabWindow().save(shot.replace(".png", "-signin.png"))
tap("who-next")
expect("the arrow beside the name steps too", logged()[-1], "who 1")
lv.setProperty("whoSteps", False)
before = len(logged())
QTest.keyClick(v, Qt.Key_Down)
expect("one account: Down does nothing", logged()[before:], [])
lv.setProperty("who", "")

lv.setProperty("reduced", False)
for name in ("slash", "stage", "banner", "fight", "battle"):
    lv.setProperty("auth", "idle")
    lv.setProperty("cutin", name)
    lv.setProperty("auth", "accepted")
    expect(f"{name} plays", ci.property("playing"), True)
    QTest.qWait(700)
    if shot:
        v.grabWindow().save(shot.replace(".png", f"-cutin-{name}.png"))
n = len(list(v.rootObject().property("log").toVariant()))
QTest.keyClick(v, "q")
expect("a key skips the cut-in", list(v.rootObject().property("log").toVariant())[n:], ["skip"])
expect("skipping types nothing", lv.property("typed"), "")
lv.setProperty("auth", "idle")
expect("cut-in gone once it's open", ci.property("playing"), False)

if problems:
    print("\n".join(problems))
    sys.exit(1)
print("lock answers: typing, rubbing out, Enter, wrong, right, what came in while locked, what's playing, the battery, keys on a touchscreen, and five cut-ins")
