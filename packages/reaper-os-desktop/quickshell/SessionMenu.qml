// The power menu: Super+Escape (Hyprland's global shortcut reaper:session),
// a right click on the reaper's hood in the bar, or "> power" in the launcher.
// The stones rise in over 320 ms; when you choose, they sink back first and
// then it acts, so you see what you picked. REAPER_REDUCED_MOTION=1 skips both.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    property bool open: false
    function toggle() { open = !open }

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.open ? 320 : 180); easing.type: root.open ? Easing.OutCubic : Easing.InCubic } }
    // What to do once the stones have sunk.
    property string pending: ""
    onRevealChanged: if (reveal === 0 && pending !== "") { const id = pending; pending = ""; act(id) }

    GlobalShortcut {
        appid: "reaper"
        name: "session"
        description: "Open the Reaper OS power menu"
        onPressed: root.toggle()
    }

    function run(id) {
        pending = id
        open = false
        if (reveal === 0) { pending = ""; act(id) }
    }
    function act(id) {
        // The apps open now, for the next session to offer back.
        if (id === "logout" || id === "restart" || id === "poweroff") Resume.keep()
        if (id === "lock") Quickshell.execDetached(["reaper-lock"])
        else if (id === "logout") Hyprland.dispatch("hl.dsp.exit()")
        else if (id === "restart") Quickshell.execDetached(["systemctl", "reboot"])
        else if (id === "poweroff") Quickshell.execDetached(["systemctl", "poweroff"])
    }

    LazyLoader {
        active: root.open || root.reveal > 0
        PanelWindow {
            id: win
            screen: {
                const m = Hyprland.focusedMonitor
                for (const s of Quickshell.screens) if (m && s.name === m.name) return s
                return Quickshell.screens[0]
            }
            anchors { top: true; bottom: true; left: true; right: true }
            color: Qt.rgba(0x0b / 255, 0x0a / 255, 0x0d / 255, 0.75 * root.reveal)
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-session"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }

            TapHandler { onTapped: root.open = false }

            SessionPanel {
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                x: Math.round((win.width - width) / 2)
                y: Math.round((win.height - height) / 2)
                reveal: root.reveal
                animate: !Motion.reduced
                focus: true
                Component.onCompleted: forceActiveFocus()
                onChosen: id => root.run(id)
                onClosed: root.open = false
                TapHandler {}
            }
        }
    }
}
