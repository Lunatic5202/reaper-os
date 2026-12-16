// The Wi-Fi hotspot, from NetworkManager through `reaper-settings hotspot`:
// the launcher switches it on and off, a notification gives its name and
// password, and the bar shows a mast while it's on. Read at login, when
// NetworkManager says something changed (Portal.qml's one `nmcli monitor`)
// and when the launcher opens.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: hotspot
    property bool can: false               // there's a Wi-Fi adapter
    property bool on: false
    property string name: ""
    property string password: ""

    // The line of `reaper-settings hotspot`: hotspot, on|off|none, name, password.
    function parse(text) {
        for (const line of String(text).split("\n")) {
            const f = line.split("\t")
            if (f[0] === "hotspot" && f.length >= 2)
                return { can: f[1] === "on" || f[1] === "off", on: f[1] === "on", name: f[2] || "", password: f[3] || "" }
        }
        return { can: false, on: false, name: "", password: "" }
    }
    function look() { if (!read.running) read.running = true }
    function toggle() {
        if (act.running || !can) return
        act.wasOn = on
        act.command = ["reaper-settings", on ? "hotspot-off" : "hotspot-on"]
        act.running = true
    }
    // Once it's on, the notification is how you tell the other device what to join.
    function told() {
        Quickshell.execDetached(["notify-send", "-a", "Reaper OS", "-i", "network-wireless-hotspot", "Sharing your internet",
            "Join " + hotspot.name + " with the password " + hotspot.password])
    }

    Process {
        id: read
        property bool tell: false
        command: ["reaper-settings", "hotspot"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const h = hotspot.parse(text)
                hotspot.can = h.can; hotspot.on = h.on; hotspot.name = h.name; hotspot.password = h.password
                // Told once, when a read first finds it on after you asked.
                if (read.tell && h.on && h.name) { read.tell = false; hotspot.told() }
            }
        }
    }
    Timer { id: soon; interval: 700; onTriggered: hotspot.look() }
    Connections { target: Portal; function onChanged() { soon.restart() } }
    Process {
        id: act
        property bool wasOn: false
        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim().split("\n").pop() || ""
                if (out.startsWith("fail\t"))
                    Quickshell.execDetached(["notify-send", "-a", "Reaper OS", "-i", "network-wireless-hotspot",
                        act.wasOn ? "The hotspot didn't stop" : "The hotspot didn't start", out.slice(5)])
                read.tell = !act.wasOn && !out.startsWith("fail\t")
                hotspot.look()
            }
        }
    }
}
