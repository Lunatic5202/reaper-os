// Airplane mode, through `reaper-settings airplane`: every radio off at
// once. The laptop's airplane key, quick settings and the launcher switch
// it, the bar shows a plane while it's on and the popup says which way it
// went. `rfkill event` wakes it only when a radio changes, so nothing polls.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: air
    property bool can: false               // rfkill knows at least one radio
    property bool on: false
    // Set once the first read is in, so the popup doesn't show at login.
    property bool ready: false

    // The line of `reaper-settings airplane`: airplane, on|off|none.
    function parse(text) {
        for (const line of String(text).split("\n")) {
            const f = line.split("\t")
            if (f[0] === "airplane" && f.length >= 2)
                return { can: f[1] === "on" || f[1] === "off", on: f[1] === "on" }
        }
        return { can: false, on: false }
    }
    function look() { if (!read.running) read.running = true }
    function toggle() {
        if (act.running || !can) return
        act.command = ["reaper-settings", "airplane", on ? "off" : "on"]
        act.running = true
    }

    Process {
        id: read
        command: ["reaper-settings", "airplane"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const a = air.parse(text)
                air.can = a.can; air.on = a.on; air.ready = true
            }
        }
    }
    Timer { id: soon; interval: 300; onTriggered: air.look() }
    Process {
        command: ["rfkill", "event"]
        running: true
        stdout: SplitParser { onRead: soon.restart() }
    }
    Process {
        id: act
        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim().split("\n").pop() || ""
                if (out.startsWith("fail\t"))
                    Quickshell.execDetached(["notify-send", "-a", "Reaper OS", "-i", "airplane-mode", "Airplane mode didn't switch", out.slice(5)])
                air.look()
            }
        }
    }
}
