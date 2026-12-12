// Reaper OS: the living wallpaper. The graveyard scene in parallax layers
// (Scene.qml): changing workspace slides near layers further than far ones,
// a whole art pixel at a time. By day it's an autumn afternoon with crows
// crossing the sky; by night the moon and the stars; at dusk a rust sky with
// the sun sinking behind the old bridge, at dawn a grey one with a pale sun
// (Mode.qml decides, and DayNight.qml dithers one into the next).
//
// Kept light on purpose. Everything runs off one 12 fps clock that only
// moves small sprites and strips, and it stops entirely when the desktop
// can't be seen: a fullscreen window, two or more windows on the workspace,
// a low battery, or REAPER_STILL_WALLPAPER=1. A still picture sits underneath
// in case the layers can't load.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: win

    readonly property string share: "/usr/share/reaper-os"
    property var meta: null
    property var dayMeta: null
    property var duskMeta: null
    property var dawnMeta: null
    property var sprites: null
    property bool lowBattery: false

    // Hyprland: which workspace this screen shows, and how covered it is.
    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property var workspace: monitor ? monitor.activeWorkspace : null
    readonly property int workspaceId: workspace && workspace.id > 0 ? workspace.id : 1
    readonly property int windowCount: workspace && workspace.toplevels ? workspace.toplevels.values.length : 0
    readonly property bool covered: (workspace !== null && workspace.hasFullscreen === true) || windowCount >= 2
    readonly property string motionMode: Quickshell.env("REAPER_WALLPAPER_MOTION") || "auto"   // auto | always | never
    readonly property bool still: Quickshell.env("REAPER_STILL_WALLPAPER") === "1" || motionMode === "never"
                                  || lowBattery || (motionMode === "auto" && covered)

    // Workspaces 1..5 spread across the parallax range.
    property real parallax: Math.max(-1, Math.min(1, ((workspaceId - 1) % 5) / 2 - 1))
    // Same length and curve as Hyprland's workspace slide, so the graveyard
    // and the windows move together.
    Behavior on parallax { NumberAnimation { duration: Motion.ms(500); easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.ash } }

    // The reaper on the hill dozes through the small hours.
    property int hour: new Date().getHours()
    Timer {
        interval: 60000
        repeat: true
        running: true
        onTriggered: win.hour = new Date().getHours()
    }

    color: "#131217"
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
        path: win.share + "/scene/scene.json"
        onLoaded: {
            try { win.meta = JSON.parse(text()) } catch (_) { win.meta = null }
        }
    }
    FileView {
        path: win.share + "/scene-day/scene.json"
        onLoaded: {
            try { win.dayMeta = JSON.parse(text()) } catch (_) { win.dayMeta = null }
        }
    }
    FileView {
        path: win.share + "/scene-dusk/scene.json"
        printErrors: false
        onLoaded: {
            try { win.duskMeta = JSON.parse(text()) } catch (_) { win.duskMeta = null }
        }
    }
    FileView {
        path: win.share + "/scene-dawn/scene.json"
        printErrors: false
        onLoaded: {
            try { win.dawnMeta = JSON.parse(text()) } catch (_) { win.dawnMeta = null }
        }
    }
    FileView {
        path: win.share + "/companion/reaper.json"
        onLoaded: {
            try { win.sprites = JSON.parse(text()) } catch (_) { win.sprites = null }
        }
    }

    // reaperd's system feed, only for the battery: a draining laptop gets a still desktop.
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
            win.lowBattery = !!(fresh && v.battery !== null && v.battery < 20 && v.charging === false)
        }
        onLoadFailed: win.lowBattery = false
    }
    Timer {
        interval: 5000
        running: feed.path.length > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: feed.reload()
    }

    Image {
        anchors.fill: parent
        source: "file://" + win.share + (Mode.day ? "/wallpaper-day.png" : "/wallpaper.png")
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: false
        visible: !scenes.ready
    }

    DayNight {
        id: scenes
        anchors.fill: parent
        share: win.share
        nightMeta: win.meta
        dayMeta: win.dayMeta
        duskMeta: win.duskMeta
        dawnMeta: win.dawnMeta
        sprites: win.sprites
        day: Mode.day
        phase: Mode.phase
        duration: Motion.ms(3200)
        parallax: win.parallax
        running: !win.still
        mood: win.hour >= 1 && win.hour < 6 ? "sleeping" : "idle"
    }
}
