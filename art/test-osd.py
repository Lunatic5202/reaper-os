"""The volume, microphone, brightness and airplane popup, offscreen: the
microphone and airplane mode say in words which way they went and show no level; volume still fills its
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
    width: 260; height: 380; color: "#0b0a0e"
    Column {{
        x: 10; y: 10; spacing: 6
        OsdPanel {{ objectName: "vol"; barDir: "{pkg / 'bar'}"; animate: false; kind: "volume"; value: 0.62 }}
        OsdPanel {{ objectName: "off"; barDir: "{pkg / 'bar'}"; animate: false; kind: "mic"; value: 0.8; muted: true }}
        OsdPanel {{ objectName: "on"; barDir: "{pkg / 'bar'}"; animate: false; kind: "mic"; value: 0.8; muted: false }}
        OsdPanel {{ objectName: "air"; barDir: "{pkg / 'bar'}"; animate: false; kind: "airplane"; value: 0; muted: true }}
        OsdPanel {{ objectName: "ground"; barDir: "{pkg / 'bar'}"; animate: false; kind: "airplane"; value: 0; muted: false }}
        OsdPanel {{ objectName: "padoff"; barDir: "{pkg / 'bar'}"; animate: false; kind: "touchpad"; value: 0; muted: true }}
        OsdPanel {{ objectName: "keys"; barDir: "{pkg / 'bar'}"; animate: false; kind: "keylight"; value: 0.5 }}
        OsdPanel {{ objectName: "held"; barDir: "{pkg / 'bar'}"; animate: false; kind: "rotation"; value: 0; muted: true }}
        OsdPanel {{ objectName: "caps"; barDir: "{pkg / 'bar'}"; animate: false; kind: "caps"; value: 0; muted: false }}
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
v.resize(QSize(260, 380))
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
air, ground = (root.findChild(QQuickItem, n) for n in ("air", "ground"))
if shown_texts(air) != ["airplane mode on"] or shown_texts(ground) != ["airplane mode off"] or air.property("lit") != 0:
    bad.append("airplane: " + repr(shown_texts(air)) + repr(shown_texts(ground)))
padoff = root.findChild(QQuickItem, "padoff")
keys = root.findChild(QQuickItem, "keys")
held = root.findChild(QQuickItem, "held")
caps = root.findChild(QQuickItem, "caps")
if shown_texts(caps) != ["CAPS LOCK ON"]:
    bad.append("caps lock: " + repr(shown_texts(caps)))
if shown_texts(held) != ["rotation locked"]:
    bad.append("rotation: " + repr(shown_texts(held)))
if "50" not in shown_texts(keys) or keys.property("lit") != 8:
    bad.append(f"keyboard light: {shown_texts(keys)!r} lit {keys.property('lit')}")
if shown_texts(padoff) != ["touchpad off"] or padoff.property("lit") != 0:
    bad.append("touchpad: " + repr(shown_texts(padoff)))
if off.property("lit") != 0 or on.property("lit") != 0 or vol.property("lit") != 10:
    bad.append(f"embers lit: vol {vol.property('lit')}, mic {off.property('lit')}/{on.property('lit')}")
if len(sys.argv) > 1:
    v.grabWindow().save(sys.argv[1])
if bad:
    print("\n".join(bad))
    sys.exit(1)
print("osd: volume and the keyboard light fill their embers; the microphone, airplane mode and the touchpad say which way, with no level")
