// The touchpad, through `reaper-settings touchpad`: off while a mouse does
// the work, back on at the next sign-in. The touchpad key and Settings switch
// it too; the launcher looks each time it opens, so nothing polls.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: pad
    property bool can: false               // Hyprland lists a touchpad
    property bool on: true

    // The line of `reaper-settings touchpad`: touchpad, on|off|none.
    function parse(text) {
        for (const line of String(text).split("\n")) {
            const f = line.split("\t")
            if (f[0] === "touchpad" && f.length >= 2)
                return { can: f[1] === "on" || f[1] === "off", on: f[1] !== "off" }
        }
        return { can: false, on: true }
    }
    function look() { if (!read.running) read.running = true }
    function toggle() {
        if (act.running || !can) return
        act.command = ["reaper-settings", "touchpad", on ? "off" : "on"]
        act.running = true
    }

    Process {
        id: read
        command: ["reaper-settings", "touchpad"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const a = pad.parse(text)
                pad.can = a.can; pad.on = a.on
            }
        }
    }
    Process {
        id: act
        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim().split("\n").pop() || ""
                if (out.startsWith("fail\t"))
                    Quickshell.execDetached(["notify-send", "-a", "Reaper OS", "-i", "input-touchpad", "The touchpad didn't switch", out.slice(5)])
                pad.look()
            }
        }
    }
}
