// Who is listening or watching, once for the whole desktop: app streams
// recording sound or video, and the portal's screen-sharing stream
// (xdg-desktop-portal-hyprland names it xdph-...). Only streams and video
// nodes are bound, a handful at most. The bar shows them, and while the
// screen is shared notifications are held (Quiet.active), so nothing private
// pops up in a call or a presentation. Afterwards one notice says how many
// came in.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: sh
    readonly property var watched: Pipewire.ready ? Pipewire.nodes.values.filter(n => n.isStream || !n.audio) : []
    PwObjectTracker { objects: sh.watched }
    function cls(n) { return n.properties ? (n.properties["media.class"] || "") : "" }
    function app(n) {
        const p = n.properties || {}
        return p["application.name"] || p["node.description"] || p["node.name"] || "an app"
    }
    function users(c) {
        const names = []
        for (const n of sh.watched) {
            // A level meter (a monitor) and a passive stream (Clean up my
            // voice listening to the microphone for apps) aren't an app listening.
            const p = n.properties || {}
            if (sh.cls(n) !== c || p["stream.monitor"] === "true" || p["node.passive"] === "true") continue
            const a = sh.app(n)
            if (names.indexOf(a) < 0) names.push(a)
        }
        return names
    }
    readonly property var micApps: users("Stream/Input/Audio")
    readonly property var cameraApps: users("Stream/Input/Video")
    readonly property bool screen: watched.some(n => {
        const p = n.properties || {}
        return sh.cls(n) === "Video/Source" && /^xdph-/.test(p["node.name"] || p["media.name"] || "")
    })
    // Sharing over: say what was held, unless something else still holds them.
    onScreenChanged: {
        if (screen) return
        const held = Quiet.held
        if (Quiet.on || Quiet.nightOn || GameMode.on || Hourglass.focus) return
        Quiet.held = 0                                   // what came in stays in the list
        if (held > 0)
            Quickshell.execDetached(["notify-send", "-a", "Reaper OS", "Sharing over",
                                     held + (held === 1 ? " notification" : " notifications") + " came in while you shared your screen. They're in the dashboard."])
    }
}
