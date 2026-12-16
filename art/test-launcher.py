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
        onQuiet: s => log = log.concat(["quiet " + s])
        onShot: s => log = log.concat(["shot " + s])
        onTimer: (s, f) => log = log.concat([(f ? "focus " : "timer ") + s])
        onCopy: t => log = log.concat(["copy " + t])
        onAct: id => log = log.concat(["act " + id])
        onFind: w => log = log.concat(["find " + w])
        onOpenFile: f => log = log.concat(["open " + f])
        onSearch: w => log = log.concat(["web " + w])
        onLookup: w => log = log.concat(["lookup " + w])
        onGetApp: n => log = log.concat(["get " + n])
        onRemoveApp: i => log = log.concat(["remove " + i])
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
# Quiet notifications for a while, or until turned off.
for q, secs in [("quiet", 0), ("Quiet 45", 2700), ("quiet 1h", 3600), ("dnd 90 min", 5400), ("quiet for 2 hours", 7200), ("do not disturb", 0)]:
    r = rows(q)
    want(len(r) == 1 and r[0]["kind"] == "quiet" and r[0]["value"] == secs, f"{q}: {r}")
want(rows("quiet 1h")[0]["hint"] == "for 1 hour, then they come back", f"quiet hint: {rows('quiet 1h')}")
want(rows("quiet")[0]["hint"] == "until you turn it off", f"quiet hint: {rows('quiet')}")
for q in ("quiet 0", "quiet 30h", "quietly"):
    r = rows(q)
    want(not r or r[0]["kind"] != "quiet", f"not quiet: {q}: {r}")
rows("quiet 45")
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(root.property("log").toVariant()[-1:] == ["quiet 2700"], f"Enter turns quiet on: {root.property('log').toVariant()}")
# A screenshot after a wait, to open a menu first.
for q, secs in [("screenshot 5", 5), ("Shot in 10s", 10), ("screenshot in 3 seconds", 3), ("screen shot 30", 30)]:
    r = rows(q)
    want(len(r) == 1 and r[0]["kind"] == "shot" and r[0]["value"] == secs, f"{q}: {r}")
want(rows("screenshot 5")[0]["name"] == "Screenshot in 5 seconds", f"shot name: {rows('screenshot 5')}")
for q in ("screenshot 1", "screenshot 99", "screenshot", "shot 5 minutes"):
    r = rows(q)
    want(not r or r[0]["kind"] != "shot", f"not a delayed shot: {q}: {r}")
rows("screenshot 5")
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(root.property("log").toVariant()[-1:] == ["shot 5"], f"Enter waits and takes it: {root.property('log').toVariant()}")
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
# Conversions, worked out on the computer.
for q, name, value in [("5 ft in cm", "= 152.4 cm", "152.4"), ("70 f to c", "= 21.1111 c", "21.1111"),
                       ("2 kg in lb", "= 4.4092 lb", "4.4092"), ("3 cups in ml", "= 709.7647 ml", "709.7647"),
                       ("100 km/h in mph", "= 62.1371 mph", "62.1371"), ("4 gib in gb", "= 4.2950 gb", "4.295"),
                       ("1 mm in mi", "= 6.21e-7 mi", "6.21e-7"), ("-40 c in f", "= -40 f", "-40"), ("6 in in cm", "= 15.24 cm", "15.24")]:
    r = rows(q)
    want(len(r) == 1 and r[0]["kind"] == "sum" and r[0]["value"] == value, f"{q}: {r}")
for q in ("5 kg in cm", "5 parsecs in m", "ft in cm"):
    r = rows(q)
    want(not r or r[0]["kind"] != "sum", f"not a conversion: {q}: {r}")
rows("5 ft in cm")
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(root.property("log").toVariant()[-1:] == ["copy 152.4"], f"Enter copies the answer: {root.property('log').toVariant()}")
# The web, last, for what the computer doesn't have; never for one letter.
r = rows("fi")
want(r[-1]["kind"] == "web" and r[0]["name"] == "Firefox", f"the web comes after the apps: {r}")
want(not [x for x in rows("f") if x["kind"] == "web"], "one letter isn't searched")
r = rows("bread <b>recipe</b>")
want(len(r) == 2 and r[0]["kind"] == "look" and r[1]["kind"] == "web" and r[1]["words"] == "bread <b>recipe</b>", f"nothing else: look for it to install, then the web: {r}")
QTest.keyClick(v, Qt.Key_Down)
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(root.property("log").toVariant()[-1:] == ["web bread <b>recipe</b>"], f"Enter looks it up: {root.property('log').toVariant()}")
# "+": Arch's packages. Nothing installed by that name offers to look.
r = rows("gimp")
want(r[0]["kind"] == "look" and r[0]["name"] == "Look for it to install", f"an app that isn't installed: look for it: {r}")
want(not [x for x in rows("fir") if x["kind"] == "look"], "one that's installed isn't looked for")
want(not [x for x in rows("gi") if x["kind"] == "look"], "two letters aren't looked for")
rows("gimp")
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(p.property("query") == "+gimp", f"picking it looks in the packages: {p.property('query')!r}")
want(root.property("log").toVariant()[-1:] == ["lookup gimp"], f"and asks for them: {root.property('log').toVariant()}")
r = rows("+")
want(len(r) == 1 and r[0]["kind"] == "get-help", f"+ alone says what it's for: {r}")
p.setProperty("packages", ["gimp\t3.0.4-1\t0\tGNU Image Manipulation Program", "krita\t5.2-1\t1\tEdit and paint images",
                           "bad name;rm\t1\t0\tx"])
r = rows("+gimp")
want([x["name"] for x in r] == ["gimp", "krita"] and r[0]["kind"] == "get", f"packages found, a strange name left out: {r}")
want(r[0]["hint"] == "GNU Image Manipulation Program" and r[1]["hint"] == "installed", f"what each is, or that it's installed: {r}")
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(root.property("log").toVariant()[-1:] == ["get gimp"], f"Enter gets it: {root.property('log').toVariant()}")
rows("+gimp")
QTest.keyClick(v, Qt.Key_Down)
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(p.property("query") == "krita" and root.property("log").toVariant()[-1:] == ["get gimp"], f"one installed is looked for among the apps: {p.property('query')!r}")
p.setProperty("packages", ["gimp\t3.0.4-1\t0\tGNU Image Manipulation Program",
                           "flathub:com.spotify.Client\t1.2.5\t0\tOnline music streaming service\tflathub\tSpotify",
                           "flathub:com.x; rm\t1\t0\tx\tflathub\tBad"])
r = rows("+spot")
want([x["name"] for x in r] == ["gimp", "Spotify"] and r[1]["hint"] == "Flathub: Online music streaming service",
     f"a Flathub app by its own name, a strange id left out: {r}")
QTest.keyClick(v, Qt.Key_Down)
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(root.property("log").toVariant()[-1:] == ["get flathub:com.spotify.Client"], f"Enter gets it from Flathub: {root.property('log').toVariant()}")
p.setProperty("packages", ["#nolists"])
r = rows("+gimp ")
want(len(r) == 1 and r[0]["kind"] == "get-help" and "update" in r[0]["hint"], f"no package lists yet says to update: {r}")
p.setProperty("packages", ["gimp\t3.0.4-1\t0\tGNU Image Manipulation Program", "krita\t5.2-1\t1\tEdit and paint images"])
# "-": an installed app, to remove.
r = rows("-")
want(len(r) == 1 and r[0]["kind"] == "remove-help", f"- alone says what it's for: {r}")
r = rows("-foo")
want(len(r) == 1 and r[0]["kind"] == "remove" and r[0]["name"] == "Foot" and r[0]["index"] == 1, f"an app by name, to remove: {r}")
want(rows("-zzz") == [], "nothing by that name, nothing to remove")
rows("-foot")
QTest.keyClick(v, Qt.Key_Return)
QTest.qWait(20)
want(root.property("log").toVariant()[-1:] == ["remove 1"], f"Enter asks to remove it: {root.property('log').toVariant()}")
want(rows("-5+3")[0]["kind"] == "sum", "a sum that starts with - is still a sum")
if len(sys.argv) > 1:
    p.setProperty("packages", ["gimp\t3.0.4-1\t0\tGNU Image Manipulation Program", "krita\t5.2-1\t1\tEdit and paint images",
                               "flathub:org.gimp.GIMP.Plugin.Resynthesizer\t1.0\t0\tTexture synthesis for GIMP\tflathub\tResynthesizer"])
    rows("+gimp")
    QTest.qWait(50)
    v.grabWindow().save(str(Path(sys.argv[1]).with_name("launcher-get.png")))
if fails:
    print("\n".join(fails))
    sys.exit(1)
print("launcher: apps, a sum, conversions, the hourglass in minutes, seconds and hours, focus, quiet for a while, a screenshot after a wait, actions, files, the web, getting and removing apps")
