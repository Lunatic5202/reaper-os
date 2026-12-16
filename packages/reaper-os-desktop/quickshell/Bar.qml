// The top bar on one screen. Bar.qml gathers the live state (Hyprland's
// workspaces, the clock, PipeWire's volume, reaperd's system feed) and hands
// it to BarContent, which draws it. Nothing here polls faster than the clock:
// the feed is read every 5 seconds, the flame only flickers while the bar is
// on screen, and everything stops under a fullscreen window.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.Mpris

PanelWindow {
    id: win
    signal launcherRequested()
    signal sessionRequested()
    signal settingsRequested()
    signal dashboardRequested()
    signal stopRecordingRequested()
    property bool recording: false
    property int recordSecs: 0

    readonly property string share: "/usr/share/reaper-os"
    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property var workspace: monitor ? monitor.activeWorkspace : null
    readonly property bool covered: workspace !== null && workspace.hasFullscreen === true

    anchors { top: true; left: true; right: true }
    implicitHeight: content.implicitHeight
    exclusiveZone: content.bodyH
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "reaper-bar"
    // Only the body takes clicks; the torn hem lets them through.
    mask: Region { item: bodyMask }
    Item { id: bodyMask; width: win.width; height: content.bodyH }

    // Workspaces with at least one window.
    readonly property var occupied: {
        const ids = []
        const list = Hyprland.workspaces ? Hyprland.workspaces.values : []
        for (const ws of list) {
            if (ws && ws.id > 0 && ws.toplevels && ws.toplevels.values.length > 0) ids.push(ws.id)
        }
        return ids
    }

    // Workspaces where a window asks for attention; Hyprland clears it once
    // you go there.
    readonly property var urgent: {
        const ids = []
        const list = Hyprland.workspaces ? Hyprland.workspaces.values : []
        for (const ws of list) if (ws && ws.id > 0 && ws.urgent === true) ids.push(ws.id)
        return ids
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // The keyboard layout, when there's more than one to switch between.
    property string layout: ""
    Process {
        id: kbRead
        running: true
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const kbs = JSON.parse(text).keyboards || []
                    const k = kbs.find(x => x.main) || kbs[0]
                    const list = k ? String(k.layout || "").split(",").filter(x => x.length) : []
                    const i = k && k.active_layout_index !== undefined ? k.active_layout_index : 0
                    win.layout = list.length > 1 ? String(list[Math.max(0, Math.min(list.length - 1, i))]).toUpperCase() : ""
                } catch (e) { win.layout = "" }
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activelayout" || event.name === "configreloaded") kbRead.running = true
        }
    }

    // Sound, from PipeWire's default output.
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: win.sink ? [win.sink] : [] }
    // Who is listening or watching: app streams recording sound or video, and
    // the portal's screen-sharing stream (xdg-desktop-portal-hyprland names it
    // xdph-...). Only streams and video nodes are bound, a handful at most.
    readonly property var pwWatched: Pipewire.ready ? Pipewire.nodes.values.filter(n => n.isStream || !n.audio) : []
    PwObjectTracker { objects: win.pwWatched }
    function pwClass(n) { return n.properties ? (n.properties["media.class"] || "") : "" }
    function pwApp(n) {
        const p = n.properties || {}
        return p["application.name"] || p["node.description"] || p["node.name"] || "an app"
    }
    function pwUsers(cls) {
        const names = []
        for (const n of win.pwWatched) {
            if (win.pwClass(n) !== cls || (n.properties || {})["stream.monitor"] === "true") continue
            const a = win.pwApp(n)
            if (names.indexOf(a) < 0) names.push(a)
        }
        return names
    }
    readonly property var micApps: pwUsers("Stream/Input/Audio")
    readonly property var cameraApps: pwUsers("Stream/Input/Video")
    readonly property bool screenShared: win.pwWatched.some(n => {
        const p = n.properties || {}
        return win.pwClass(n) === "Video/Source" && /^xdph-/.test(p["node.name"] || p["media.name"] || "")
    })

    // reaperd's system feed: battery, network and waiting updates.
    property real battery: -1
    property bool charging: false
    property bool online: true
    // The player that's on, as the dashboard picks it: the one playing, else the first.
    readonly property var player: {
        const list = Mpris.players ? Mpris.players.values : []
        for (const p of list) if (p && p.isPlaying) return p
        return list.length > 0 ? list[0] : null
    }
    property int updates: 0
    FileView {
        id: feed
        path: Quickshell.env("DEATHREAPER_SYSTEM_FILE") || ""
        printErrors: false
        blockLoading: false
        onLoaded: {
            let v = null
            try { v = JSON.parse(text()) } catch (_) {}
            if (!v || v.version !== 1) return
            win.battery = typeof v.battery === "number" ? v.battery : -1
            win.charging = v.charging === true
            win.online = v.online !== false
            win.updates = typeof v.updates === "number" ? v.updates : 0
        }
    }
    Timer {
        interval: 5000
        running: feed.path.length > 0 && !win.covered
        repeat: true
        triggeredOnStart: true
        onTriggered: feed.reload()
    }

    BarContent {
        fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
        titleFamily: Look.titleFamily; titleScale: Look.titleScale
        timeFormat: Look.timeFormat
        id: content
        width: win.width
        dir: win.share + "/bar"
        activeWorkspace: win.workspace && win.workspace.id > 0 ? win.workspace.id : 1
        occupied: win.occupied
        urgent: win.urgent
        now: clock.date
        battery: win.battery
        charging: win.charging
        online: win.online
        updates: win.updates
        volume: win.sink && win.sink.audio ? win.sink.audio.volume : 0
        muted: win.sink && win.sink.audio ? win.sink.audio.muted : false
        animate: !win.covered
        day: Mode.day
        modeSetting: Mode.setting
        onModeClicked: Mode.cycle()
        onWorkspaceClicked: id => Hyprland.dispatch("hl.dsp.focus({ workspace = " + Number(id) + " })")
        onWorkspaceScrolled: delta => {
            const n = Math.max(1, Math.min(content.workspaceCount, content.activeWorkspace + delta))
            if (n !== content.activeWorkspace) Hyprland.dispatch("hl.dsp.focus({ workspace = " + Number(n) + " })")
        }
        onMuteClicked: if (win.sink && win.sink.audio) win.sink.audio.muted = !win.sink.audio.muted
        onLauncherClicked: win.launcherRequested()
        onSessionClicked: win.sessionRequested()
        onSettingsClicked: win.settingsRequested()
        onClockClicked: win.dashboardRequested()
        unseen: History.unseen
        recording: win.recording
        recordSecs: win.recordSecs
        onRecordClicked: win.stopRecordingRequested()
        hourglassLeft: Hourglass.running ? Hourglass.left : -1
        hourglassProgress: Hourglass.progress
        hourglassFocus: Hourglass.focus
        onHourglassClicked: Hourglass.stop()
        micApps: win.micApps
        cameraApps: win.cameraApps
        screenShared: win.screenShared
        quiet: Quiet.shown
        quietHeld: Quiet.held
        quietUntil: Quiet.endsAt > 0 ? Qt.formatDateTime(new Date(Quiet.endsAt), Look.timeFormat) : ""
        onQuietClicked: Quiet.end()
        phoneName: Phone.name
        phoneBattery: Phone.battery
        phoneCharging: Phone.charging
        onPhoneClicked: Phone.open()
        layout: win.layout
        onLayoutClicked: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"])
        addons: Addons.bars
        onAddonClicked: name => Addons.toggle(name)
        music: {
            const p = win.player
            if (!p || !p.trackTitle) return ""
            return p.trackTitle + (p.trackArtist ? " \u00b7 " + p.trackArtist : "")
        }
        musicPlaying: win.player ? win.player.isPlaying : false
        onMusicClicked: button => {
            const p = win.player
            if (!p) return
            if (button === Qt.RightButton) { if (p.canGoNext) p.next() }
            else p.togglePlaying()
        }
        // The tray: a left click does the app's main thing (or opens its menu
        // if that's all it has), middle its second thing, right its menu.
        tray: SystemTray.items.values.map(i => ({ icon: i.icon, title: i.tooltipTitle || i.title || i.id }))
        onTrayClicked: (index, button, x, y) => {
            const item = SystemTray.items.values[index]
            if (!item) return
            if (button === Qt.RightButton || item.onlyMenu) { if (item.hasMenu) item.display(win, x, y) }
            else if (button === Qt.MiddleButton) item.secondaryActivate()
            else item.activate()
        }
        onVolumeScrolled: delta => {
            if (!win.sink || !win.sink.audio) return
            win.sink.audio.muted = false
            win.sink.audio.volume = Math.max(0, Math.min(1, win.sink.audio.volume + delta))
        }
    }
}
