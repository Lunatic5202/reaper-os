// What's busy: Ctrl+Shift+Esc (Hyprland's global shortcut reaper:busy), "busy"
// in the launcher, or `qs ipc call busy toggle`. The apps you're running, by
// their share of the computer's time or the memory they hold, and a way to end
// one (BusyPanel.qml; the counting is busy.js).
//
// Light: nothing is read while it's closed. Open, it looks every two seconds:
// hyprctl for the windows, and each of your own processes' /proc stat line.
//
// Ending asks the app to stop (SIGTERM, which most apps take as "quit"), and
// if it's still there four seconds later, stops it and everything it started
// (SIGKILL). Only your own processes, and never the desktop's own parts.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "busy.js" as B

Scope {
    id: root
    property bool open: false
    function toggle() { open = !open }

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.open ? 170 : 120); easing.type: root.open ? Easing.OutCubic : Easing.InCubic } }

    GlobalShortcut {
        appid: "reaper"
        name: "busy"
        description: "Show what's busy, and end an app"
        onPressed: root.toggle()
    }
    IpcHandler {
        target: "busy"
        function toggle(): void { root.toggle() }
    }

    property string sortBy: "cpu"
    property var older: null                  // the look before prev, for sorting again
    property var prev: null
    property var gone: []                     // ended here: left out while they finish
    property var rows: []
    // An app's own name from its desktop entry when there is one ("Files"
    // for org.gnome.Nautilus), else busy.js's guess from its window class.
    function named(list) {
        return list.filter(r => gone.indexOf(r.pid) < 0).map(r => {
            const e = r.cls ? DesktopEntries.heuristicLookup(r.cls) : null
            if (e && e.name) r.name = e.name
            return r
        })
    }
    property var whole: ({ cpu: -1, mem: 0, memTotal: 0 })

    Process {
        id: look
        command: ["sh", "-c", 'hyprctl -j clients 2>/dev/null; printf "\\n@@\\n"; '
            + 'find /proc -maxdepth 1 -user "$(id -u)" -regex "/proc/[0-9]+" -printf "%p/stat\\n" 2>/dev/null | xargs -r cat 2>/dev/null; '
            + 'printf "\\n@@\\n"; head -n1 /proc/stat; grep -E "^(MemTotal|MemAvailable):" /proc/meminfo']
        stdout: StdioCollector {
            onStreamFinished: {
                const cur = B.parse(text)
                root.rows = root.named(B.rows(root.prev, cur, root.sortBy, 4))
                root.whole = B.whole(root.prev, cur)
                root.older = root.prev
                root.prev = cur
            }
        }
    }
    Timer {
        interval: 2000; repeat: true; triggeredOnStart: true
        running: root.open
        onTriggered: if (!look.running) look.running = true
    }
    onOpenChanged: if (!open) { older = null; prev = null; gone = []; rows = []; whole = { cpu: -1, mem: 0, memTotal: 0 } }
    onSortByChanged: if (prev) rows = named(B.rows(older, prev, sortBy, 4))

    function end(pid) {
        const r = rows.find(o => o.pid === pid)
        if (!r || !r.endable) return
        const others = r.pids.filter(x => x !== pid).join(" ")
        Quickshell.execDetached(["sh", "-c", 'kill -TERM "$1" 2>/dev/null; sleep 4; kill -0 "$1" 2>/dev/null && kill -KILL "$1" $2 2>/dev/null; true',
                                 "sh", String(pid), others])
        gone = gone.concat([pid])
        rows = rows.filter(o => o.pid !== pid)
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
            WlrLayershell.namespace: "reaper-busy"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }
            TapHandler { onTapped: root.open = false }

            BusyPanel {
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                x: Math.round((win.width - width) / 2)
                y: Math.round(win.height * 0.16)
                items: root.rows
                cpuAll: root.whole.cpu
                mem: root.whole.mem
                memTotal: root.whole.memTotal
                sortBy: root.sortBy
                reveal: root.reveal
                animate: !Motion.reduced
                Component.onCompleted: reset()
                onSorted: by => root.sortBy = by
                onEnded: pid => root.end(pid)
                onClosed: root.open = false
            }
        }
    }
}
