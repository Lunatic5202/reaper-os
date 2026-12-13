"""Use the clipboard and emoji pickers offscreen the way a person would: type
to narrow the list, move with the arrows, Enter to pick, Delete to forget,
"forget all", a click on a row, the emoji grid's arrows, and Esc. With paths,
also save a picture of each.

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-picker.py [clip.png emoji.png]
"""
import json
import sys
from pathlib import Path

from PySide6.QtCore import QPoint, QPointF, Qt, QUrl, QSize
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView, QQuickItem
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
emoji = json.loads((pkg / "emoji.json").read_text())
assert len(emoji) > 1000, len(emoji)
assert any(e[1] == "skull" for e in emoji), "no skull in emoji.json"
items = [{"text": e[0], "hint": e[1]} for e in emoji]
clips = [
    {"text": "sudo pacman -Syu", "hint": ""},
    {"text": "picture  41 KiB png 640x400", "hint": "picture"},
    {"text": "https://wiki.archlinux.org/title/Hyprland", "hint": ""},
    {"text": "meet at the old chapel, 9", "hint": ""},
]
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Rectangle {{
    width: 560; height: 640; color: "#2a2a30"
    property var log: []
    function note(s) {{ log = log.concat([s]) }}
    property alias clip: c
    property alias emo: e
    PickerPanel {{
        id: c
        objectName: "clip"
        x: 20; y: 20
        label: "clipboard"; placeholder: "what did you copy"; empty: "nothing copied yet"
        canForget: true; animate: false
        items: {json.dumps(clips)}
        onPicked: i => note("pick " + i)
        onForgot: i => note("forget " + i)
        onForgotAll: note("forget all")
        onClosed: note("close")
    }}
    PickerPanel {{
        id: e
        objectName: "emoji"
        x: 20; y: 340
        label: "emoji"; placeholder: "skull, candle, moon"; empty: "loading"
        grid: true; animate: false
        items: {json.dumps(items, ensure_ascii=False)}
        onPicked: i => note("emoji " + items[i].hint)
        onClosed: note("close emoji")
    }}
}}
'''
h = Path("/tmp/test-picker.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for err in v.errors():
        print(err.toString())
    sys.exit(1)
v.resize(QSize(560, 640))
v.show()
v.requestActivate()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
clip = root.findChild(QQuickItem, "clip")
emo = root.findChild(QQuickItem, "emoji")
QTest.qWait(150)


def find(name, item):
    if item.objectName() == name:
        return item
    for ch in item.childItems():
        got = find(name, ch)
        if got is not None:
            return got
    return None


def keys(*ks):
    for k in ks:
        QTest.keyClick(v, k)
        QTest.qWait(15)


def typed(s):
    for ch in s:
        QTest.keyClick(v, ch)
    QTest.qWait(30)


# The clipboard: Enter picks the newest, arrows move, typing narrows.
clip.metaObject().invokeMethod(clip, "reset")
keys(Qt.Key_Down, Qt.Key_Down, Qt.Key_Up, Qt.Key_Return)
typed("chapel")
keys(Qt.Key_Return)
clip.setProperty("query", "")
QTest.qWait(30)
keys(Qt.Key_Down, Qt.Key_Delete)
# A click on the third row picks it.
lst = find("list", clip)
p = lst.mapToScene(QPointF(lst.width() * 0.5, 13 * 2 * 2.5))
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p.x()), int(p.y())))
QTest.qWait(30)
f = find("forgetAll", clip)
p = f.mapToScene(QPointF(f.width() / 2, f.height() / 2))
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p.x()), int(p.y())))
QTest.qWait(30)
keys(Qt.Key_Escape)
if len(sys.argv) > 1:
    clip.setProperty("query", "")
    QTest.qWait(60)
    v.grabWindow().copy(0, 0, 560, 330).save(sys.argv[1])

# The emoji grid: type a name, pick; arrows move across the grid.
emo.metaObject().invokeMethod(emo, "reset")
typed("skull")
if len(sys.argv) > 2:
    QTest.qWait(60)
    v.grabWindow().copy(0, 330, 560, 310).save(sys.argv[2])
keys(Qt.Key_Return)
emo.setProperty("query", "")
QTest.qWait(30)
keys(Qt.Key_Down, Qt.Key_Tab)
sel = emo.property("selected")
cols = emo.property("cols")
assert sel == cols + 1, (sel, cols)
keys(Qt.Key_Escape)

got = root.property("log").toVariant()
want = ["pick 1", "pick 3", "forget 1", "pick 2", "forget all", "close",
        "emoji skull", "close emoji"]
if got != want:
    print("got ", got)
    print("want", want)
    sys.exit(1)
print("pickers answer: search, arrows, pick, forget, forget all, click, grid, Esc")
