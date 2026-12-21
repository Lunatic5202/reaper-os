"""What's busy (Ctrl+Shift+Esc) offscreen: busy.js counting two snapshots
the way the desktop takes them (a browser's tabs add up to the browser, a
build in a terminal to the terminal, the desktop's own parts never offered to
end), then the panel used with keys and clicks. With a path, also save a
picture of it.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-busy.py [busy.png]
"""
import json
import sys
from pathlib import Path

from PySide6.QtCore import QPointF, QPoint, QSize, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickItem, QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
fails = []


def want(cond, what):
    if not cond:
        fails.append(what)
        print("FAIL:", what)


def stat(pid, comm, ppid, ticks, rss):
    # pid (comm) state ppid pgrp session tty tpgid flags minflt cminflt majflt
    # cmajflt utime stime cutime cstime prio nice threads itreal start vsize rss
    return f"{pid} ({comm}) S {ppid} 1 1 0 -1 0 0 0 0 0 {ticks} 0 0 0 20 0 1 0 100 1000 {rss} 0 0"


clients = json.dumps([
    {"address": "0x55aa01", "pid": 2000, "class": "firefox", "title": "The Arch wiki"},
    {"address": "0x55aa02", "pid": 2000, "class": "firefox", "title": "Hyprland docs"},
    {"address": "0x55aa03", "pid": 3000, "class": "foot", "title": "make -j8"},
    {"address": "0x55aa04", "pid": 4000, "class": "org.gnome.Nautilus", "title": "Home"},
])


def snap(t, cpu, idle):
    procs = [
        stat(900, "start-hyprland", 1, 1, 100),
        stat(1000, "Hyprland", 900, 50 + t * 10, 60000),
        stat(1100, "reaper-desktop", 1000, 1, 200),
        stat(1101, "qs", 1100, 300 + t * 30, 110000),
        stat(2000, "firefox", 1000, 1000 + t * 20, 90000),
        stat(2001, "Isolated Web Co", 2000, 500 + t * 120, 150000),
        stat(2002, "Isolated Web Co", 2000, 100, 40000),
        stat(3000, "foot", 1000, 20, 8000),
        stat(3001, "zsh", 3000, 5, 2000),
        stat(3002, "make", 3001, 10, 1000),
        stat(3003, "cc1plus", 3002, 40 + t * 300, 80000),
        stat(4000, "nautilus", 1000, 30, 30000),
        stat(5000, "pipewire", 1, 9 + t, 4000),
        stat(5100, "spotify (1)", 1, 70 + t * 5, 70000),
    ]
    return (clients + "\n@@\n" + "\n".join(procs) + "\n@@\n"
            + f"cpu  {cpu - idle} 0 0 {idle} 0 0 0 0 0 0\nMemTotal:        8000000 kB\nMemAvailable:    5000000 kB\n")


js = (pkg / "quickshell/busy.js").as_uri()
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
import "{js}" as B
Rectangle {{
    width: 600; height: 460; color: "#2a2a30"
    property var log: []
    function note(s) {{ log = log.concat([s]) }}
    readonly property var a: B.parse({json.dumps(snap(0, 10000, 6000))})
    readonly property var b: B.parse({json.dumps(snap(1, 10800, 6400))})
    readonly property var cpuRows: B.rows(a, b, "cpu", 4)
    readonly property var memRows: B.rows(a, b, "mem", 4)
    readonly property var first: B.rows(null, a, "cpu", 4)
    readonly property var whole: B.whole(a, b)
    readonly property var bad: B.parse("not json\\n@@\\n12 (x\\n@@\\n")
    readonly property var sizes: [B.size(900), B.size(350000), B.size(2500000), B.percent(-1), B.percent(0.4), B.percent(12.6)]
    BusyPanel {{
        id: panel
        objectName: "panel"
        x: 20; y: 20
        animate: false
        items: cpuRows
        cpuAll: whole.cpu; mem: whole.mem; memTotal: whole.memTotal
        sortBy: "cpu"
        onSorted: by => {{ note("sort " + by); sortBy = by; items = by === "mem" ? memRows : cpuRows }}
        onEnded: pid => note("end " + pid)
        onClosed: note("close")
    }}
}}
'''
h = Path("/tmp/test-busy.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for err in v.errors():
        print(err.toString())
    sys.exit(1)
v.resize(QSize(600, 460))
v.show()
v.requestActivate()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
QTest.qWait(100)


def val(name):
    x = root.property(name)
    return x.toVariant() if hasattr(x, "toVariant") else x


rows = val("cpuRows")
names = [r["name"] for r in rows]
by = {r["name"]: r for r in rows}
# -- the counting --
want(names[0] == "Foot", "a build in a terminal counts toward the terminal, busiest first: " + str(names))
want(by["Foot"]["cpu"] == 300 / 800 * 100 and by["Foot"]["pids"] == [3000, 3001, 3002, 3003],
     "the terminal holds its shell, make and the compiler: " + str(by["Foot"]))
want(by["Firefox"]["cpu"] == 140 / 800 * 100 and by["Firefox"]["mem"] == (90000 + 150000 + 40000) * 4,
     "a browser's tabs add up to the browser: " + str(by["Firefox"]))
want(by["Firefox"]["title"] == "The Arch wiki" and by["Firefox"]["windows"] == ["0x55aa01", "0x55aa02"], "its first title and its windows")
want("Nautilus" in by and by["Nautilus"]["cpu"] == 0, "org.gnome.Nautilus reads as Nautilus, idle at 0")
want(by["Reaper OS desktop"]["pids"] == [1100, 1101] and not by["Reaper OS desktop"]["endable"],
     "the shell counts toward the desktop, never offered to end")
want(not by["Hyprland"]["endable"] and not by["Sound (PipeWire)"]["endable"], "Hyprland and sound aren't offered either")
want("start-hyprland" not in names, "where apps start from isn't an app")
want(by["spotify (1)"]["endable"] and by["spotify (1)"]["cpu"] == 5 / 800 * 100, "a name with a space and brackets in it reads whole")
want(val("memRows")[0]["name"] == "Firefox", "by memory the browser comes first: " + str([r["name"] for r in val("memRows")][:3]))
want(all(r["cpu"] == -1 for r in val("first")), "one look alone has no CPU yet")
w = val("whole")
want(abs(w["cpu"] - 50) < 0.01 and w["mem"] == 3000000 and w["memTotal"] == 8000000, "the whole computer: " + str(w))
want(val("bad")["procs"] == {} and val("bad")["wins"] == {}, "a broken snapshot reads as nothing, not an error")
want(val("sizes") == ["900 KB", "342 MB", "2.4 GB", "..", "<1%", "13%"], "sizes and shares in words: " + str(val("sizes")))

# -- the panel --
panel = root.findChild(QQuickItem, "panel")


def find(name, item=panel):
    if item.objectName() == name:
        return item
    for ch in item.childItems():
        got = find(name, ch)
        if got is not None:
            return got
    return None


def key(k):
    QTest.keyClick(v, k)
    QTest.qWait(30)


def log():
    return val("log")


def click(name):
    it = find(name)
    p = it.mapToScene(QPointF(it.width() / 2, it.height() / 2))
    QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p.x()), int(p.y())))
    QTest.qWait(30)


want("cpu 50%" in find("whole").property("text") and "2.9 GB of 7.6 GB" in find("whole").property("text"),
     "the whole computer at the top: " + find("whole").property("text"))
want(find("keys").hasActiveFocus(), "it takes the keys")
want("Enter ends it" in find("foot").property("text"), "the foot says what Enter does: " + find("foot").property("text"))
if len(sys.argv) > 1:
    QTest.qWait(50)
    v.grabWindow().save(sys.argv[1])
key(Qt.Key_Return)
want(panel.property("asking") and find("foot").property("text").startswith("End Foot?"), "Enter asks first: " + find("foot").property("text"))
key(Qt.Key_Escape)
want(not panel.property("asking") and log() == [], "Esc takes the question back, and nothing ended")
key(Qt.Key_Down)
want(panel.property("pickedPid") == 2000, "Down picks the next: " + str(panel.property("pickedPid")))
key(Qt.Key_Right)
want(log()[-1] == "sort mem" and panel.property("pickedPid") == 2000 and panel.property("selected") == 0,
     "Right sorts by memory and the pick follows its app to the top")
key(Qt.Key_Left)
want(log()[-1] == "sort cpu" and panel.property("pickedPid") == 2000, "Left goes back to CPU")
key(Qt.Key_Delete)
key(Qt.Key_Return)
want(log()[-1] == "end 2000", "Delete, then Enter, ends it: " + str(log()))
# The desktop: listed, never ended, however asked.
i = names.index("Reaper OS desktop")
panel.setProperty("selected", i)
panel.setProperty("pickedPid", 1100)
QTest.qWait(30)
key(Qt.Key_Return)
key(Qt.Key_Return)
want(not panel.property("asking") and log()[-1] == "end 2000" and "part of Reaper OS" in find("foot").property("text"),
     "the desktop is never ended: " + find("foot").property("text"))
key(Qt.Key_Up)
key(Qt.Key_Up)
key(Qt.Key_Return)
click("end-it")
want(log()[-1] == "end 3000", "end it, clicked: " + log()[-1])
click("sort-mem")
want(log()[-1] == "sort mem", "the memory heading sorts by memory")
key(Qt.Key_Escape)
want(log()[-1] == "close", "Esc closes it")

if fails:
    sys.exit(1)
print("busy: apps counted with their tabs and builds, CPU and memory, the desktop never ended; keys, sorting, ask then end, Esc")
