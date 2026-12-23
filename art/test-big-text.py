"""The biggest text size (Look's 150%) in the panels drawn to a fixed size:
no words run past a panel's edge or into its bottom strip. Settings has its
own check in test-settings.py, where its pages scroll instead.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a -s "-screen 0 1400x1000x24" python3 art/test-big-text.py
"""
import sys
from pathlib import Path

from PySide6.QtCore import QObject, QPointF, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
app = QGuiApplication(sys.argv)
fails = []


def outside(p, bottom):
    pw, ph = p.width(), p.height()
    out = []

    def walk(o):
        for c in o.childItems():
            if not c.isVisible() or c.opacity() == 0:
                continue
            if c.inherits("QQuickText") and c.property("text"):
                br = c.mapToItem(p, QPointF(c.width(), c.height()))
                if br.x() > pw + 1 or br.y() > ph - bottom:
                    out.append(c.property("text")[:40])
            walk(c)
    walk(p)
    return out


def load(body):
    Path(qmlfile).write_text(f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Item {{ width: 1400; height: 1000
    {body} }}''')
    v = QQuickView()
    v.setSource(QUrl.fromLocalFile(qmlfile))
    v.resize(1400, 1000)
    v.show()
    QTest.qWait(250)
    return v, v.rootObject().findChild(QObject, "p")


import tempfile
qmlfile = str(Path(tempfile.mkdtemp()) / "big.qml")
for name in ("QuickPanel", "LauncherPanel", "DashboardPanel", "KeysPanel", "NotesPanel", "BusyPanel",
             "CapturePanel", "OverviewPanel", "PickerPanel"):
    v, p = load(f'{name} {{ objectName: "p"; fontScale: 1.5 }}')
    bad = outside(p, -1)
    if bad:
        fails.append(f"{name} at 150%: {bad[:3]}")
    v.close()
v, p = load('WelcomePanel { objectName: "p"; fontScale: 1.5; reveal: 1; animate: false }')
for pg in range(4):
    p.setProperty("page", pg)
    QTest.qWait(80)
    bad = outside(p, 6)
    if bad:
        fails.append(f"Welcome page {pg + 1} at 150%: {bad[:3]}")
v.close()

if fails:
    print("\n".join(fails))
    sys.exit(1)
print("biggest text: quick settings, launcher, dashboard, keys, notes, what's busy, capture, overview, picker and the welcome all stay inside")
