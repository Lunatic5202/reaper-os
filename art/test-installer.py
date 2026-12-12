"""Walk the installer window the way a person would, offscreen: the whole OS
from the first page to the end, typing the account, picking packs, language
and time zone, holding the button, then the stages coming in and the end;
then the rice. With --shots DIR it saves a picture of every page.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-installer.py [--shots DIR]
"""
import json
import sys
from pathlib import Path

from PySide6.QtCore import QObject, QPoint, QPointF, QSize, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
shots = Path(sys.argv[sys.argv.index("--shots") + 1]) if "--shots" in sys.argv else None
info = {
    "gpus": ["01:00.0 VGA compatible controller [0300]: NVIDIA Corporation AD107 [GeForce RTX 4060 Laptop GPU] [10de:28e0] (rev a1)",
             "00:02.0 VGA compatible controller [0300]: Intel Corporation Raptor Lake-P [Iris Xe Graphics] [8086:a7a0] (rev 04)"],
    "nvidia": True, "amd": False, "intel": True,
    "disks": [
        {"path": "/dev/nvme0n1", "size": 512110190592, "model": "Samsung SSD 980 PRO 512GB", "tran": "nvme",
         "removable": False, "has": ["Windows", "ntfs", "vfat"]},
        {"path": "/dev/sda", "size": 8000000000, "model": "SanDisk Cruzer", "tran": "usb", "removable": True, "has": []},
    ],
    "roots": [{"dev": "/dev/nvme0n1p5", "sub": "@", "size": "120G"}],
    "online": True, "accessibility": False, "repo": True,
}
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Item {{
    width: 760; height: 460
    property var log: []
    function note(s) {{ log = log.concat([s]) }}
    Rectangle {{ anchors.fill: parent; color: "#0b0a0d" }}
    InstallerPanel {{
        id: w
        objectName: "installer"
        x: 20; y: 20
        share: "{pkg}"; animate: false
        zones: ["UTC", "Asia/Kolkata", "Europe/Berlin", "Europe/London", "America/New_York", "America/Los_Angeles"]
        onInstall: (a, pw) => note("install " + JSON.stringify(a) + " pw=" + pw)
        onInstallRice: (dev, sub) => note("rice " + dev + " " + sub)
        onRestart: note("restart")
        onClassic: note("classic")
        onCloseRequested: note("close")
        onRetry: {{ note("retry"); result = -1 }}
        Component.onCompleted: forceActiveFocus()
    }}
}}
'''
h = Path("/tmp/test-installer.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(760, 460))
v.show()
v.requestActivate()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
w = root.findChild(QObject, "installer")
fails = []
n = 0


def want(cond, what):
    if not cond:
        fails.append(what)


def log():
    v_ = root.property("log")
    return v_.toVariant() if hasattr(v_, "toVariant") else list(v_)


def key(k, mod=Qt.NoModifier):
    QTest.keyClick(v, k, mod)
    QTest.qWait(20)


def typed(s):
    for ch in s:
        QTest.keyClick(v, ch)
    QTest.qWait(20)


def page():
    return w.property("page")


def shot(name):
    global n
    if shots:
        shots.mkdir(parents=True, exist_ok=True)
        QTest.qWait(60)
        n += 1
        v.grabWindow().save(str(shots / f"installer-{n:02d}-{name}.png"))


def click_text(t):
    """Click the first visible Text in the panel that reads t."""
    def walk(o):
        for c in o.childItems():
            yield c
            yield from walk(c)
    for it in walk(w):
        if it.property("text") == t and it.property("visible") and it.isVisible():
            p = it.mapToScene(QPointF(it.width() / 2, it.height() / 2))
            QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p.x()), int(p.y())))
            QTest.qWait(30)
            return True
    return False


shot("looking")
want(page() == "way", "starts on the first page")
key(Qt.Key_Tab)
want(page() == "way", "can't go on while it's still looking")
w.setProperty("info", info)
QTest.qWait(30)
want(w.property("diskIndex") == 0, "the first big enough fixed disk is picked")
shot("way")
key(Qt.Key_Return)
want(page() == "disk", "Enter goes on to the disk")
shot("disk")
want(click_text("SanDisk Cruzer · 8 GB") and w.property("diskIndex") == 0, "a disk too small can't be picked")
key(Qt.Key_Tab)
want(page() == "you", "Tab goes on to you")
key(Qt.Key_Backtab)
want(page() == "disk", "Shift+Tab goes back")
key(Qt.Key_Tab)
QTest.qWait(30)
typed("lunatic")
key(Qt.Key_Tab); key(Qt.Key_Tab)
typed("s3cret")
key(Qt.Key_Tab)
typed("s3crex")
want(w.property("username") == "lunatic", "the user name is typed: %r" % w.property("username"))
key(Qt.Key_Return)
want(page() == "you", "mismatched passwords keep you there")
shot("you-mismatch")
for _ in range(6):
    key(Qt.Key_Backspace)
typed("s3cret")
shot("you")
key(Qt.Key_Return)
want(page() == "graphics", "NVIDIA asks which driver: %s" % page())
shot("graphics")
click_text("Open-source")
want(w.property("gpu") == "nouveau", "a click picks the open-source driver")
key(Qt.Key_Return)
want(page() == "uses", "then what it's for")
click_text("Gaming"); click_text("Coding"); click_text("Everyday")
uses = w.property("uses")
uses = uses.toVariant() if hasattr(uses, "toVariant") else list(uses)
want(sorted(uses) == ["coding", "gaming"], "ticking packs: %s" % uses)
shot("uses")
key(Qt.Key_Return)
want(page() == "language", "then the language")
click_text("German")
want(w.property("zone") == "Europe/Berlin", "German guesses Berlin's time")
click_text("Show apps like Firefox in German too")
want(w.property("appsInLang") is True, "apps in German too")
shot("language")
key(Qt.Key_Return)
want(page() == "place", "then keyboard and time zone")
want(w.property("keymapIndex") == 2, "German guesses the German keyboard")
typed("kolk")
click_text("Asia/Kolkata".replace("_", " "))
want(w.property("zone") == "Asia/Kolkata", "a typed city is found and picked: %s" % w.property("zone"))
shot("place")
key(Qt.Key_Return)
want(page() == "ready", "then ready")
shot("ready")
key(Qt.Key_Return)  # a tap of Enter doesn't install
QTest.qWait(200)
want(page() == "ready" and not any(x.startswith("install") for x in log()), "a quick Enter doesn't install")
QTest.keyPress(v, Qt.Key_Return)
QTest.qWait(700)
shot("holding")
QTest.qWait(1500)
QTest.keyRelease(v, Qt.Key_Return)
QTest.qWait(30)
want(page() == "work", "holding Enter starts it: %s" % page())
inst = [x for x in log() if x.startswith("install ")]
want(len(inst) == 1, "one install asked for: %s" % log())
if inst:
    a = json.loads(inst[0][8:inst[0].index(" pw=")])
    want(a["disk"] == "/dev/nvme0n1" and a["username"] == "lunatic" and a["gpu"] == "nouveau"
         and a["loc"] == "de_DE" and a["ui"] is True and a["keymap"] == "de-latin1"
         and a["timezone"] == "Asia/Kolkata" and a["intel"] is True and a["hostname"] == "reaper",
         "the answers: %s" % a)
    want(inst[0].endswith("pw=s3cret"), "the password goes with it")
want(w.property("password") == "", "and isn't kept in the window")
w.setProperty("running", True)
w.setProperty("phase", 1)
w.setProperty("lastLine", "Installing packages: ['base', 'base-devel', 'linux', 'linux-firmware']")
shot("work-base")
w.setProperty("phase", 5); w.setProperty("picksTotal", 12); w.setProperty("picks", 4)
w.setProperty("lastLine", "Executing custom command \"pacman -S --noconfirm --needed steam\" ...")
shot("work-picks")
w.setProperty("running", False)
w.setProperty("result", 0)
want(page() == "end", "the end page when it's done")
shot("end")
click_text("restart  >")
want(log()[-1:] == ["restart"], "restart from the end")

# A failure shows where it stopped, and lets you try again.
w.setProperty("result", -1); w.setProperty("page", "work"); w.setProperty("phase", 2)
w.setProperty("lastLine", "Could not detect EFI system partition")
w.setProperty("result", 1)
shot("failed")
click_text("<  try again")
want(page() == "ready" and log()[-1:] == ["retry"], "try again goes back to ready: %s" % page())

# The rice.
w.setProperty("result", -1)
w.setProperty("page", "way")
click_text("Just the rice")
key(Qt.Key_Return)
want(page() == "rice", "the rice asks which install")
shot("rice")
key(Qt.Key_Return)
want(page() == "ready", "then ready")
shot("rice-ready")
click_text("hold to add the rice")
want(page() == "ready", "a click isn't a hold")
# Offline: no way on, and a way to connect.
w.setProperty("page", "way")
off = dict(info, online=False)
w.setProperty("info", off)
QTest.qWait(30)
shot("offline")
key(Qt.Key_Return)
want(page() == "way", "offline can't go on")
key(Qt.Key_Escape)
want(log()[-1:] == ["close"], "Esc closes it")

if fails:
    print("\n".join(fails))
    sys.exit(1)
print("installer: whole OS end to end, wrong passwords, a disk too small, hold to install, failure, the rice, offline")
