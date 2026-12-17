// Reaper OS: the living wallpaper. The graveyard scene in parallax layers
// (Scene.qml): changing workspace slides near layers further than far ones,
// a whole art pixel at a time. By day it's an autumn afternoon with crows
// crossing the sky; by night the moon and the stars; at dusk a rust sky with
// the sun sinking behind the old bridge, at dawn a grey one with a pale sun
// (Mode.qml decides, and DayNight.qml dithers one into the next).
//
// Kept light on purpose. Everything runs off one 12 fps clock that only
// moves small sprites and strips, and it stops entirely when the desktop
// can't be seen: a fullscreen window, a tiled window or two or more windows
// on the workspace,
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
    // Settings > Screens can pin this screen to one hour or one season;
    // otherwise it follows the clock and the month like the others.
    readonly property string screenName: screen ? screen.name : ""
    readonly property string pinnedTime: Look.screenTime(screenName)
    readonly property string phase: pinnedTime !== "auto" ? pinnedTime : Mode.phase
    readonly property bool day: pinnedTime !== "auto" ? pinnedTime === "day" : Mode.day
    readonly property string season: Look.screenSeason(screenName) !== "auto" ? Look.screenSeason(screenName) : Reaper.season
    property bool lowBattery: false

    // Hyprland: which workspace this screen shows, and how covered it is.
    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property var workspace: monitor ? monitor.activeWorkspace : null
    readonly property int workspaceId: workspace && workspace.id > 0 ? workspace.id : 1
    readonly property int windowCount: workspace && workspace.toplevels ? workspace.toplevels.values.length : 0
    // One tiled window fills the screen too; one floating window leaves it showing.
    readonly property bool tiledWindow: {
        if (!workspace || !workspace.toplevels) return false
        for (const t of workspace.toplevels.values) {
            const o = t.lastIpcObject
            if (o && o.floating === false) return true
        }
        return false
    }
    readonly property bool covered: (workspace !== null && workspace.hasFullscreen === true) || windowCount >= 2 || tiledWindow
    readonly property string motionMode: Quickshell.env("REAPER_WALLPAPER_MOTION") || "auto"   // auto | always | never
    readonly property bool still: Quickshell.env("REAPER_STILL_WALLPAPER") === "1" || motionMode === "never"
                                  || lowBattery || (motionMode === "auto" && covered)

    // Workspaces 1..5 spread across the parallax range.
    property real parallax: Math.max(-1, Math.min(1, ((workspaceId - 1) % 5) / 2 - 1))
    // Same length and curve as Hyprland's workspace slide, so the graveyard
    // and the windows move together.
    Behavior on parallax { NumberAnimation { duration: Motion.ms(500); easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.ash } }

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
            if (fresh) Reaper.setPower(typeof v.battery === "number" ? v.battery : -1, v.charging === true)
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
        // Let go of the full-size picture once the layers are up (8 MB a screen).
        source: scenes.ready ? "" : "file://" + win.share + (win.day ? "/wallpaper-day.png" : "/wallpaper.png")
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: false
        visible: !scenes.ready
    }

    DayNight {
        id: scenes
        anchors.fill: parent
        share: win.share
        nightMeta: SceneFiles.night
        dayMeta: SceneFiles.day
        duskMeta: SceneFiles.dusk
        dawnMeta: SceneFiles.dawn
        sprites: SceneFiles.sprites
        day: win.day
        phase: win.phase
        duration: Motion.ms(3200)
        parallax: win.parallax
        // Nothing moves behind the lock screen; it runs its own graveyard.
        running: !win.still && !Reaper.locked
        // The reaper on the hill: Reaper.qml decides how he feels.
        mood: Reaper.mood
        // Settings > Screens can keep him to the screens you choose.
        showReaper: Look.screenReaper(win.screenName)
        // What the hill has kept of your time here.
        candles: Bond.candles
        flowers: Bond.flowers
        keepsakeSeed: Bond.seed
        // Up past your usual hour, he keeps watch by lantern light.
        lantern: Reaper.keepingWatch
        // The weather outside, once a town is named; the season's own snow otherwise.
        snow: Weather.shown ? Weather.sky === "snow" : win.season === "winter"
        season: win.season
        weather: Weather.sky
        weatherAmount: Weather.amount
        flashes: !Motion.reduced
        // He jumps at the thunder (Reaper.qml keeps it to once a minute).
        onStruck: Reaper.thunder()
    }
}
