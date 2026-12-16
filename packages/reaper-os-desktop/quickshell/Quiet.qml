// Quiet hours for notifications, shared by the whole desktop. While quiet,
// only critical notifications pop up; the rest are counted (held) and stay
// in the list your apps keep. The setting lives in ~/.local/state/reaper-os/quiet
// so it survives a restart, as "on", "off" or "on UNTIL" (Unix seconds) when
// it was turned on for a while ("quiet 1h" in the launcher).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: quiet
    property bool on: false
    property real until: 0                   // Unix ms when a quiet for a while ends; 0: until turned off
    property int held: 0
    // Holding back now: quiet hours, a game filling the screen (GameMode.qml) or
    // the hourglass turned for focus.
    readonly property bool active: on || GameMode.on || Hourglass.focus
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/reaper-os"

    function set(value) {
        on = value
        until = 0
        if (!value) held = 0
        write(value ? "on" : "off")
    }
    // Quiet for a while, then notifications come back by themselves.
    function setFor(seconds) {
        on = true
        until = Date.now() + seconds * 1000
        write("on " + Math.round(until / 1000))
    }
    function write(line) {
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf "%s\\n" "$2" > "$1/quiet"', "sh", stateDir, line])
    }
    function parse(t) {
        const f = t.trim().split(/\s+/)
        const end = f[0] === "on" && f.length > 1 ? Number(f[1]) * 1000 : 0
        if (end > 0 && end <= Date.now()) { set(false); return }
        on = f[0] === "on"
        until = on ? end : 0
    }
    Timer {
        running: quiet.on && quiet.until > 0
        interval: 15000; repeat: true; triggeredOnStart: true
        onTriggered: if (Date.now() >= quiet.until) quiet.set(false)
    }
    function toggle() { set(!on) }

    FileView {
        path: quiet.stateDir + "/quiet"
        printErrors: false
        onLoaded: quiet.parse(text())
    }
}
