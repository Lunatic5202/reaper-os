"""Walk the Settings window the way a person would, offscreen: Wi-Fi (join a
locked network, forget a saved one, the switch), Bluetooth (pair, connect,
forget), screens (change the size and zoom, apply, keep or let it go back by
itself), sound (pick the speakers or the mic, louder, quieter, mute, an app's own volume), the mouse
(speed, natural scrolling, tap to click), the keyboard (add a layout by searching, make it first, remove), Look (font,
text size, blackletter titles, back to how it came), Access (pointer size,
less movement, sound effects) and About (the release, looking for updates, just the rice).
With --shots DIR it saves a picture of every page.

    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl xvfb-run -a python3 art/test-settings.py [--shots DIR]
"""
import sys
from pathlib import Path

from PySide6.QtCore import QMetaObject, QObject, QPoint, QPointF, QSize, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
shots = Path(sys.argv[sys.argv.index("--shots") + 1]) if "--shots" in sys.argv else None


def code_rows(n=29):
    import random
    rnd = random.Random(7)
    g = [[rnd.random() < 0.5 for _ in range(n)] for _ in range(n)]
    for oy, ox in ((0, 0), (0, n - 7), (n - 7, 0)):
        for y in range(-1, 8):
            for x in range(-1, 8):
                yy, xx = oy + y, ox + x
                if 0 <= yy < n and 0 <= xx < n:
                    ring = max(abs(y - 3), abs(x - 3))
                    g[yy][xx] = ring != 2 and ring != 4
    return "[" + ", ".join('"' + "".join("1" if b else "0" for b in r) + '"' for r in g) + "]"


code_rows = code_rows(21)
qml = f'''
import QtQuick
import "{(pkg / 'quickshell').as_uri()}"
Item {{
    width: 760; height: 460
    property var log: []
    function note(s) {{ log = log.concat([s]) }}
    // With Wi-Fi off, only the VPNs and a VPN file from Downloads are listed.
    property var wifiNets: []
    function vpnsOnly() {{
        wifiNets = w.nets
        w.nets = [
            {{ key: "vpn\tOffice", vpn: true, active: true, kind: "wireguard", name: "Office" }},
            {{ key: "vpn\tHome VPN", vpn: true, active: false, kind: "vpn", name: "Home VPN" }},
            {{ key: "file\t/home/u/Downloads/laptop.conf", vpnFile: true, kind: "wireguard", path: "/home/u/Downloads/laptop.conf", name: "laptop.conf" }}
        ]
    }}
    function wifiBack() {{ w.nets = wifiNets }}
    Rectangle {{ anchors.fill: parent; color: "#0b0a0d" }}
    SettingsPanel {{
        id: w
        objectName: "settings"
        x: 20; y: 20
        share: "{pkg}"; animate: false
        wifiRadio: "on"
        nets: [
            {{ name: "Graveyard", inUse: true, signal: 82, locked: true, saved: true, enterprise: false }},
            {{ name: "Chapel Guest", inUse: false, signal: 64, locked: false, saved: false, enterprise: false }},
            {{ name: "Crypt 5G", inUse: false, signal: 41, locked: true, saved: false, enterprise: false }},
            {{ name: "Old Cafe", inUse: false, signal: 30, locked: true, saved: true, enterprise: false }},
            {{ name: "University", inUse: false, signal: 55, locked: true, saved: false, enterprise: true }}
        ]
        btPower: "on"
        devices: [
            {{ mac: "AA:BB:CC:DD:EE:01", paired: true, connected: true, kind: "audio-headset", name: "Ember Buds" }},
            {{ mac: "AA:BB:CC:DD:EE:02", paired: true, connected: false, kind: "input-keyboard", name: "MX Keys" }},
            {{ mac: "11:22:33:44:55:77", paired: false, connected: false, kind: "", name: "Bell Speaker" }}
        ]
        monitors: [
            {{ id: 0, mirrorOf: "none", name: "eDP-1", description: "BOE 0x0BCA", width: 2560, height: 1600, refreshRate: 165.0, x: 0, y: 0,
               scale: 1.6, transform: 0, disabled: false, focused: true,
               availableModes: ["2560x1600@165.00Hz", "2560x1600@60.00Hz", "1920x1200@165.00Hz", "1920x1200@60.00Hz"] }},
            {{ id: 1, mirrorOf: "none", name: "HDMI-A-1", description: "Dell Inc. DELL U2720Q", width: 3840, height: 2160, refreshRate: 60.0, x: 1600, y: 0,
               scale: 1.5, transform: 0, disabled: false, focused: false,
               availableModes: ["3840x2160@60.00Hz", "3840x2160@30.00Hz", "2560x1440@59.95Hz", "1920x1080@60.00Hz"] }}
        ]
        layouts: ["us"]
        allLayouts: [["us", "English (US)"], ["de", "German"], ["gb", "English (UK)"], ["in", "Indian"], ["fr", "French"], ["ru", "Russian"]]
        onWifiRadioSet: on => note("radio " + on)
        onWifiScan: note("scan")
        onWifiJoin: (n, pw) => note("join " + n + " pw=" + pw)
        onWifiLeave: n => note("leave " + n)
        onWifiForget: n => note("forget " + n)
        onWifiTerminal: note("terminal")
        onWifiShare: n => {{ note("share " + n); qr = {{ name: n, rows: {code_rows} }} }}
        onHotspotShare: note("hotspotshare")
        onQrClosed: {{ note("qrclosed"); qr = null }}
        onVpnUp: n => note("vpnup " + n)
        onVpnDown: n => note("vpndown " + n)
        onVpnForget: n => note("vpnforget " + n)
        onVpnAdd: p => note("vpnadd " + p)
        onBtPowerSet: on => note("bt " + on)
        onBtScan: note("btscan")
        onBtPair: m => note("pair " + m)
        onBtConnect: m => note("connect " + m)
        onBtDisconnect: m => note("disconnect " + m)
        onBtForget: m => note("btforget " + m)
        onScreenTry: (n, mode, pos, sc, rot, on) => note("try " + [n, mode, pos, sc, rot, on].join(" "))
        onScreenKeep: note("keep")
        onScreenUndo: note("undo")
        onKeyboardSet: l => {{ note("kb " + l.join(",")); layouts = l }}
        outputs: [
            {{ id: 41, name: "Built-in speakers", inUse: true, volume: 0.6, muted: false }},
            {{ id: 52, name: "Raven headphones", inUse: false, volume: 0.35, muted: false, bt: "AA:BB:CC:DD:EE:01" }}
        ]
        btAudio: ({{ "AA:BB:CC:DD:EE:01": "music" }})
        voice: "off"
        onVoiceSet: on => {{ note("voice " + on); voice = on ? "on" : "off" }}
        onSoundBtMode: (a, m) => {{ note("btmode " + a + " " + m); const b = Object.assign({{}}, btAudio); b[a] = m; btAudio = b }}
        inputs: [{{ id: 60, name: "Built-in microphone", inUse: true, volume: 0.8, muted: true }}]
        pointer: ({{ speed: 0, natural: true, tap: true, touchpad: true }})
        onPointerSet: (sp, nat, tap) => {{ note("pointer " + sp + " " + nat + " " + tap); pointer = {{ speed: sp, natural: nat, tap: tap, touchpad: true }} }}
        onPointerHideSet: on => {{ note("hide " + on); pointer = Object.assign({{}}, pointer, {{ hide: on }}) }}
        onTouchpadSet: on => {{ note("touchpad " + on); pointer = Object.assign({{}}, pointer, {{ enabled: on }}) }}
        keys: ({{ repeat: "normal", numlock: false }})
        battery: ({{ battery: true, limitable: true, limit: 100, health: 87, cycles: 312 }})
        onBatteryLimitSet: l => {{ note("battery " + l); battery = Object.assign({{}}, battery, {{ battery: true, limitable: true, limit: l }}) }}
        onIdleSet: (k, m) => {{ note("idle " + k + " " + m); const v = Object.assign({{}}, idle); v[k] = m; idle = v }}
        clock: ({{ zone: "Asia/Kolkata", windows: false }})
        zones: ["America/New_York", "America/Port_of_Spain", "Asia/Kolkata", "Europe/London", "Europe/Paris", "Pacific/Port_Moresby"]
        onZoneSet: z => {{ note("zone " + z); clock = {{ zone: z, windows: clock.windows }} }}
        onWindowsClockSet: on => {{ note("windows " + on); clock = {{ zone: clock.zone, windows: on }} }}
        defaults: [{{ kind: "browser", current: "firefox.desktop", apps: [{{ id: "chromium.desktop", name: "Chromium" }}, {{ id: "firefox.desktop", name: "Firefox" }}] }},
                   {{ kind: "files", current: "thunar.desktop", apps: [{{ id: "thunar.desktop", name: "Thunar File Manager" }}] }},
                   {{ kind: "pdf", current: "", apps: [{{ id: "firefox.desktop", name: "Firefox" }}, {{ id: "org.gnome.Papers.desktop", name: "Papers" }}] }}]
        onAppDefault: (kind, id) => {{
            note("app " + kind + " " + id)
            defaults = defaults.map(d => d.kind === kind ? Object.assign({{}}, d, {{ current: id }}) : d)
        }}
        startupsRead: true
        startups: [{{ id: "discord.desktop", on: true, who: "mine", name: "Discord" }},
                   {{ id: "gnome-keyring-secrets.desktop", on: true, who: "system", name: "Secret Storage Service" }},
                   {{ id: "xdg-user-dirs.desktop", on: false, who: "changed", name: "User folders update" }}]
        installed: [{{ id: "discord.desktop", name: "Discord" }}, {{ id: "steam.desktop", name: "Steam" }},
                    {{ id: "org.keepassxc.KeePassXC.desktop", name: "KeePassXC" }}, {{ id: "nextcloud.desktop", name: "Nextcloud Desktop" }}]
        onStartupSet: (id, on) => {{ note("start " + id + " " + on); startups = startups.map(s => s.id === id ? Object.assign({{}}, s, {{ on: on }}) : s) }}
        onStartupAdd: id => {{ note("startadd " + id); startups = startups.concat([{{ id: id, on: true, who: "mine", name: installed.find(a => a.id === id).name }}]) }}
        onStartupRemove: id => {{ note("startremove " + id); startups = startups.filter(s => s.id !== id) }}
        onKeysSet: (rp, nl) => {{ note("keys " + rp + " " + nl); keys = {{ repeat: rp, numlock: nl }} }}
        onSoundUse: id => note("use " + id)
        onSoundVolume: (id, vol) => note("vol " + id + " " + vol.toFixed(2))
        onSoundMute: (id, m) => note("mute " + id + " " + m)
        onUpdateCheck: note("check")
        onUpdateRun: note("update")
        onForgetMe: note("forget")
        onPasswordChange: (c, nx) => note("password " + c + " " + nx)
        onLookSet: (k, val) => {{
            note("look " + k + " " + val)
            if (k === "screen") {{
                const all = Object.assign({{}}, screenPrefs), o = Object.assign({{}}, all[val[0]] || {{}})
                if (val[2] === "auto" || val[2] === true) delete o[val[1]]; else o[val[1]] = val[2]
                all[val[0]] = o; screenPrefs = all; return
            }}
            const o = Object.assign({{}}, look)
            if (k === "motion") o.reduceMotion = val === "reduced"
            else if (k === "clock") o.clock12 = val === 12
            else o[k] = val
            look = o
        }}
        onAddonSet: (n, on) => {{ note("addon " + n + " " + on); addons = addons.map(a => a.name === n ? Object.assign({{}}, a, {{ on: on }}) : a) }}
        onAddonOpen: n => note("addon open " + n)
        onPrinterDefault: n => {{ note("printer default " + n); printers = printers.map(x => Object.assign({{}}, x, {{ def: x.name === n }})) }}
        onPrinterTest: n => note("printer test " + n)
        onPrinterClear: n => note("printer clear " + n)
        onPrinterPage: u => note("printer page " + u)
        onAddonNew: note("addon new")
        onAddonFolder: note("addon folder")
        onAddonReload: note("addon reload")
        onLookReset: {{ note("look reset"); look = {{ font: "pixel", size: 100, titles: "blackletter", reduceMotion: false, cursor: 24, sounds: look.sounds }} }}
        onSoundsSet: on => {{ note("sounds " + on); look = Object.assign({{}}, look, {{ sounds: on }}) }}
        bond: "The reaper has known you for 41 days. He's glad when you come back."
        about: ({{ name: "Reaper OS", version: "0.1 Ashfall", kind: "os", kernel: "6.18.2-arch1-1",
                   desktop: "Hyprland 0.57.1", shell: "0.32.0-1", up: "2 hours, 14 minutes" }})
        onCloseRequested: note("close")
        Component.onCompleted: forceActiveFocus()
    }}
}}
'''
h = Path("/tmp/test-settings.qml")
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
w = root.findChild(QObject, "settings")
fails = []
n = 0


def want(cond, what):
    if not cond:
        fails.append(what)


def log():
    v_ = root.property("log")
    return v_.toVariant() if hasattr(v_, "toVariant") else list(v_)


def last():
    l_ = log()
    return l_[-1] if l_ else ""


def key(k, mod=Qt.NoModifier):
    QTest.keyClick(v, k, mod)
    QTest.qWait(20)


def typed(s):
    for ch in s:
        QTest.keyClick(v, ch)
    QTest.qWait(20)


def shot(name):
    global n
    if shots:
        shots.mkdir(parents=True, exist_ok=True)
        QTest.qWait(60)
        n += 1
        v.grabWindow().save(str(shots / f"settings-{n:02d}-{name}.png"))


def shown(t):
    """Whether a visible Text in the panel reads t."""
    def walk(o):
        for c in o.childItems():
            yield c
            yield from walk(c)
    return any(it.inherits("QQuickText") and it.property("text") == t and it.isVisible() for it in walk(w))


def names_text(name):
    found = []
    def walk(o):
        for c in o.childItems():
            if c.objectName() == name: found.append(c.property("text"))
            walk(c)
    walk(w)
    return found[0] if found else None


def click_text(t):
    """Click the first visible Text in the panel that reads t."""
    def walk(o):
        for c in o.childItems():
            yield c
            yield from walk(c)
    for it in walk(w):
        if not it.inherits("QQuickText"):
            continue
        if it.property("text") == t and it.property("visible") and it.isVisible():
            p = it.mapToScene(QPointF(it.width() / 2, it.height() / 2))
            QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p.x()), int(p.y())))
            QTest.qWait(30)
            return True
    return False


# -- Wi-Fi --
QTest.qWait(50)
want(w.property("page") == "wifi", "opens on Wi-Fi")
want(w.property("wifiSel") == "Graveyard", "the network in use is picked first")
shot("wifi")
key(Qt.Key_Down)
want(w.property("wifiSel") == "Chapel Guest", "Down moves to the next network")
key(Qt.Key_Return)
want(last() == "join Chapel Guest pw=", "Enter joins an open network")
key(Qt.Key_Down)
want(w.property("wifiSel") == "Crypt 5G", "Down again")
key(Qt.Key_Return)
want(not last().startswith("join Crypt"), "a locked network asks for its password first")
QTest.qWait(60)
want(w.property("editing"), "the list holds still while the password is asked")
typed("bone dust")
want(w.property("password") == "bone dust", "the password goes in its box")
shot("wifi-password")
key(Qt.Key_Return)
want(last() == "join Crypt 5G pw=bone dust", "Enter in the box joins with it")
want(w.property("password") == "", "the password is cleared after")
w.setProperty("busy", "Connecting to Crypt 5G...")
QTest.qWait(30)
want(not click_text("forget") or last() != "forget Old Cafe", "nothing else runs while busy")
shot("wifi-busy")
w.setProperty("busy", "")
w.setProperty("message", "Couldn't join Crypt 5G: wrong password")
w.setProperty("messageBad", True)
key(Qt.Key_Down)
key(Qt.Key_Return)
want(last() == "join Old Cafe pw=", "a saved network joins without a password")
want(click_text("forget"), "a saved network can be forgotten")
want(last() == "forget Old Cafe", "forget")
key(Qt.Key_Down)
want(w.property("wifiSel") == "University", "to the work network")
shot("wifi-enterprise")
key(Qt.Key_Return)
want(last() == "terminal", "a work network sends you to the tool that asks its user name")
key(Qt.Key_Up); key(Qt.Key_Up); key(Qt.Key_Up); key(Qt.Key_Up)
want(w.property("wifiSel") == "Graveyard", "Up goes back to the top")
want(click_text("disconnect"), "the network in use can be left")
want(last() == "leave Graveyard", "leave")
want(click_text("on"), "the Wi-Fi switch")
want(last() == "radio false", "switching Wi-Fi off")
w.setProperty("wifiRadio", "off")
QTest.qWait(30)
shot("wifi-off")
QMetaObject.invokeMethod(root, "vpnsOnly")
QTest.qWait(40)
want(w.property("wifiSel") == "vpn\tOffice", "with Wi-Fi off the first VPN is picked")
want(shown("Wi-Fi is off. Switch it on to see the networks near you.") and shown("VPN, on") and shown("WireGuard file in Downloads"),
     "the note, then the VPNs and the file under it")
shot("wifi-vpn")
n = len(log())
key(Qt.Key_Return)
want(len(log()) == n, "Enter on a VPN that's on does nothing")
want(click_text("switch off"), "a VPN that's on can be switched off")
want(last() == "vpndown Office", "switch off")
key(Qt.Key_Down)
key(Qt.Key_Return)
want(last() == "vpnup Home VPN", "Enter switches a VPN on")
key(Qt.Key_Down)
want(w.property("wifiSel") == "file\t/home/u/Downloads/laptop.conf", "down to the file")
key(Qt.Key_Return)
want(last() == "vpnadd /home/u/Downloads/laptop.conf", "Enter adds the file")
want(click_text("add this VPN"), "the file can be added with a click")
key(Qt.Key_Up); key(Qt.Key_Up)
want(click_text("forget") and last() == "vpnforget Office", "a VPN can be forgotten")
QMetaObject.invokeMethod(root, "wifiBack")
QTest.qWait(30)
w.setProperty("wifiRadio", "on")
w.setProperty("message", "")
w.setProperty("messageBad", False)

# A saved network as a code to join it, and back.
w.setProperty("wifiSel", "Graveyard")
QTest.qWait(30)
want(click_text("share") and last() == "share Graveyard", "a saved network can be shared as a code")
code = root.findChild(QObject, "wifi-code")
img = root.findChild(QObject, "wifi-code-image")
want(code is not None and code.isVisible(), "the code shows")
want(img is not None and img.width() == 29 * code.property("mod") and code.property("mod") >= 2,
     "the code has a quiet edge of four modules, each whole pixels")
want(shown("Graveyard") and not shown("Chapel Guest"), "the network's name, in place of the list")
shot("wifi-code")
n = len(log())
key(Qt.Key_Escape)
want(log()[n:] == ["qrclosed"], "Esc goes back to the networks, not out of Settings")
want(not code.isVisible() and shown("Chapel Guest"), "the list is back")
click_text("share")
want(click_text("back to the networks") and last() == "qrclosed", "back by a click")
click_text("share")
key(Qt.Key_Tab)
want(last() == "qrclosed" and w.property("page") != "wifi", "another page forgets the code")
w.setProperty("page", "wifi")
QTest.qWait(30)
want(not shown("share the hotspot"), "no hotspot link while it's off")
w.setProperty("hotspotOn", True)
QTest.qWait(20)
want(click_text("share the hotspot") and last() == "hotspotshare", "the hotspot can be shared as a code")
w.setProperty("hotspotOn", False)
w.setProperty("wifiSel", "University")
QTest.qWait(20)
want(not shown("share"), "a network that needs a user name has no code")

# -- Bluetooth --
key(Qt.Key_Tab)
want(w.property("page") == "bluetooth", "Tab goes to Bluetooth")
want(w.property("btSel") == "AA:BB:CC:DD:EE:01", "the connected device first")
shot("bluetooth")
key(Qt.Key_Down)
key(Qt.Key_Return)
want(last() == "connect AA:BB:CC:DD:EE:02", "Enter connects a paired device")
key(Qt.Key_Down)
want(click_text("pair"), "a new device can be paired")
want(last() == "pair 11:22:33:44:55:77", "pair")
want(click_text("find new devices"), "looking for new devices")
want(last() == "btscan", "scan")
w.setProperty("btLooking", True)
QTest.qWait(30)
shot("bluetooth-looking")
w.setProperty("btLooking", False)
key(Qt.Key_Up); key(Qt.Key_Up)
want(click_text("forget"), "a paired device can be forgotten")
want(last() == "btforget AA:BB:CC:DD:EE:01", "forget the buds")

# -- Screens --
key(Qt.Key_Tab)
want(w.property("page") == "screens", "Tab goes to screens")
want(w.property("screenSel") == "eDP-1", "the focused screen first")
want(w.property("scaleIndex") == 3, "an odd zoom like 1.6 is kept as a choice")
shot("screens")
key(Qt.Key_Down)
want(w.property("screenSel") == "HDMI-A-1", "Down picks the next screen")
want(w.property("modeIndex") == 0, "its mode is the one it runs")
click_text(">")                                     # size
want(w.property("screenDirty"), "changing something marks it")
want(click_text("apply"), "apply")
want(last() == "try HDMI-A-1 3840x2160@30 1600x0 1.5 0 true", "apply tries the new mode where the screen already is: " + last())
w.setProperty("screenState", "confirm")
QTest.qWait(30)
shot("screens-confirm")
key(Qt.Key_Return)
want(last() == "keep", "Enter keeps it")
w.setProperty("screenState", "")
# Let it go back by itself.
w.setProperty("screenSel", "eDP-1")
QTest.qWait(30)
want(not w.property("screenDirty"), "picking another screen starts clean")
w.setProperty("scaleIndex", 0)
w.setProperty("screenDirty", True)
QTest.qWait(10)
key(Qt.Key_Return)
want(last().startswith("try eDP-1 2560x1600@165 0x0 1 0"), "Enter applies: " + last())
w.setProperty("screenState", "confirm")
QTest.qWait(30)
w.setProperty("confirmLeft", 1)
QTest.qWait(1150)
want(last() == "undo", "it goes back by itself when nobody keeps it")
w.setProperty("screenState", "")
# The same picture as the laptop, for a projector.
w.setProperty("screenSel", "HDMI-A-1")
QTest.qWait(30)
pl = [p_[0] for p_ in w.property("places").toVariant()] if hasattr(w.property("places"), "toVariant") else [p_[0] for p_ in w.property("places")]
want(pl[-1] == "same picture as the laptop's", "a screen can show the laptop's picture: " + str(pl))
w.setProperty("placeIndex", len(pl) - 1)
w.setProperty("screenDirty", True)
QTest.qWait(30)
want(shown("same picture as the laptop's"), "and says so")
shot("screens-mirror")
key(Qt.Key_Return)
want(last().startswith("try HDMI-A-1 3840x2160@60 mirror:eDP-1 "), "Enter mirrors it: " + last())
mons = w.property("monitors").toVariant() if hasattr(w.property("monitors"), "toVariant") else w.property("monitors")
mons = [dict(m_) for m_ in mons]
mons[1]["mirrorOf"] = "0"
w.setProperty("monitors", mons)
w.setProperty("screenSel", "eDP-1")
QTest.qWait(30)
pl = [p_[0] for p_ in (w.property("places").toVariant() if hasattr(w.property("places"), "toVariant") else w.property("places"))]
want(not any(x.startswith("same picture") for x in pl), "the laptop can't show a screen that's showing it: " + str(pl))
w.setProperty("screenSel", "HDMI-A-1")
QTest.qWait(30)
pv = w.property("place"); pv = pv.toVariant() if hasattr(pv, "toVariant") else pv
want(pv[1] == "mirror:eDP-1", "a mirrored screen opens on its mirror: " + str(pv))
mons[1]["mirrorOf"] = "none"
w.setProperty("monitors", mons)
w.setProperty("screenState", "")
QTest.qWait(30)
# Each screen's own bar, hour and season, saved at once.
w.setProperty("screenSel", "HDMI-A-1")
QTest.qWait(30)
def press(name, x=None):
    o = root.findChild(QObject, name)
    want(o is not None and o.isVisible(), name + " is shown")
    p_ = o.mapToScene(QPointF(o.width() - 13 if x is None else x, o.height() / 2))
    QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p_.x()), int(p_.y())))
    QTest.qWait(30)
press("screen-bar-toggle", 4)
want(last() == "look screen HDMI-A-1,bar,false", "the bar can leave a screen: " + last())
want(not w.property("screenBarOn"), "and the switch shows it off")
press("screen-reaper-toggle", 4)
want(last() == "look screen HDMI-A-1,reaper,false", "the reaper can leave a screen: " + last())
want(not w.property("screenReaperOn"), "and his switch shows it off")
press("screen-time")
want(last() == "look screen HDMI-A-1,time,night", "a screen can keep one hour: " + last())
press("screen-time"); press("screen-time")
want(last() == "look screen HDMI-A-1,time,day", "steps on to day: " + last())
press("screen-season", (52 + 6) * w.property("k"))
want(last() == "look screen HDMI-A-1,season,winter", "and its own season, stepping back from like the rest: " + last())
shot("screens-own")
w.setProperty("screenSel", "eDP-1")
QTest.qWait(30)
want(w.property("screenBarOn") and w.property("screenTimeIndex") == 0, "the other screen keeps its own")

# -- Sound --
key(Qt.Key_Tab)
want(w.property("page") == "sound", "Tab goes to sound")
want(click_text("Raven headphones"), "the headphones can be picked")
QTest.qWait(30)
shot("sound")
want(click_text("use this"), "use this")
want(last() == "use 52", "use this moves the sound: " + last())
want(click_text("louder"), "louder")
want(last() == "vol 52 0.40", "louder goes up a step: " + last())
want(click_text("quieter"), "quieter")
want(last() == "vol 52 0.30", "quieter goes down a step: " + last())
# A Bluetooth headset: music (best sound, no mic) or calls (mic on).
want(shown("35%  for music"), "the headset says it's set for music")
want(click_text("for calls"), "for calls")
want(last() == "btmode AA:BB:CC:DD:EE:01 calls", "switches the headset to calls: " + last())
QTest.qWait(30)
want(shown("for music") and shown("35%  for calls, mic on"), "then says so, and offers music back")
shot("sound-headset")
want(click_text("for music") and last() == "btmode AA:BB:CC:DD:EE:01 music", "and back to music: " + last())
# Noise and echo out of the microphone.
press("voice-toggle", 4)
want(last() == "voice true", "clean up my voice switches on: " + last())
shot("sound-voice")
press("voice-toggle", 4)
want(last() == "voice false", "and off: " + last())
w.setProperty("voice", "none")
QTest.qWait(30)
want(not shown("clean up my voice: keyboard, fans and echo taken out"), "no switch when it isn't installed")
w.setProperty("voice", "off")
key(Qt.Key_Down)
want(w.property("soundSel") == 60, "Down walks on to the microphone")
key(Qt.Key_Return)
want(last() == "mute 60 false", "Enter on the mic in use unmutes it: " + last())
key(Qt.Key_Up)
key(Qt.Key_Return)
want(last() == "use 52", "Enter on one not in use uses it: " + last())
# Apps playing now: their own volume, between the speakers and the mics.
w.setProperty("soundApps", [{"id": 90, "name": "Firefox", "app": True, "inUse": False, "volume": 0.5, "muted": False}])
QTest.qWait(30)
shot("sound-apps")
want(click_text("Playing now") and click_text("Firefox"), "an app playing shows under Playing now")
want(w.property("soundSel") == 90 and not shown("use this"), "an app is picked, and has no use this")
want(click_text("quieter"), "the app can go quieter")
want(last() == "vol 90 0.45", "only the app's own volume changes: " + last())
key(Qt.Key_Return)
want(last() == "mute 90 true", "Enter on an app mutes it, never moves the speakers: " + last())
key(Qt.Key_Down)
want(w.property("soundSel") == 60, "Down walks from the app on to the microphone")
w.setProperty("soundApps", [])
w.setProperty("outputs", [])
w.setProperty("inputs", [])
QTest.qWait(30)
shot("sound-none")
want(click_text("Nothing to play sound on.") and click_text("No microphone found."), "says when there's nothing")

# -- Mouse --
key(Qt.Key_Tab)
want(w.property("page") == "mouse", "Tab goes to the mouse")
want(click_text("as it comes"), "the speed starts in the middle")
shot("mouse")
key(Qt.Key_Right)
want(last() == "pointer 0.25 true true", "Right speeds it up: " + last())
key(Qt.Key_Left)
key(Qt.Key_Left)
want(last() == "pointer -0.25 true true", "Left slows it: " + last())
want(click_text("<"), "the speed's left arrow")
want(last() == "pointer -0.5 true true", "the arrow slows it: " + last())
want(click_text("a little slow") or click_text("slow"), "the speed in words")
mp = root.findChild(QObject, "natural-toggle")
want(mp is not None, "a natural scrolling switch")
want(click_text("tap to click"), "tap to click is there")
toggles = []
def walk_t(o):
    for c in o.childItems():
        if c.objectName() in ("natural-toggle", "tap-toggle"): toggles.append(c)
        walk_t(c)
walk_t(w)
for tg in sorted(toggles, key=lambda c: c.objectName()):
    p = tg.mapToScene(QPointF(tg.width() / 4, tg.height() / 2)).toPoint()
    QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, p)
    QTest.qWait(20)
want(root.property("log").toVariant()[-2:] == ["pointer -0.5 false true", "pointer -0.5 false false"],
     "the switches flip natural scrolling and tapping: " + str(root.property("log").toVariant()[-2:]))
hd = root.findChild(QObject, "hide-toggle")
for want_on in (True, False):
    p = hd.mapToScene(QPointF(hd.width() / 4, hd.height() / 2)).toPoint()
    QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, p)
    QTest.qWait(30)
    want(last() == "hide " + ("true" if want_on else "false"), "the pointer hides while typing, and stops: " + last())
want(click_text("hide the pointer while you type"), "says what the switch does")
pt = root.findChild(QObject, "pad-toggle")
want(pt is not None and pt.isVisible(), "a switch for the touchpad itself")
for want_on in (False, True):
    p = pt.mapToScene(QPointF(pt.width() / 4, pt.height() / 2)).toPoint()
    QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, p)
    QTest.qWait(30)
    want(last() == "touchpad " + ("true" if want_on else "false"), "the touchpad off, and on again: " + last())
shot("mouse-touchpad-off")
w.setProperty("pointer", {"speed": 0, "natural": True, "tap": True, "touchpad": False})
QTest.qWait(30)
want(not pt.isVisible(), "no touchpad switch without a touchpad")
shot("mouse-no-touchpad")
want(click_text("No touchpad on this computer. These apply if you plug one in."), "says there's no touchpad")

# -- Keyboard --
key(Qt.Key_Tab)
want(w.property("page") == "keyboard", "Tab goes to the keyboard")
shot("keyboard")
want(click_text("add a layout..."), "the add box")
typed("ger")
QTest.qWait(30)
shot("keyboard-search")
want(not shown("repeats as usual"), "typing settings step aside while searching")
key(Qt.Key_Return)
want(last() == "kb us,de", "Enter adds the first match: " + last())
want(click_text("add a layout..."), "the add box again")
typed("Indian")
want(click_text("Indian"), "a match can be clicked")
want(last() == "kb us,de,in", "clicking adds it")
key(Qt.Key_Escape)                                  # out of the box
key(Qt.Key_Down)
want(click_text("make it first"), "make it first")
want(last() == "kb de,us,in", "German first: " + last())
shot("keyboard-three")
# Typing: how fast a held key repeats, and Num Lock at sign-in, under the layouts.
want(shown("repeats as usual"), "a held key repeats as usual at first")
rs = root.findChild(QObject, "repeat-stepper")
want(rs is not None, "a held key stepper")
pr = rs.mapToScene(QPointF(rs.width() - 6 * w.property("k") - 2, rs.height() / 2)).toPoint()
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, pr)
QTest.qWait(30)
want(last() == "keys fast false", "the right arrow makes it quicker: " + last())
want(shown("repeats quickly"), "and says so")
nt = root.findChild(QObject, "numlock-toggle")
pn = nt.mapToScene(QPointF(nt.width() / 4, nt.height() / 2)).toPoint()
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, pn)
QTest.qWait(30)
want(last() == "keys fast true", "the switch turns Num Lock on: " + last())
bottom = nt.mapToScene(QPointF(0, nt.height())).y()
want(bottom <= v.height() - 8, "typing fits under three layouts: %d of %d" % (bottom, v.height()))
shot("keyboard-typing")
want(click_text("remove"), "remove")
want(last() == "kb us,in", "the first one removed: " + last())
# -- Printers --
key(Qt.Key_Tab)
want(w.property("page") == "printers", "Tab goes to Printers")
want(shown("Looking for printers..."), "looking before the first read")
w.setProperty("printing", "none")
QTest.qWait(30)
want(shown("Printing isn't installed. With CUPS, Avahi and ipp-usb, printers on your network or plugged in show up here by themselves."), "no CUPS says so")
w.setProperty("printing", "on")
QTest.qWait(30)
shot("printers-none")
want(shown("No printers yet. One on the same network shows up here by itself, and so does one plugged in by USB and switched on."), "none found says where they come from")
want(click_text("add one by its address") and last() == "printer page http://localhost:631/admin", "adding one by hand opens CUPS's page: " + last())
w.setProperty("printers", [
    {"name": "HP_ENVY_6000", "def": False, "state": "ready", "via": "network", "jobs": 2, "page": "http://HP0A1B2C.local/", "info": "HP ENVY 6000 series"},
    {"name": "Brother_HL", "def": True, "state": "paused", "via": "usb", "jobs": 0, "page": "", "info": "Brother HL-L2350DW"}])
QTest.qWait(30)
want(w.property("printerSel") == "Brother_HL", "the one that's yours is picked first")
want(shown("yours, paused"), "yours and paused, on its row")
want(shown("Brother HL-L2350DW, plugged in by USB. It's paused: switch it off and on, then clear what's waiting."), "what a paused one needs")
key(Qt.Key_Up)
want(w.property("printerSel") == "HP_ENVY_6000", "Up picks the other")
want(shown("ready, 2 waiting") and shown("HP ENVY 6000 series, on the network"), "its jobs and where it is")
shot("printers")
want(click_text("clear 2 waiting") and last() == "printer clear HP_ENVY_6000", "clearing its queue: " + last())
want(click_text("test page") and last() == "printer test HP_ENVY_6000", "a test page: " + last())
want(click_text("ink and paper") and last() == "printer page http://HP0A1B2C.local/", "its own page: " + last())
key(Qt.Key_Return)
want(last() == "printer default HP_ENVY_6000", "Enter makes it yours: " + last())
QTest.qWait(30)
want(shown("yours, ready, 2 waiting") and not shown("make it yours"), "now it's yours, and it doesn't offer that again")
# -- Power --
key(Qt.Key_Tab)
want(w.property("page") == "power", "Tab goes to Power")
want(shown("full"), "charges full at first")
shot("power")
key(Qt.Key_Right)
want(last() == "battery 80", "Right keeps it at 80%: " + last())
want(shown("80%, lasts longer"), "and says so")
key(Qt.Key_Right)
want(last() == "battery 60", "then 60%: " + last())
key(Qt.Key_Right)
want(last() == "battery 60", "and no lower")
shot("power-60")
key(Qt.Key_Left); key(Qt.Key_Left)
want(last() == "battery 100", "Left goes back to full: " + last())
want(shown("Health: it holds 87% of what it did new, after 312 charges."), "the battery's health in words")
w.setProperty("battery", {"battery": True, "limitable": False, "limit": 100, "health": -1, "cycles": -1})
QTest.qWait(30)
key(Qt.Key_Right)
want(last() == "battery 100", "a battery that can't be limited isn't asked")
want(shown("This laptop doesn't let its charge be limited."), "and says why")
want(shown("after 10 min") and shown("after 15 min") and shown("on battery, 20 min") and shown("never plugged in"), "the idle times as they are")
key(Qt.Key_Down)
want(w.property("powerSel") == "lock", "Down picks the lock row")
key(Qt.Key_Right)
want(last() == "idle lock 15", "Right waits longer to lock: " + last())
key(Qt.Key_Left); key(Qt.Key_Left)
want(last() == "idle lock 5" and shown("after 5 min"), "Left waits less: " + last())
key(Qt.Key_Down); key(Qt.Key_Down)
for _ in range(9):
    key(Qt.Key_Right)
want(last() == "idle sleep 0" and shown("never on battery"), "sleep on battery can be never: " + last())
key(Qt.Key_Down); key(Qt.Key_Down)
want(w.property("powerSel") == "plugged", "and no further than the last row")
key(Qt.Key_Left)
want(last() == "idle plugged 120" and shown("plugged in, 2 hours"), "sleep plugged in after two hours: " + last())
shot("power-idle")
w.setProperty("idle", {"lock": 10, "off": 15, "sleep": 20, "plugged": 0, "own": True})
QTest.qWait(30)
before = len(log())
key(Qt.Key_Left)
want(len(log()) == before and shown("Your own hypridle.conf decides these, so they're greyed out here."), "your own hypridle.conf is left alone")
w.setProperty("idle", {"lock": 10, "off": 15, "sleep": 20, "plugged": 0, "own": False})
w.setProperty("battery", {"battery": False, "limitable": False, "limit": 100})
QTest.qWait(30)
want(shown("No battery in this computer.") and not shown("full"), "a desktop has nothing to set")
want(not shown("on battery") and w.property("powerSel") == "plugged", "a desktop has one sleep")
key(Qt.Key_Left)
want(last() == "idle plugged 120" and shown("after 2 hours"), "a desktop can sleep too: " + last())
shot("power-desktop")
rt = root.findChild(QObject, "resume-toggle")
pr = rt.mapToScene(QPointF(rt.width() / 4, rt.height() / 2)).toPoint()
want(shown("offer to open the last session's apps again"), "the offer to reopen apps has a switch")
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, pr)
QTest.qWait(30)
want(last() == "look resume false", "the switch turns the offer off: " + last())
# -- Time --
key(Qt.Key_Tab)
want(w.property("page") == "time", "Tab goes to Time")
want(shown("Kolkata") and shown("Asia"), "the time zone now, by its city")
shot("time")
want(click_text("move to another time zone..."), "the time zone box")
typed("zzq")
want(shown("No time zone called that. Try a big city near you."), "says when nothing matches")
want(not shown("Windows on this computer too"), "the clock switches step aside while searching")
for _ in range(3):
    key(Qt.Key_Backspace)
typed("port")
QTest.qWait(30)
want(shown("Port of Spain") and shown("Port Moresby"), "zones with spaces in their names, found by part of them")
shot("time-search")
key(Qt.Key_Return)
want(last() == "zone America/Port_of_Spain", "Enter takes the city that starts with it: " + last())
want(shown("Port of Spain") and shown("America"), "and shows it as the time zone now")
want(click_text("move to another time zone..."), "the time zone box again")
typed("paris")
want(click_text("Paris"), "a match can be clicked")
want(last() == "zone Europe/Paris", "clicking moves the clock there: " + last())
key(Qt.Key_Escape)
ct = root.findChild(QObject, "clock12-toggle")
pc = ct.mapToScene(QPointF(ct.width() / 4, ct.height() / 2)).toPoint()
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, pc)
QTest.qWait(30)
want(last() == "look clock 12", "the switch picks a 12-hour clock: " + last())
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, pc)
QTest.qWait(30)
want(last() == "look clock 24", "and back to 24 hours: " + last())
nt = root.findChild(QObject, "nights-toggle")
pn = nt.mapToScene(QPointF(nt.width() / 4, nt.height() / 2)).toPoint()
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, pn)
QTest.qWait(30)
want(last() == "look nights true", "the switch makes every night quiet: " + last())
want(shown("quiet 23:00 to 07:00: only urgent notices"), "says which hours")
wt = root.findChild(QObject, "windows-toggle")
pw = wt.mapToScene(QPointF(wt.width() / 4, wt.height() / 2)).toPoint()
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, pw)
QTest.qWait(30)
want(last() == "windows true", "the Windows switch: " + last())
want(shown("On keeps the clock right in both when you switch between them."), "says what it does")
shot("time-windows")
# Fourteen tabs, the last still clear of the reaper under them.
tabs = [it for it in (lambda o: (lambda f: f(f, o))(lambda f, o: [x for c in o.childItems() for x in [c] + f(f, c)]))(w)
        if it.inherits("QQuickText") and it.property("text") == "About"]
want(tabs, "an About tab")
if tabs:
    a = tabs[0].mapToScene(QPointF(0, tabs[0].height())).y()
    top = w.mapToScene(QPointF(0, (214 - 72) * w.property("k"))).y()
    want(a <= top, "the last tab clears him: %d over %d" % (a, top))
# -- Apps --
key(Qt.Key_Tab)
want(w.property("page") == "apps", "Tab goes to Apps")
shot("apps")
want(shown("Firefox") and shown("Thunar File Manager") and shown("none set"), "each kind shows the app set now, or none")
want(shown("web") and shown("folders") and shown("PDFs"), "each kind by its everyday name")
key(Qt.Key_Right)
want(last() == "app browser chromium.desktop", "Right picks the next browser, round the list: " + last())
key(Qt.Key_Left)
want(last() == "app browser firefox.desktop", "Left goes back: " + last())
before = len(log())
key(Qt.Key_Down)
key(Qt.Key_Right)
after = len(log())
want(after == before, "one app for folders: nothing to step to")
key(Qt.Key_Down)
key(Qt.Key_Right)
want(last() == "app pdf firefox.desktop", "none set steps to the first: " + last())
# What starts when you sign in, the page's other half.
want(click_text("what starts when you sign in"), "a link to what starts")
want(w.property("appsView") == "start", "the link shows what starts")
want(shown("Discord") and shown("Secret Storage Service") and shown("User folders update"), "each app that starts, by name")
want(shown("came with it") and shown("came with it, changed") and shown("remove"), "whose each is")
want(shown("These start by themselves when you sign in. A change counts from the next sign-in."), "says when a change counts")
shot("apps-startup")
key(Qt.Key_Down)
key(Qt.Key_Return)
want(last() == "start gnome-keyring-secrets.desktop false", "Enter switches the picked one off: " + last())
tg = next((it for it in (lambda o: (lambda f: f(f, o))(lambda f, o: [x for c in o.childItems() for x in [c] + f(f, c)]))(w)
           if it.objectName() == "start-toggle-xdg-user-dirs.desktop"), None)
want(tg is not None, "a switch for each")
if tg:
    p_ = tg.mapToScene(QPointF(tg.width() / 4, tg.height() / 2))
    QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p_.x()), int(p_.y())))
    QTest.qWait(30)
    want(last() == "start xdg-user-dirs.desktop true", "its switch turns it on: " + last())
want(click_text("remove"), "remove one you added")
want(last() == "startremove discord.desktop", "removed: " + last())
sf = root.findChild(QObject, "start-field")
p_ = sf.mapToScene(QPointF(sf.width() / 2, sf.height() / 2))
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p_.x()), int(p_.y())))
QTest.qWait(30)
typed("st")
want(shown("Steam") and not shown("KeePassXC"), "typing finds apps by name")
shot("apps-startup-add")
want(click_text("start it too"), "a link to add it")
want(last() == "startadd steam.desktop", "Steam starts too: " + last())
typed("nextc")
key(Qt.Key_Return)
want(last() == "startadd nextcloud.desktop", "Enter adds the first found: " + last())
key(Qt.Key_Escape)
want(click_text("what opens your files"), "back to what opens files")
want(w.property("appsView") == "open" and shown("Firefox"), "the default apps again")
# -- Look --
key(Qt.Key_Tab)
want(w.property("page") == "look", "Tab goes to Look")
shot("look")
key(Qt.Key_Right)
want(last() == "look font blackletter", "Right picks the next font: " + last())
key(Qt.Key_Left)
key(Qt.Key_Left)
want(last() == "look font terminal", "Left goes round to the last font: " + last())
key(Qt.Key_Right)
key(Qt.Key_Right)
key(Qt.Key_Right)
want(last() == "look font clear", "three along is Clear: " + last())
titles = [c for c in [root.findChild(QObject, "titles-toggle")] if c][0]
p_ = titles.mapToScene(QPointF(4, titles.height() / 2))
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p_.x()), int(p_.y())))
QTest.qWait(30)
want(last() == "look titles plain", "the switch sets plain titles: " + last())
sea = root.findChild(QObject, "season-stepper")
p_ = sea.mapToScene(QPointF(sea.width() - 13, sea.height() / 2))
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p_.x()), int(p_.y())))
QTest.qWait(30)
want(last() == "look season spring", "the season steps from by the month to spring: " + last())
apps = root.findChild(QObject, "apps-toggle")
p_ = apps.mapToScene(QPointF(4, apps.height() / 2))
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p_.x()), int(p_.y())))
QTest.qWait(30)
want(last() == "look apps false", "the apps switch turns app colours off: " + last())
wx = root.findChild(QObject, "weather-toggle")
p_ = wx.mapToScene(QPointF(4, wx.height() / 2))
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p_.x()), int(p_.y())))
QTest.qWait(30)
want(last() == "look weather false", "the weather switch keeps the weather out of the graveyard: " + last())
shot("look-clear")
want(click_text("back to how it came"), "back to how it came")
want(last() == "look reset", "it goes back: " + last())

# -- Access --
key(Qt.Key_Tab)
want(w.property("page") == "access", "Tab goes to Access")
key(Qt.Key_Right)
want(last() == "look size 115", "Right makes the text bigger: " + last())
key(Qt.Key_Left)
key(Qt.Key_Left)
want(last() == "look size 90", "Left makes it smaller: " + last())
for name, want_note in (("motion-toggle", "look motion reduced"), ("sounds-toggle", "sounds true")):
    t_ = root.findChild(QObject, name)
    p_ = t_.mapToScene(QPointF(4, t_.height() / 2))
    QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p_.x()), int(p_.y())))
    QTest.qWait(30)
    want(last() == want_note, name + ": " + last())
cur = root.findChild(QObject, "cursor-stepper")
p_ = cur.mapToScene(QPointF(cur.width() - 13, cur.height() / 2))
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p_.x()), int(p_.y())))
QTest.qWait(30)
want(last() == "look cursor 48", "a bigger pointer: " + last())
shot("access")

# -- Add-ons --
key(Qt.Key_Tab)
want(w.property("page") == "addons", "Tab goes to Add-ons")
QTest.qWait(30)
shot("addons-none")
want(click_text("start one from the example"), "start one from the example")
want(last() == "addon new", "it asks for a new one: " + last())
want(click_text("open the folder") and last() == "addon folder", "open the folder")
w.setProperty("addons", [{"name": "moon", "bar": True, "panel": True, "on": True, "about": "The moon's phase in the bar; a click shows when it's next full."},
                         {"name": "uptime", "bar": True, "panel": False, "on": False, "about": ""}])
QTest.qWait(30)
want(w.property("addonSel") == "moon", "the first add-on is picked")
want(click_text("show its panel") and last() == "addon open moon", "show its panel")
shot("addons")
def item_named(o, name):
    for c in o.childItems():
        if c.objectName() == name:
            return c
        f = item_named(c, name)
        if f is not None:
            return f
    return None
t_ = item_named(w, "addon-toggle-moon")
p_ = t_.mapToScene(QPointF(4, t_.height() / 2))
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, QPoint(int(p_.x()), int(p_.y())))
QTest.qWait(30)
want(last() == "addon moon false", "its switch turns it off: " + last())
key(Qt.Key_Down)
want(w.property("addonSel") == "uptime", "Down picks the next")
key(Qt.Key_Return)
want(last() == "addon uptime true", "Enter turns it on: " + last())

key(Qt.Key_Tab)
want(w.property("page") == "about", "Tab goes to About")
shot("about")
key(Qt.Key_Return)
want(last() == "check", "Enter looks for updates: " + last())
w.setProperty("updState", "looking")
key(Qt.Key_Return)
want(last() == "check", "no second look while one runs")
w.setProperty("updList", ["reaper-os-desktop 0.31.0-1 0.32.0-1", "deathreaper 1.2-1 1.3-1"])
w.setProperty("updState", "some")
QTest.qWait(30)
shot("about-updates")
want(click_text("update now"), "update now")
want(last() == "update", "update now runs the update: " + last())
w.setProperty("updOthers", {"arch": 14, "firmware": 1})
w.setProperty("updState", "others")
QTest.qWait(30)
shot("about-others")
want(names_text("about-updates") == "You have the newest Reaper OS. Arch has 14 updates, and a firmware update is out.",
     "Arch's own updates and firmware, when Reaper OS is current: " + names_text("about-updates"))
key(Qt.Key_Return)
want(last() == "update", "Enter takes them: " + last())
w.setProperty("updState", "none")
QTest.qWait(30)
want(click_text("look again"), "look again")
want(last() == "check", "look again looks: " + last())
w.setProperty("about", {"name": "Fedora Linux", "version": "42 Workstation Edition", "kind": "rice",
                        "kernel": "6.17.1", "desktop": "Hyprland 0.57.1", "shell": "0.32.0-1", "up": "5 minutes"})
QTest.qWait(30)
shot("about-rice")
names = {}
def walk(o):
    for c in o.childItems():
        if c.objectName(): names[c.objectName()] = c
        walk(c)
walk(w)
want(names["about-name"].property("text") == "THE RICE" and names["about-version"].property("text") == "ON Fedora Linux",
     "just the rice says so, and on what")
want("41 days" in names["about-bond"].property("text"), "how long the reaper has known you")
want(click_text("make him forget you"), "make him forget you")
want(last() != "forget" and "Sure?" in names["about-bond"].property("text"), "it asks first")
shot("about-forget")
want(click_text("keep it"), "keep it")
want(last() != "forget" and "41 days" in names["about-bond"].property("text"), "keep it keeps it")
want(click_text("make him forget you") and click_text("yes, start over"), "start over")
want(last() == "forget", "he forgets only once you're sure: " + last())
# Your password: the current one, then the new one twice, never kept.
def field_input(name):
    def walk(o):
        for c in o.childItems():
            if c.inherits("QQuickTextInput"): return c
            r = walk(c)
            if r: return r
    return walk(names[name])
want(click_text("change your password"), "change your password")
want(not names["about-bond"].isVisible(), "the bond steps aside for the fields")
want(field_input("about-pw-current").hasActiveFocus(), "the current password takes the keys")
typed("old pw")
key(Qt.Key_Tab)
want(w.property("page") == "about" and field_input("about-pw-new").hasActiveFocus(),
     "Tab goes to the next field, not the next page")
typed("new pw")
key(Qt.Key_Tab)
typed("new px")
key(Qt.Key_Return)
want(not last().startswith("password") and "don't match" in names_text("about-password"),
     "two new ones that differ are caught first: " + names_text("about-password"))
want(names["about-pw-again"].property("text") == "", "and the second is cleared to type again")
shot("about-password")
typed("new pw")
key(Qt.Key_Return)
want(last() == "password old pw new pw", "it asks with the current and the new one: " + last())
QMetaObject.invokeMethod(w, "passwordDone")
QTest.qWait(30)
want(names["about-pw-current"].property("text") == "" and names["about-pw-new"].property("text") == ""
     and not w.property("pwOpen") and names["about-bond"].isVisible(), "done: nothing typed stays, the bond is back")
want(click_text("change your password") and click_text("keep the old one") and not w.property("pwOpen"),
     "keep the old one closes it")
key(Qt.Key_Tab)
want(w.property("page") == "wifi", "Tab wraps round to Wi-Fi")
key(Qt.Key_Backtab)
want(w.property("page") == "about", "Shift+Tab goes back")

# No Wi-Fi, no Bluetooth.
w.setProperty("wifiRadio", "none")
w.setProperty("btPower", "none")
w.setProperty("page", "wifi")
QTest.qWait(30)
shot("no-wifi")

# The biggest text: nothing runs past the right edge, and a page too long
# for the window scrolls with the wheel, with a bar to show it.
w.setProperty("fontScale", 1.5)
scroll = root.findChild(QObject, "page-scroll")
bar = root.findChild(QObject, "page-scrollbar")
right = w.mapToScene(QPointF((w.property("tx") + w.property("tw")) * w.property("k"), 0)).x()
def widest(o):
    m = 0
    for c in o.childItems():
        if c.isVisible():
            if c.inherits("QQuickText") and c.property("text") and c.property("text") != "esc":
                m = max(m, c.mapToScene(QPointF(c.width(), 0)).x())
            m = max(m, widest(c))
    return m
for pg in ("mouse", "time", "power", "access", "about"):
    w.setProperty("page", pg)
    QTest.qWait(40)
    want(widest(w) <= right + 2, "big text stays inside on " + pg + ": %d of %d" % (widest(w), right))
want(scroll.property("overflows") and bar.isVisible(), "About runs long at the biggest text, and the bar shows")
p_ = scroll.mapToScene(QPointF(40, 40))
QTest.qWait(20)
from PySide6.QtGui import QWheelEvent
ev = QWheelEvent(QPointF(p_), QPointF(p_), QPoint(0, 0), QPoint(0, -240), Qt.NoButton, Qt.NoModifier, Qt.NoScrollPhase, False)
QGuiApplication.sendEvent(v, ev)
QTest.qWait(40)
want(scroll.property("contentY") > 0, "the wheel scrolls it: %s" % scroll.property("contentY"))
shot("about-big")
key(Qt.Key_PageUp)
want(scroll.property("contentY") == 0, "Page Up goes back to the top")
key(Qt.Key_PageDown)
want(scroll.property("contentY") > 0, "Page Down scrolls it too")
w.setProperty("page", "wifi")
QTest.qWait(30)
want(scroll.property("contentY") == 0, "another page starts at its top")
w.setProperty("fontScale", 1)
QTest.qWait(30)
want(not bar.isVisible(), "at the usual size, no bar")
key(Qt.Key_Escape)
want(last() == "close", "Esc closes it")

if fails:
    print("\n".join(fails))
    sys.exit(1)
print("settings: Wi-Fi join, password, forget, work networks, VPNs on and off, a VPN file added; Bluetooth pair, connect, forget; screens apply, keep, go back by itself, mirror; sound pick, louder, quieter, mute; mouse speed, touchpad and hiding while typing; keyboard add, first, remove, held keys and Num Lock; how full the battery charges; time zone, 12-hour clock and Windows; default apps and what starts at sign-in; look and access; about, updates and the reaper's bond; printers; the biggest text stays inside and scrolls")
