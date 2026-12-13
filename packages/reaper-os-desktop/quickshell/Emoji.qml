// The emoji picker: Super+. (Hyprland's global shortcut reaper:emoji) or
// `qs ipc call emoji toggle`. Type a name ("skull", "candle", "moon"), pick
// one and it's copied, ready for Ctrl+V. The ones you pick most come first
// next time (kept in ~/.local/state/reaper-os/emoji-recent).
//
// The list (emoji.json, made by art/emoji_data.py) is read the first time
// the picker opens, not before.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    property bool open: false
    function toggle() { open = !open }
    property string share: "/usr/share/reaper-os"

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.open ? 170 : 120); easing.type: root.open ? Easing.OutCubic : Easing.InCubic } }

    GlobalShortcut {
        appid: "reaper"
        name: "emoji"
        description: "Open the emoji picker"
        onPressed: root.toggle()
    }
    IpcHandler {
        target: "emoji"
        function toggle(): void { root.toggle() }
    }

    property var all: []
    property bool wanted: false
    onOpenChanged: if (open) wanted = true
    FileView {
        path: root.wanted ? root.share + "/emoji.json" : ""
        printErrors: false
        blockLoading: false
        onLoaded: { try { root.all = JSON.parse(text()) } catch (_) { root.all = [] } }
    }

    // The ones picked before, newest first, at most 24.
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/reaper-os"
    property var recent: []
    FileView {
        path: root.wanted ? root.stateDir + "/emoji-recent" : ""
        printErrors: false
        blockLoading: false
        onLoaded: root.recent = text().split("\n").filter(s => s.length > 0).slice(0, 24)
    }
    readonly property var items: {
        const names = {}
        for (const e of all) names[e[0]] = e[1]
        const first = recent.filter(e => names[e] !== undefined).map(e => ({ text: e, hint: names[e] }))
        const rest = all.filter(e => recent.indexOf(e[0]) < 0).map(e => ({ text: e[0], hint: e[1] }))
        return first.concat(rest)
    }

    function pick(i) {
        const e = items[i].text
        Quickshell.execDetached(["wl-copy", "--", e])
        recent = [e].concat(recent.filter(r => r !== e)).slice(0, 24)
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf "%s" "$2" > "$1/emoji-recent"', "sh", stateDir, recent.join("\n") + "\n"])
        open = false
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
            color: "transparent"
            exclusionMode: ExclusionMode.Normal
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-emoji"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }
            TapHandler { onTapped: root.open = false }

            PickerPanel {
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                x: Math.round((win.width - width) / 2)
                y: Math.round(win.height * 0.18)
                label: "emoji"
                placeholder: "skull, candle, moon"
                empty: "loading"
                grid: true
                items: root.items
                reveal: root.reveal
                animate: !Motion.reduced
                Component.onCompleted: reset()
                onPicked: i => root.pick(i)
                onClosed: root.open = false
            }
        }
    }
}
