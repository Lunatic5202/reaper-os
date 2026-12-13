// The dashboard: Super+D (Hyprland's global shortcut reaper:dashboard), a
// click on the clock in the bar, or `qs ipc call dashboard toggle` opens
// DashboardPanel under the bar on the focused screen: the time, a calendar,
// the music that's playing and this session's notifications. Esc or a click
// outside closes it.
//
// Nothing is read while it's closed. While it's open the clock ticks each
// second, the music's position is read once a second while it plays, and
// /proc/uptime is read once as it opens.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris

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
    onOpenChanged: if (open) { History.seen(); up.reload() }

    property real uptime: -1
    FileView {
        id: up
        path: "/proc/uptime"
        printErrors: false
        blockLoading: false
        onLoaded: { const s = parseFloat(text()); root.uptime = isNaN(s) ? -1 : s }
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
                x: Math.round((win.width - width) / 2)
                y: 8
                reveal: root.reveal
                animate: !Motion.reduced
                Component.onCompleted: forceActiveFocus()

                now: root.now
                who: Quickshell.env("USER") || ""
                uptime: root.uptime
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
