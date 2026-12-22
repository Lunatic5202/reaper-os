// Keys on the screen (OskPanel.qml) along the bottom of the screen you're
// on, for a touchscreen with no keyboard to hand: a tile in quick settings
// when there's a touchscreen, "keys on screen" in the launcher, or
// `qs ipc call osk toggle`. Windows move up out of its way while it shows.
// Each key goes to wtype, which types into the focused window through
// Wayland's virtual keyboard; the keyboard itself never takes the focus.
// Nothing runs while it's hidden but one look at Hyprland's devices.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Singleton {
    id: osk
    property bool open: false
    property bool can: false                  // a touchscreen is there
    function toggle() { open = !open }

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(osk.open ? 160 : 110); easing.type: osk.open ? Easing.OutCubic : Easing.InCubic } }

    IpcHandler {
        target: "osk"
        function toggle(): void { osk.toggle() }
        function show(): void { osk.open = true }
        function hide(): void { osk.open = false }
    }

    // Whether there's a touchscreen: hyprctl's list of touch devices.
    function look() { if (!devs.running) devs.running = true }
    Process {
        id: devs
        running: true
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { const d = JSON.parse(text); osk.can = Array.isArray(d.touch) && d.touch.length > 0 } catch (e) {}
            }
        }
    }

    // One wtype per key: quick, and nothing waits between keys.
    function type(args) { Quickshell.execDetached(["wtype"].concat(args)) }

    LazyLoader {
        active: osk.open || osk.reveal > 0
        PanelWindow {
            id: win
            screen: {
                const m = Hyprland.focusedMonitor
                for (const s of Quickshell.screens) if (m && s.name === m.name) return s
                return Quickshell.screens[0]
            }
            anchors { bottom: true; left: true; right: true }
            implicitHeight: panel.implicitHeight
            color: "transparent"
            exclusiveZone: osk.open ? panel.implicitHeight : 0
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-osk"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            OskPanel {
                id: panel
                width: win.width
                height: implicitHeight
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                reveal: osk.reveal
                animate: !Motion.reduced
                onSend: args => osk.type(args)
                onHide: osk.open = false
            }
        }
    }
}
