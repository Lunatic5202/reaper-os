// Quick notes: Super+N, or `qs ipc call notes toggle`. One page of plain
// text (NotesPanel.qml) kept in Documents as reaper-notes.md, so any editor
// can open it too. What you type is written a moment after you stop, and
// again when the page closes; each write goes to a new file that then takes
// the old one's place, so a power cut can't leave half a page. If the file
// is changed elsewhere while the page is shut, the page shows the new text.
// `qs ipc call notes add "text"` adds a line without opening it.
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

    GlobalShortcut { appid: "reaper"; name: "notes"; description: "Open quick notes"; onPressed: root.toggle() }
    IpcHandler {
        target: "notes"
        function toggle(): void { root.toggle() }
        function add(line: string): void { root.add(line) }
    }

    // Documents, wherever xdg-user-dirs puts it.
    property string dir: ""
    readonly property string file: dir ? dir + "/reaper-notes.md" : ""
    Process {
        running: true
        command: ["sh", "-c", 'd=$(xdg-user-dir DOCUMENTS 2>/dev/null); { [ -z "$d" ] || [ "$d" = "$HOME" ]; } && d="$HOME/Documents"; printf %s "$d"']
        stdout: StdioCollector { onStreamFinished: root.dir = text.trim() }
    }

    property string text: ""
    property bool loaded: false
    FileView {
        id: view
        path: root.file
        printErrors: false
        blockLoading: false
        watchChanges: true
        onLoaded: { if (!root.open && !root.unsaved) root.text = text(); root.loaded = true }
        onLoadFailed: root.loaded = true
        onFileChanged: if (!root.open) reload()
    }

    property bool unsaved: false
    function edited(t) { if (t === text) return; text = t; unsaved = true; soon.restart() }
    Timer { id: soon; interval: 700; onTriggered: root.keep() }
    Process { id: save; onExited: if (root.unsaved) soon.restart() }
    function keep() {
        if (!file || !loaded) { soon.restart(); return }
        if (save.running) { soon.restart(); return }
        unsaved = false
        save.command = ["sh", "-c", 'mkdir -p "${1%/*}" && printf "%s" "$2" > "$1.new" && mv "$1.new" "$1"', "sh", file, text]
        save.running = true
    }
    function add(line) {
        line = String(line || "").trim()
        if (!line.length) return
        text = text + (text.length && !text.endsWith("\n") ? "\n" : "") + line + "\n"
        unsaved = true
        keep()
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
            WlrLayershell.namespace: "reaper-notes"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }
            TapHandler { onTapped: root.open = false }

            NotesPanel {
                id: panel
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                timeFormat: Look.timeFormat
                x: Math.round((win.width - width) / 2)
                y: Math.round(Math.max(0, (win.height - height) * 0.3))
                where: "Documents/reaper-notes.md"
                reveal: root.reveal
                animate: !Motion.reduced
                Component.onCompleted: { text = root.text; ready() }
                onEdited: t => root.edited(t)
                onClosed: t => { root.edited(t); root.open = false }
            }
        }
    }
    onOpenChanged: if (!open && unsaved) keep()
}
