// Game mode, shared by the desktop. While a game fills the focused screen
// (reaper-game check says which windows are games), reaper-game takes the
// blur and window animations off and asks GameMode to work for it; here,
// desktop sounds and all but critical notifications are held (Quiet.active)
// and the reaper sleeps. The wallpaper and bar already stop under a
// fullscreen window. Leaving the game puts everything back.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: gm
    property bool on: false
    property string title: ""            // the window class, for the dashboard
    readonly property bool enabled: Quickshell.env("REAPER_GAME_MODE") !== "0"
    readonly property var workspace: Hyprland.focusedMonitor ? Hyprland.focusedMonitor.activeWorkspace : null
    readonly property bool fullscreen: workspace !== null && workspace.hasFullscreen === true

    onFullscreenChanged: settle.restart()
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name === "activewindow" || e.name === "fullscreen" || e.name === "workspace") settle.restart()
        }
    }
    // Lets Hyprland finish going fullscreen before asking.
    Timer { id: settle; interval: 400; onTriggered: gm.check() }

    property bool again: false
    function check() {
        if (!enabled) return
        if (!fullscreen) { set(false, ""); return }
        if (probe.running) { again = true; return }
        probe.running = true
    }
    Process {
        id: probe
        command: ["reaper-game", "check"]
        stdout: StdioCollector { id: said }
        onExited: {
            const t = said.text.trim()
            gm.set(t.indexOf("on ") === 0, t.slice(3))
            if (gm.again) { gm.again = false; gm.check() }
        }
    }
    function set(value, name) {
        gm.title = value ? name : ""
        if (!value && !Quiet.on && !Hourglass.focus && !Sharing.screen) Quiet.held = 0   // what came in stays in the list
        if (value === on) return
        on = value
        Quickshell.execDetached(["reaper-game", value ? "on" : "off"])
    }
}
