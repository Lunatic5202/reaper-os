// The app launcher: Super+Space (Hyprland's global shortcut reaper:launcher)
// or a tap on the reaper in the bar opens it on the focused screen. Type,
// Enter opens the app, Esc or a click outside closes it.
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
        name: "launcher"
        description: "Open the Reaper OS app launcher"
        onPressed: root.toggle()
    }

    // Installed apps that want to be shown, as plain data for the panel.
    readonly property var entries: DesktopEntries.applications.values.filter(e => e && !e.noDisplay)
    readonly property var apps: entries.map(e => ({
        name: e.name,
        generic: e.genericName || "",
        keywords: e.keywords || [],
        icon: e.icon ? Quickshell.iconPath(e.icon, true) : ""
    }))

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
            color: "#80131217"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-launcher"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            TapHandler { onTapped: root.open = false }

            LauncherPanel {
                id: panel
                x: Math.round((win.width - width) / 2 / panel.k) * panel.k
                y: Math.round(win.height * 0.22 / panel.k) * panel.k
                apps: root.apps
                focus: true
                Component.onCompleted: reset()
                onClosed: root.open = false
                onLaunch: index => {
                    const e = root.entries[index]
                    root.open = false
                    if (e) e.execute()
                }
                TapHandler {}   // taps on the panel don't close it
            }
        }
    }
}
