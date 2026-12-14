// Once, when game mode starts (GameMode.qml): a small plate unfolds in the
// top right corner of the game's screen, the reaper snuffs out his lantern
// and settles down to sleep, and it wishes you good hunting. It takes no
// clicks and no keys, plays once in under three seconds and is gone; with
// reduced motion (REAPER_REDUCED_MOTION=1) or REAPER_GAME_CUTIN=0 it never shows.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    readonly property string dir: "/usr/share/reaper-os/gamemode"
    readonly property bool wanted: !Motion.reduced && Quickshell.env("REAPER_GAME_CUTIN") !== "0"
    // Sheet layout, kept in step with art/gamemode_art.py (gamemode.json).
    readonly property int cellW: 136
    readonly property int cellH: 66
    readonly property int frames: 32
    readonly property int fps: 12
    property bool playing: false
    property int frame: 0

    Connections {
        target: GameMode
        function onOnChanged() { if (GameMode.on && root.wanted) root.play() }
    }
    function play() { frame = 0; playing = true }

    Timer {
        interval: Math.round(1000 / root.fps)
        repeat: true
        running: root.playing
        onTriggered: {
            if (root.frame + 1 >= root.frames) root.playing = false
            else root.frame += 1
        }
    }

    LazyLoader {
        active: root.playing
        PanelWindow {
            id: cutWin
            screen: {
                const m = Hyprland.focusedMonitor
                for (const s of Quickshell.screens) if (m && s.name === m.name) return s
                return Quickshell.screens[0]
            }
            // Whole pixels: three screen pixels to one art pixel, two on small screens,
            // and with fractional scaling the nearest whole number of real pixels.
            readonly property int base: screen && screen.height >= 1000 ? 3 : 2
            readonly property real k: cut.k
            anchors { top: true; right: true }
            margins { top: 24; right: 24 }
            implicitWidth: root.cellW * k
            implicitHeight: root.cellH * k
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-game"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}
            Item {
                id: cut
                readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(cutWin.base, Math.round(cutWin.base * d)) / d }
                anchors.fill: parent
                clip: true
                Image {
                    source: "file://" + root.dir + "/gamemode.png"
                    smooth: false
                    x: -root.frame * root.cellW * cut.k
                    width: sourceSize.width * cut.k
                    height: sourceSize.height * cut.k
                }
            }
        }
    }
}
