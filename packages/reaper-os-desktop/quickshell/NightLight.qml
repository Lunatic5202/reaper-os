// Night light: warms the screen with hyprsunset. Off, on, or "at night" (on
// whenever the desktop is in night mode, by the clock or by your choice).
// The setting lives in ~/.local/state/reaper-os/nightlight so it survives a
// restart; hyprsunset runs only while the light is on.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: nl
    property string setting: "off"          // off | on | night
    property int temperature: 4000          // kelvin
    readonly property bool active: setting === "on" || (setting === "night" && !Mode.day)
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/reaper-os"

    function set(value) {
        setting = value
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf "%s\\n" "$2" > "$1/nightlight"', "sh", stateDir, value])
    }
    // off, then at night, then always, then off again.
    function cycle() { set(setting === "off" ? "night" : setting === "night" ? "on" : "off") }

    FileView {
        path: nl.stateDir + "/nightlight"
        printErrors: false
        onLoaded: {
            const v = text().trim()
            if (v === "on" || v === "night" || v === "off") nl.setting = v
        }
    }

    Process {
        id: sunset
        running: nl.active
        command: ["hyprsunset", "-t", String(nl.temperature)]
        // If it stops on its own while it should be on, try again a little later.
        onExited: if (nl.active) again.restart()
    }
    Timer { id: again; interval: 3000; onTriggered: if (nl.active) sunset.running = true }
}
