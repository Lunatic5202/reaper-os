// The power menu: Super+Escape (Hyprland's global shortcut reaper:session),
// a right click on the reaper's hood in the bar, or "> power" in the launcher.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    property bool open: false
    function toggle() { open = !open }

    GlobalShortcut {
        appid: "reaper"
        name: "session"
        description: "Open the Reaper OS power menu"
        onPressed: root.toggle()
    }

    function run(id) {
        open = false
        if (id === "lock") Quickshell.execDetached(["reaper-lock"])
        else if (id === "logout") Hyprland.dispatch("exit")
        else if (id === "restart") Quickshell.execDetached(["systemctl", "reboot"])
        else if (id === "poweroff") Quickshell.execDetached(["systemctl", "poweroff"])
    }

    LazyLoader {
        active: root.open
        PanelWindow {
            id: win
            screen: {
                const m = Hyprland.focusedMonitor
                for (const s of Quickshell.screens) if (m && s.name === m.name) return s
                return Quickshell.screens[0]
            }
            anchors { top: true; bottom: true; left: true; right: true }
            color: "#c00b0a0d"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-session"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            TapHandler { onTapped: root.open = false }

            SessionPanel {
                x: Math.round((win.width - width) / 2)
                y: Math.round((win.height - height) / 2)
                focus: true
                Component.onCompleted: forceActiveFocus()
                onChosen: id => root.run(id)
                onClosed: root.open = false
                TapHandler {}
            }
        }
    }
}
