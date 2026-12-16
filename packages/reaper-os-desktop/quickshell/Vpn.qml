// Your VPNs, from NetworkManager through `reaper-settings vpns`: the bar
// shows a key while one is on, and the launcher can switch each on or off.
// Read once at login, again whenever NetworkManager says something changed
// (Portal.qml's watch, so there's one `nmcli monitor`), and when the
// launcher opens. Settings > Wi-Fi adds and forgets them.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: vpn
    property var list: []                  // { name, active, kind }
    readonly property var on: list.filter(v => v.active).map(v => v.name)

    // The lines of `reaper-settings vpns`: vpn, on (0|1), kind, name.
    function parse(text) {
        const out = []
        for (const line of String(text).split("\n")) {
            const f = line.split("\t")
            if (f[0] === "vpn" && f.length >= 4) out.push({ active: f[1] === "1", kind: f[2], name: f.slice(3).join("\t") })
        }
        return out
    }
    function look() { if (!read.running) read.running = true }
    function toggle(name) {
        const v = list.find(x => x.name === name)
        if (!v || act.running) return
        act.command = ["reaper-settings", v.active ? "vpn-down" : "vpn-up", name]
        act.running = true
    }

    // The quick settings tile: off if one's on, else the first you added.
    function quick() {
        const v = list.find(x => x.active) || list[0]
        if (v) toggle(v.name)
    }

    Process {
        id: read
        command: ["reaper-settings", "vpns"]
        running: true
        stdout: StdioCollector { onStreamFinished: vpn.list = vpn.parse(text) }
    }
    Timer { id: soon; interval: 700; onTriggered: vpn.look() }
    Connections { target: Portal; function onChanged() { soon.restart() } }
    // Says how it went: a VPN that won't come up should say why.
    Process {
        id: act
        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim().split("\n").pop() || ""
                if (out.startsWith("fail\t"))
                    Quickshell.execDetached(["notify-send", "-a", "Reaper OS", "-i", "network-vpn", "The VPN didn't switch", out.slice(5)])
                vpn.look()
            }
        }
    }
}
