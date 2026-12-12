// Reaper OS: the living wallpaper. A looping video of the reaper, with a glow
// over its eyes that follows the machine (reaperd's system feed): brighter
// under load, red when a service has failed, ash grey when offline. The
// video rests on low battery. A still image sits underneath in case video
// can't play.
import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: win

    readonly property string share: "/usr/share/reaper-os"
    property var eyes: []
    property real loopSeconds: 16
    // From the feed. Missing or stale feed = calm defaults.
    property real load: 0
    property bool failed: false
    property bool offline: false
    property bool lowBattery: false
    readonly property bool still: Quickshell.env("REAPER_STILL_WALLPAPER") === "1" || lowBattery

    color: "#050405"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "reaper-wallpaper"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    FileView {
        path: win.share + "/wallpaper.json"
        onLoaded: {
            try {
                const v = JSON.parse(text())
                win.eyes = Array.isArray(v.eyes) ? v.eyes.slice(0, 2) : []
                if (v.loop_seconds > 0) win.loopSeconds = v.loop_seconds
            } catch (_) { win.eyes = [] }
        }
    }

    FileView {
        id: feed
        path: Quickshell.env("DEATHREAPER_SYSTEM_FILE") || ""
        printErrors: false
        blockLoading: false
        onLoaded: {
            let v = null
            try { v = JSON.parse(text()) } catch (_) {}
            const fresh = v && v.version === 1 && typeof v.sampled_ms === "number"
                          && Math.abs(Date.now() - v.sampled_ms) < 5000
            win.load = fresh && v.cpu >= 0 && v.cpu <= 100 ? v.cpu / 100 : 0
            win.failed = !!(fresh && v.failed > 0)
            win.offline = !!(fresh && v.online === false)
            win.lowBattery = !!(fresh && v.battery !== null && v.battery < 20 && v.charging === false)
        }
        onLoadFailed: {
            win.load = 0
            win.failed = false
            win.offline = false
            win.lowBattery = false
        }
    }
    Timer {
        interval: 2000
        running: feed.path.length > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: feed.reload()
    }

    Item {
        id: stage
        anchors.fill: parent
        // The art is 16:9; crop it like the video does so the eye spots line up.
        readonly property real k: Math.max(width / 1920, height / 1080)
        readonly property real ox: (width - 1920 * k) / 2
        readonly property real oy: (height - 1080 * k) / 2

        Image {
            anchors.fill: parent
            source: "file://" + win.share + "/wallpaper.png"
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: false
        }
        Video {
            id: video
            anchors.fill: parent
            source: "file://" + win.share + "/wallpaper.mp4"
            fillMode: VideoOutput.PreserveAspectCrop
            loops: MediaPlayer.Infinite
            muted: true
            autoPlay: !win.still
            visible: playbackState === MediaPlayer.PlayingState
        }
        Connections {
            target: win
            function onStillChanged() { win.still ? video.pause() : video.play() }
        }

        // One pixel-art glow over both eyes (the art is 480x270 scaled 4x, so the
        // 16 px glow sprite is drawn 8x and never smoothed).
        Repeater {
            model: win.eyes.length === 2
                   ? [{ x: (win.eyes[0].x + win.eyes[1].x) / 2, y: (win.eyes[0].y + win.eyes[1].y) / 2 }]
                   : []
            delegate: Image {
                required property var modelData
                readonly property real size: 128 * stage.k
                smooth: false
                x: stage.ox + modelData.x * 1920 * stage.k - size / 2
                y: stage.oy + modelData.y * 1080 * stage.k - size / 2
                width: size
                height: size
                source: win.offline ? "glow-ash.png" : win.failed ? "glow-wound.png" : "glow-ember.png"
                opacity: win.offline ? 0.85 : win.failed ? 0.9 : 0.12 + 0.75 * win.load
                Behavior on opacity { NumberAnimation { duration: 900 } }
            }
        }
    }
}
