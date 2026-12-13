// The overview of open windows: Super+Tab (Hyprland's global shortcut
// reaper:overview) or `qs ipc call overview toggle`. Every workspace as a
// small screen with its windows where they sit, each with a still picture of
// itself taken as the overview opens. OverviewPanel.qml draws it.
//
// Light: nothing runs until it opens; the pictures are taken once per
// opening, not streamed, and dropped when it closes.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    property bool open: false
    function toggle() { open = !open }

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.open ? 180 : 120); easing.type: root.open ? Easing.OutCubic : Easing.InCubic } }

    GlobalShortcut { appid: "reaper"; name: "overview"; description: "Show every open window"; onPressed: root.toggle() }
    IpcHandler {
        target: "overview"
        function toggle(): void { root.toggle() }
    }

    onOpenChanged: if (open) { Hyprland.refreshMonitors(); Hyprland.refreshToplevels() }

    readonly property var monitor: Hyprland.focusedMonitor ? Hyprland.focusedMonitor.lastIpcObject : null
    // The windows, as OverviewPanel wants them: where each sits as a fraction
    // of its screen, from what Hyprland last reported.
    readonly property var windows: {
        if (!open && reveal === 0) return []
        const out = []
        for (const t of Hyprland.toplevels.values) {
            const o = t.lastIpcObject || {}
            const ws = t.workspace ? t.workspace.id : (o.workspace ? o.workspace.id : 0)
            if (ws <= 0) continue                       // special workspaces stay out
            const m = t.workspace && t.workspace.monitor ? t.workspace.monitor.lastIpcObject : root.monitor
            let x = -1, y = -1, w = -1, h = -1
            if (o.at && o.size && m && m.width > 0) {
                const sc = m.scale || 1
                const mw = (m.transform % 2 ? m.height : m.width) / sc
                const mh = (m.transform % 2 ? m.width : m.height) / sc
                x = (o.at[0] - m.x) / mw; y = (o.at[1] - m.y) / mh
                w = o.size[0] / mw; h = o.size[1] / mh
                if (x < -0.05 || y < -0.05 || x > 1 || y > 1) x = y = w = h = -1
            }
            out.push({ title: t.title || o.title || "", cls: o["class"] || "", ws: ws,
                       x: x, y: y, w: w, h: h, focused: !!t.activated,
                       address: String(t.address).replace(/^0x/, ""), toplevel: t.wayland })
        }
        return out
    }

    function go(i) {
        const w = windows[i]
        if (!w) return
        Hyprland.dispatch("hl.dsp.focus({ workspace = " + Number(w.ws) + " })")
        if (w.toplevel) w.toplevel.activate()
        Hyprland.dispatch("hl.dsp.focus({ window = \"address:0x" + w.address + "\" })")
        open = false
    }
    function close(i) {
        const w = windows[i]
        if (!w) return
        if (w.toplevel) w.toplevel.close()
        else Hyprland.dispatch("hl.dsp.window.close({ window = \"address:0x" + w.address + "\" })")
        later.restart()
    }
    Timer { id: later; interval: 250; onTriggered: Hyprland.refreshToplevels() }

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
            color: "transparent"
            exclusionMode: ExclusionMode.Normal
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-overview"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }
            TapHandler { onTapped: root.open = false }

            OverviewPanel {
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                id: panel
                x: Math.round((win.width - width) / 2)
                y: Math.round(win.height * 0.16)
                windows: root.windows
                activeWorkspace: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
                screenAspect: win.width > 0 && win.height > 0 ? win.width / win.height : 16 / 9
                availableWidth: win.width - 80
                reveal: root.reveal
                animate: !Motion.reduced
                thumb: Component {
                    ScreencopyView {
                        property var win
                        property int index
                        captureSource: win ? win.toplevel : null
                        live: false
                        opacity: 0.85
                    }
                }
                Component.onCompleted: { startAtFocused(); forceActiveFocus() }
                onWindowChosen: i => root.go(i)
                onWindowClosed: i => root.close(i)
                onWorkspaceChosen: id => { Hyprland.dispatch("hl.dsp.focus({ workspace = " + Number(id) + " })"); root.open = false }
                onClosed: root.open = false
            }
        }
    }
}
