"""Use the mark-up tool offscreen the way a person would, on a made-up
screenshot: draw with the quill, a box and an arrow, hide a line under the
veil, write words, crop, take a mark back and put it back, save, and check
the saved picture: its size is the crop's, the veil's blocks are each one
colour, the strokes are on the pixel grid, and the original is untouched.
With a path, also save a picture of the tool on screen.

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-markup.py [shot.png]
"""
import hashlib
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from PySide6.QtCore import QPoint, QSize, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickItem, QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
tmp = Path(tempfile.mkdtemp())
src = tmp / "2026-12-14_01-02-03.png"
W, H = 1280, 720
im = Image.new("RGB", (W, H), (40, 38, 46))
d = ImageDraw.Draw(im)
for y in range(0, H, 40):
    d.rectangle([0, y, W, y + 19], fill=(52, 50, 60))
for i, line in enumerate(["password: hunter2-correct-horse", "the bill is due on Friday", "nothing to see here"]):
    d.text((120, 120 + i * 60), line * 2, fill=(235, 207, 177))
im.save(src)
before = hashlib.sha256(src.read_bytes()).hexdigest()

qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Rectangle {{
    width: 1100; height: 700; color: "#2a2a30"
    property var log: []
    function note(s) {{ log = log.concat([s]) }}
    Markup {{
        id: mk
        objectName: "markup"
        anchors.fill: parent
        barDir: "{pkg / 'bar'}"; animate: false
        file: "{src}"
        onFinished: (path, copy) => note("saved " + path + " " + copy)
        onClosed: note("close")
    }}
}}
'''
h = tmp / "test-markup.qml"
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(1100, 700))
v.show()
v.requestActivate()
QTest.qWaitForWindowExposed(v)
root = v.rootObject()
mk = root.findChild(QQuickItem, "markup")
mk.forceActiveFocus()
QTest.qWait(200)
fails = []


def check(ok, what):
    print(("PASS " if ok else "FAIL ") + what)
    if not ok:
        fails.append(what)


def find(name, item=None):
    item = item or v.contentItem()
    if item.objectName() == name:
        return item
    for c in item.childItems():
        got = find(name, c)
        if got is not None:
            return got
    return None


sheet = find("markup-sheet")
p0 = sheet.mapToScene(sheet.boundingRect().topLeft())
p1 = sheet.mapToScene(sheet.boundingRect().bottomRight())
scale = (p1.x() - p0.x()) / W
check(abs(scale - (p1.y() - p0.y()) / H) < 1e-3 and 0 < scale <= 1, f"the picture fits the screen ({scale:.3f})")


def at(x, y):
    return QPoint(round(p0.x() + x * scale), round(p0.y() + y * scale))


def drag(a, b, steps=8):
    QTest.mousePress(v, Qt.LeftButton, Qt.NoModifier, at(*a))
    for i in range(1, steps + 1):
        t = i / steps
        QTest.mouseMove(v, at(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
        QTest.qWait(5)
    QTest.mouseRelease(v, Qt.LeftButton, Qt.NoModifier, at(*b))
    QTest.qWait(30)


def key(k, mod=Qt.NoModifier):
    QTest.keyClick(v, k, mod)
    QTest.qWait(20)


def marks():
    return int(mk.property("marksCount"))


key(Qt.Key_1)
drag((600, 400), (900, 520))
check(marks() == 1, "the quill draws")
key(Qt.Key_2)
drag((100, 100), (700, 160))
check(marks() == 2, "a box")
key(Qt.Key_3)
drag((1000, 600), (760, 470))
check(marks() == 3, "an arrow")
key(Qt.Key_4)
drag((110, 110), (650, 150))
check(marks() == 4, "the veil")
key(Qt.Key_C)
check(mk.property("ink") == 1, "C picks the next colour")
key(Qt.Key_5)
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, at(150, 300))
QTest.qWait(50)
for ch in "the bill":
    QTest.keyClick(v, ch)
key(Qt.Key_Return)
check(marks() == 5, "words are set with Enter")
key(Qt.Key_Z, Qt.ControlModifier)
check(marks() == 4, "Ctrl+Z takes the words back")
key(Qt.Key_Z, Qt.ControlModifier | Qt.ShiftModifier)
check(marks() == 5, "Ctrl+Shift+Z puts them back")
key(Qt.Key_6)
drag((80, 80), (1080, 620))
check(marks() == 6, "a crop")
# Under fractional scaling the pointer can land a fraction off; the crop
# still snaps to whole pixels of the screenshot.
cr = mk.property("cropRect")
cr = cr.toVariant() if hasattr(cr, "toVariant") else cr
check(all(float(cr[k]).is_integer() for k in "xywh") and abs(cr["w"] - 1000) <= 1 and abs(cr["h"] - 540) <= 1, f"the crop is whole pixels ({cr})")
key(Qt.Key_Escape)
log = list(root.property("log").toVariant())
check(log == [] and mk.property("warned"), "Esc with marks warns first")
if len(sys.argv) > 1:
    QTest.qWait(100)
    v.grabWindow().save(sys.argv[1])
    print("saved", sys.argv[1])
key(Qt.Key_Return)
for _ in range(50):
    QTest.qWait(50)
    log = list(root.property("log").toVariant())
    if log:
        break
out = tmp / "2026-12-14_01-02-03-marked.png"
check(log == [f"saved {out} true"], f"Enter saves and copies ({log})")
check(hashlib.sha256(src.read_bytes()).hexdigest() == before, "the original is untouched")
if out.exists():
    got = np.asarray(Image.open(out).convert("RGB")).astype(int)
    check(got.shape[:2] == (int(cr["h"]), int(cr["w"])), f"the saved picture is the crop, pixel for pixel ({got.shape[1]}x{got.shape[0]})")
    orig = np.asarray(im).astype(int)
    ox, oy = int(cr["x"]), int(cr["y"])
    # The veil covered (110,110)-(650,150), snapped to whole blocks; inside
    # it each block is one colour and the words are gone.
    b = int(mk.property("block"))
    x0 = y0 = (110 // b) * b
    blocks = [got[y0 - oy + b: y0 - oy + 2 * b, x0 - ox + (i + 1) * b: x0 - ox + (i + 2) * b] for i in range(5)]
    check(all(len(np.unique(bl.reshape(-1, 3), axis=0)) == 1 for bl in blocks), f"each veil block is one colour ({b}px)")
    check(not np.array_equal(orig[120:132, 120:640], got[120 - oy:132 - oy, 120 - ox:640 - ox]), "the hidden line isn't in the saved picture")
    # The quill: ember pixels fill whole brush-sized squares on the grid.
    s = int(mk.property("brush"))
    ember = np.all(got == [0xc7, 0x58, 0x2e], axis=2)
    ys, xs = np.nonzero(ember)
    check(len(xs) > 50, "the quill's ember is there")
    full = np.ones_like(ember, bool)
    gx = (np.arange(ember.shape[1]) + ox) // s
    gy = (np.arange(ember.shape[0]) + oy) // s
    cells = {}
    for y, x in zip(ys, xs):
        cells.setdefault((gy[y], gx[x]), 0)
        cells[(gy[y], gx[x])] += 1
    whole = sum(1 for n in cells.values() if n == s * s)
    check(whole >= 0.6 * len(cells), f"strokes sit on the pixel grid ({whole}/{len(cells)} whole squares)")
    Image.open(out).save(tmp / "keep.png")
    print("marked", out)
key(Qt.Key_Escape)
key(Qt.Key_Escape)
print("FAILED" if fails else "ALL PASSED", len(fails))
sys.exit(1 if fails else 0)
