"""The volume, microphone and brightness popup, offscreen: the microphone
says in words whether it's muted and shows no level; volume still fills its
embers. With a path, it saves osd.png there.

    QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-osd.py [/tmp/osd.png]
"""
import sys
from pathlib import Path

from PySide6.QtCore import QSize, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView, QQuickItem

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Rectangle {{
    width: 260; height: 130; color: "#0b0a0e"
    Column {{
        x: 10; y: 10; spacing: 6
        OsdPanel {{ objectName: "vol"; barDir: "{pkg / 'bar'}"; animate: false; kind: "volume"; value: 0.62 }}
        OsdPanel {{ objectName: "off"; barDir: "{pkg / 'bar'}"; animate: false; kind: "mic"; value: 0.8; muted: true }}
        OsdPanel {{ objectName: "on"; barDir: "{pkg / 'bar'}"; animate: false; kind: "mic"; value: 0.8; muted: false }}
    }}
}}
'''
h = Path("/tmp/test-osd.qml")
h.write_text(qml)
app = QGuiApplication(sys.argv)
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str(h)))
if v.errors():
    for e in v.errors():
        print(e.toString())
    sys.exit(1)
v.resize(QSize(260, 130))
v.show()
app.processEvents()


def shown_texts(item):
    out = []
    for c in item.findChildren(QQuickItem):
        t = c.property("text")
        if isinstance(t, str) and t and c.isVisible():
            out.append(t)
    return out


root = v.rootObject()
bad = []
vol, off, on = (root.findChild(QQuickItem, n) for n in ("vol", "off", "on"))
if "62" not in shown_texts(vol) or "microphone on" in shown_texts(vol):
    bad.append("volume: " + repr(shown_texts(vol)))
if shown_texts(off) != ["microphone muted"]:
    bad.append("mic muted: " + repr(shown_texts(off)))
if shown_texts(on) != ["microphone on"]:
    bad.append("mic on: " + repr(shown_texts(on)))
if off.property("lit") != 0 or on.property("lit") != 0 or vol.property("lit") != 10:
    bad.append(f"embers lit: vol {vol.property('lit')}, mic {off.property('lit')}/{on.property('lit')}")
if len(sys.argv) > 1:
    v.grabWindow().save(sys.argv[1])
if bad:
    print("\n".join(bad))
    sys.exit(1)
print("osd: volume fills its embers; the microphone says muted or on, with no level")
