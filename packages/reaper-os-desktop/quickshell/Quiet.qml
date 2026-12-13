// Quiet hours for notifications, shared by the whole desktop. While quiet,
// only critical notifications pop up; the rest are counted (held) and stay
// in the list your apps keep. The setting lives in ~/.local/state/reaper-os/quiet
// so it survives a restart.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: quiet
    property bool on: false
    property int held: 0
    // Holding back now: quiet hours, a game filling the screen (GameMode.qml) or
    // the hourglass turned for focus.
    readonly property bool active: on || GameMode.on || Hourglass.focus
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/reaper-os"

    function set(value) {
        on = value
        if (!value) held = 0
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf "%s\\n" "$2" > "$1/quiet"', "sh", stateDir, value ? "on" : "off"])
    }
    function toggle() { set(!on) }

    FileView {
        path: quiet.stateDir + "/quiet"
        printErrors: false
        onLoaded: quiet.on = text().trim() === "on"
    }
}
