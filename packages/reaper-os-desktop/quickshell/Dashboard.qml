// The dashboard: Super+D (Hyprland's global shortcut reaper:dashboard), a
// click on the clock in the bar, or `qs ipc call dashboard toggle` opens
// DashboardPanel under the bar on the focused screen: the time, a calendar,
// the music that's playing and this session's notifications. Esc or a click
// outside closes it.
//
// Nothing is read while it's closed. While it's open the clock ticks each
// second, the music's position is read once a second while it plays,
// /proc/uptime and the disk are read once as it opens, and the processor,
// memory, heat and network every two seconds while it's open. The weather is asked
// for as it opens, at most every 30 minutes, and only once you name a town.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import "bond.js" as B

Scope {
    id: root
    property bool open: false
    function toggle() { open = !open }

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.open ? 170 : 120); easing.type: root.open ? Easing.OutCubic : Easing.InCubic } }

    GlobalShortcut {
        appid: "reaper"
        name: "dashboard"
        description: "Open the Reaper OS dashboard"
        onPressed: root.toggle()
    }
    IpcHandler {
        target: "dashboard"
        function toggle(): void { root.toggle() }
    }

    property date now: new Date()
    Timer {
        interval: 1000
        repeat: true
        running: root.open
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }
    onOpenChanged: if (open) { History.seen(); up.reload(); if (!df.running) df.running = true; Weather.refresh(false) }

    property real uptime: -1
    FileView {
        id: up
        path: "/proc/uptime"
        printErrors: false
        blockLoading: false
        onLoaded: { const s = parseFloat(text()); root.uptime = isNaN(s) ? -1 : s }
    }

    // -- vitals --
    property real cpu: -1
    property real mem: -1
    property string memText: ""
    property real disk: -1
    property string diskText: ""
    property real temp: -1
    property var lastCpu: null
    // The network: bytes in and out a second, over every interface but loopback.
    property string netText: ""
    property var lastNet: null
    function rate(b) {
        return b >= 1048576 ? (b / 1048576).toFixed(1) + "M" : b >= 1024 ? Math.round(b / 1024) + "K" : Math.round(b) + "B"
    }
    FileView {
        id: netdev
        path: "/proc/net/dev"
        printErrors: false
        blockLoading: false
        onLoaded: {
            let rx = 0, tx = 0
            for (const l of text().split("\n").slice(2)) {
                const m = /^\s*([^:]+):\s*(.*)$/.exec(l)
                if (!m || m[1] === "lo") continue
                const f = m[2].trim().split(/\s+/).map(Number)
                rx += f[0] || 0; tx += f[8] || 0
            }
            const t = Date.now()
            if (root.lastNet && t > root.lastNet.t) {
                const dt = (t - root.lastNet.t) / 1000
                root.netText = root.rate(Math.max(0, rx - root.lastNet.rx) / dt) + " in, "
                    + root.rate(Math.max(0, tx - root.lastNet.tx) / dt) + " out"
            }
            root.lastNet = { rx: rx, tx: tx, t: t }
        }
    }
    function gib(kb) { return (kb / 1048576).toFixed(kb >= 10485760 ? 0 : 1) }
    FileView {
        id: stat
        path: "/proc/stat"
        printErrors: false
        blockLoading: false
        onLoaded: {
            const f = text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number)
            const idle = f[3] + (f[4] || 0), total = f.reduce((a, b) => a + b, 0)
            if (root.lastCpu && total > root.lastCpu.total)
                root.cpu = 1 - (idle - root.lastCpu.idle) / (total - root.lastCpu.total)
            root.lastCpu = { idle: idle, total: total }
        }
    }
    FileView {
        id: meminfo
        path: "/proc/meminfo"
        printErrors: false
        blockLoading: false
        onLoaded: {
            const kv = {}
            for (const l of text().split("\n")) { const m = /^(\w+):\s+(\d+)/.exec(l); if (m) kv[m[1]] = Number(m[2]) }
            if (kv.MemTotal > 0) {
                const used = kv.MemTotal - (kv.MemAvailable || kv.MemFree)
                root.mem = used / kv.MemTotal
                root.memText = root.gib(used) + "/" + root.gib(kv.MemTotal) + "G"
            }
        }
    }
    // The hottest of the thermal zones the kernel lists, in degrees.
    Process {
        id: heat
        command: ["sh", "-c", "cat /sys/class/thermal/thermal_zone*/temp 2>/dev/null | sort -n | tail -1"]
        stdout: StdioCollector { onStreamFinished: { const t = parseInt(text); root.temp = isNaN(t) ? -1 : t / 1000 } }
    }
    Process {
        id: df
        command: ["df", "-P", "-k", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = (text.split("\n")[1] || "").trim().split(/\s+/)
                const used = Number(f[2]), size = Number(f[1])
                if (size > 0) { root.disk = used / size; root.diskText = root.gib(used) + "/" + root.gib(size) + "G" }
            }
        }
    }
    Timer {
        interval: 2000
        repeat: true
        running: root.open
        triggeredOnStart: true
        onTriggered: { stat.reload(); meminfo.reload(); netdev.reload(); if (!heat.running) heat.running = true }
    }

    // -- music: the one playing, else the first one there --
    readonly property var player: {
        const list = Mpris.players ? Mpris.players.values : []
        for (const p of list) if (p && p.isPlaying) return p
        return list.length > 0 ? list[0] : null
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.open && root.player !== null && root.player.isPlaying
        onTriggered: root.player.positionChanged()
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
            WlrLayershell.namespace: "reaper-dashboard"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }

            TapHandler { onTapped: root.open = false }

            DashboardPanel {
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                clock12: Look.clock12
                x: Math.round((win.width - width) / 2)
                y: 8
                reveal: root.reveal
                animate: !Motion.reduced
                Component.onCompleted: forceActiveFocus()

                now: root.now
                who: Quickshell.env("USER") || ""
                occasion: Bond.ready ? B.occasion(Bond.data, root.now) : ""
                uptime: root.uptime
                cpu: root.cpu
                mem: root.mem
                memText: root.memText
                disk: root.disk
                diskText: root.diskText
                netText: root.netText
                temp: root.temp
                hasPlayer: root.player !== null
                title: root.player ? root.player.trackTitle : ""
                artist: root.player ? root.player.trackArtist : ""
                art: root.player ? (root.player.trackArtUrl || "") : ""
                playing: root.player ? root.player.isPlaying : false
                position: root.player && root.player.positionSupported ? root.player.position : 0
                length: root.player && root.player.lengthSupported ? root.player.length : 0
                canPrev: root.player ? root.player.canGoPrevious : false
                canNext: root.player ? root.player.canGoNext : false
                canSeek: root.player ? root.player.canSeek : false
                notes: History.items
                weatherTown: Weather.town
                weatherState: Weather.state
                weatherTemp: Weather.temp
                weatherKind: Weather.kind
                weatherWord: Weather.word
                weatherHi: Weather.hi
                weatherLo: Weather.lo
                onTownSet: name => Weather.setTown(name)

                onPrevious: root.player.previous()
                onPlayPause: root.player.togglePlaying()
                onNext: root.player.next()
                onSeek: s => { if (root.player && root.player.canSeek) root.player.position = s }
                onNoteCleared: i => History.remove(i)
                onAllCleared: History.clear()
                onCloseRequested: root.open = false
            }
        }
    }
}
