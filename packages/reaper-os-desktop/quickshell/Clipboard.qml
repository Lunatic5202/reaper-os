// Clipboard history: Super+V (Hyprland's global shortcut reaper:clipboard) or
// `qs ipc call clipboard toggle`. What you copy is kept by cliphist (text and
// pictures, the last 200, in ~/.cache/cliphist); pick one to copy it again.
// Delete forgets one, "forget all" forgets them all. A password manager that
// marks a copy as secret is skipped by cliphist.
//
// Closing the app you copied from no longer empties the clipboard: the newest
// copy goes back on it (reaper-clip-keep).
//
// Light: three wl-paste watchers wait for copies and do nothing in between; the
// list is read only when the picker opens.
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
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.open ? 170 : 120); easing.type: root.open ? Easing.OutCubic : Easing.InCubic } }

    GlobalShortcut {
        appid: "reaper"
        name: "clipboard"
        description: "Open the clipboard history"
        onPressed: root.toggle()
    }
    IpcHandler {
        target: "clipboard"
        function toggle(): void { root.toggle() }
    }

    // -- keeping what you copy --
    component Watch: Process {
        id: w
        property string kind: "text"
        running: true
        command: ["wl-paste", "--type", kind, "--watch", "cliphist", "-max-items", "200", "store"]
        // If it stops (the session's clipboard went away), start it again.
        property Timer again: Timer { interval: 2000; onTriggered: w.running = true }
        onExited: again.restart()
    }
    Watch { kind: "text" }
    Watch { kind: "image" }
    // When the app you copied from closes, put the newest copy back so paste
    // still works (reaper-clip-keep; an explicit clear is left alone).
    Watch { command: ["wl-paste", "--watch", "reaper-clip-keep"] }

    // -- the list: "id<TAB>preview" lines, newest first --
    property var lines: []
    readonly property var items: lines.map(l => {
        const tab = l.indexOf("\t")
        const preview = tab >= 0 ? l.slice(tab + 1) : l
        const img = /^\[\[ binary data (.*) \]\]$/.exec(preview)
        return img ? { text: "picture  " + img[1], hint: "picture" } : { text: preview, hint: "" }
    })
    Process {
        id: read
        command: ["cliphist", "list"]
        stdout: StdioCollector { onStreamFinished: root.lines = text.split("\n").filter(l => l.length > 0) }
    }
    onOpenChanged: if (open && !read.running) read.running = true

    function pick(i) {
        Quickshell.execDetached(["sh", "-c", 'printf "%s" "$1" | cliphist decode | wl-copy', "sh", lines[i]])
        open = false
    }
    function forget(i) {
        Quickshell.execDetached(["sh", "-c", 'printf "%s" "$1" | cliphist delete', "sh", lines[i]])
        const next = lines.slice()
        next.splice(i, 1)
        lines = next
    }
    function forgetAll() {
        Quickshell.execDetached(["cliphist", "wipe"])
        lines = []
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
            WlrLayershell.namespace: "reaper-clipboard"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }
            TapHandler { onTapped: root.open = false }

            PickerPanel {
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                x: Math.round((win.width - width) / 2)
                y: Math.round(win.height * 0.18)
                label: "clipboard"
                placeholder: "what did you copy"
                empty: "nothing copied yet"
                canForget: true
                items: root.items
                reveal: root.reveal
                animate: !Motion.reduced
                Component.onCompleted: reset()
                onPicked: i => root.pick(i)
                onForgot: i => root.forget(i)
                onForgotAll: root.forgetAll()
                onClosed: root.open = false
            }
        }
    }
}
