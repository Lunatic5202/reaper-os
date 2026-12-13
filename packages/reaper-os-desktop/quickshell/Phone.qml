// Your phone, through KDE Connect (reaper-phone). With no KDE Connect nothing
// runs here after one look at the start; with it, the bar asks every 30 s
// which paired phone is in reach and its battery. Its notifications reach the
// desktop by themselves, as KDE Connect's.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: ph
    property bool installed: false
    property string name: ""            // the phone in reach, "" when none
    property int battery: -1
    property bool charging: false
    readonly property bool here: name.length > 0

    function ask() { if (!probe.running) probe.running = true }
    Process {
        id: probe
        running: true
        command: ["reaper-phone", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim()
                ph.installed = t !== "none" && t.length > 0
                const f = t.split("\t")
                ph.name = f.length >= 3 ? f[0] : ""
                ph.battery = f.length >= 3 ? (parseInt(f[1]) >= 0 ? parseInt(f[1]) : -1) : -1
                ph.charging = f.length >= 3 && f[2] === "true"
            }
        }
    }
    Timer { interval: 30000; repeat: true; running: ph.installed; onTriggered: ph.ask() }
    function open() { Quickshell.execDetached(["reaper-phone", "open"]) }
    function ring() { Quickshell.execDetached(["reaper-phone", "ring"]) }
}
