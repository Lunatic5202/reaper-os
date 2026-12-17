// The screen's turning on a 2-in-1 laptop, through `reaper-rotate status`:
// free to follow the accelerometer, or locked as it is. The launcher looks
// each time it opens; a computer with no accelerometer shows nothing.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: rot
    property bool can: false               // there is an accelerometer
    property bool locked: false

    // The line of `reaper-rotate status`: rotation, locked|free|none.
    function parse(text) {
        for (const line of String(text).split("\n")) {
            const f = line.split("\t")
            if (f[0] === "rotation" && f.length >= 2)
                return { can: f[1] === "locked" || f[1] === "free", locked: f[1] === "locked" }
        }
        return { can: false, locked: false }
    }
    function look() { if (!read.running) read.running = true }
    function toggle() {
        if (act.running || !can) return
        act.command = ["reaper-rotate", locked ? "unlock" : "lock"]
        act.running = true
    }

    Process {
        id: read
        command: ["reaper-rotate", "status"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const a = rot.parse(text)
                rot.can = a.can; rot.locked = a.locked
            }
        }
    }
    Process {
        id: act
        onExited: rot.look()
    }
}
