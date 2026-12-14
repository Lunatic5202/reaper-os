// Add-ons: bar widgets and panels you make yourself, in
// ~/.config/reaper-os/addons (reaper-addon has the details and makes a new one
// from the example). This finds them, hands their bar.qml files to every bar
// and shows one add-on's panel.qml at a time over the desktop.
//
//   qs -p /usr/share/reaper-os/quickshell ipc call addons reload
//   qs -p /usr/share/reaper-os/quickshell ipc call addons toggle NAME
//
// A panel closes with Esc, a click outside, or its own closeRequested().
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "addon.js" as A

Singleton {
    id: root
    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/reaper-os/addons"
    // [{ name, bar, panel, on, about, barUrl, panelUrl }]
    property var all: []
    readonly property var bars: all.filter(a => a.on && a.bar)
    property string openName: ""
    // The desktop's colours, by name, for add-ons to draw with.
    readonly property var colors: ({ ink: "#0b0a0d", night: "#131217", stone: "#3b3533", slate: "#2f3641",
                                      dim: "#ab9a8c", bone: "#cdb89c", cream: "#ebcfb1", ochre: "#bd8e59",
                                      rust: "#c7582e", ember: "#e8803f" })

    // What a panel is given (addon.js binds the ones it declares).
    readonly property QtObject api: QtObject {
        readonly property string fontFamily: Look.family
        readonly property string titleFamily: Look.titleFamily
        readonly property real fontScale: Look.scale
        readonly property bool fontBold: Look.bold
        readonly property int pixel: 2
        readonly property var colors: root.colors
        readonly property bool animate: !Motion.reduced
    }

    function reload() { if (!lister.running) lister.running = true }
    function toggle(name) {
        const a = all.find(x => x.name === name)
        openName = openName === name || !a || !a.on || !a.panel ? "" : name
    }
    function set(name, on) { Quickshell.execDetached(["reaper-addon", on ? "on" : "off", name]) }

    Process {
        id: lister
        command: ["reaper-addon", "list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const line of text.split("\n")) {
                    const f = line.split("\t")
                    if (f.length < 4) continue
                    const base = "file://" + root.dir + "/" + f[0] + "/"
                    // A new query string each load, so an edited file is read again.
                    const stamp = "?v=" + Date.now()
                    out.push({ name: f[0], bar: f[1] === "yes", panel: f[2] === "yes", on: f[3] === "on",
                               about: f[4] || "", barUrl: base + "bar.qml" + stamp, panelUrl: base + "panel.qml" + stamp })
                }
                root.all = out
                if (root.openName && !out.some(a => a.name === root.openName && a.on && a.panel)) root.openName = ""
            }
        }
    }

    IpcHandler {
        target: "addons"
        // What a panel is given (addon.js binds the ones it declares).
    readonly property QtObject api: QtObject {
        readonly property string fontFamily: Look.family
        readonly property string titleFamily: Look.titleFamily
        readonly property real fontScale: Look.scale
        readonly property bool fontBold: Look.bold
        readonly property int pixel: 2
        readonly property var colors: root.colors
        readonly property bool animate: !Motion.reduced
    }

    function reload(): void { root.reload() }
        function toggle(name: string): void { root.toggle(name) }
        function list(): string { return root.all.map(a => a.name + (a.on ? "" : " (off)")).join("\n") }
    }

    LazyLoader {
        active: root.openName !== ""
        PanelWindow {
            id: win
            readonly property var addon: root.all.find(a => a.name === root.openName) || null
            screen: {
                const m = Hyprland.focusedMonitor
                for (const s of Quickshell.screens) if (m && s.name === m.name) return s
                return Quickshell.screens[0]
            }
            anchors { top: true; bottom: true; left: true; right: true }
            color: Qt.rgba(0x0b / 255, 0x0a / 255, 0x0d / 255, 0.45)
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-addon"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            TapHandler { onTapped: root.openName = "" }

            Item {
                focus: true
                anchors.fill: parent
                Keys.onEscapePressed: root.openName = ""
                Component.onCompleted: forceActiveFocus()
            }
            Loader {
                id: panel
                source: win.addon ? win.addon.panelUrl : ""
                x: Math.round((win.width - width) / 2)
                y: Math.round((win.height - height) / 2)
                // The art pixel follows this screen's scaling: 2, or the nearest whole
                // number of real pixels (2.4 at 125%), for panels that declare it real.
                readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
                onLoaded: {
                    A.give(item, root.api)
                    if (item && item.pixel !== undefined) item.pixel = Qt.binding(() => panel.k)
                    A.on(item, "closeRequested", () => root.openName = "")
                }
                onStatusChanged: if (status === Loader.Error) { console.warn("add-on panel failed:", root.openName); root.openName = "" }
                TapHandler {}   // taps on the panel don't close it
            }
        }
    }
}
