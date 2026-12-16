// Quiet hours for notifications, shared by the whole desktop. While quiet,
// only critical notifications pop up; the rest are counted (held) and stay
// in the list your apps keep. The setting lives in ~/.local/state/reaper-os/quiet
// so it survives a restart, as "on", "off" or "on UNTIL" (Unix seconds) when
// it was turned on for a while ("quiet 1h" in the launcher). Settings > Time
// can also make every night quiet, 23:00 to 07:00 (Look.nights); in the
// morning a notification says how many came in overnight.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: quiet
    property bool on: false
    property real until: 0                   // Unix ms when a quiet for a while ends; 0: until turned off
    property int held: 0
    // Inside the night hours with nights turned on, and not ended early tonight.
    property bool night: false
    property bool nightEnded: false
    readonly property bool nightOn: night && !nightEnded
    // Quiet that you can see and end: turned on, or the night's.
    readonly property bool shown: on || nightOn
    // When it ends by itself, in Unix ms; 0 when it waits for you.
    readonly property real endsAt: on ? until : nightOn ? morning() : 0
    // Holding back now: quiet hours, a game filling the screen (GameMode.qml) or
    // the hourglass turned for focus, or the screen shared (Sharing.qml).
    readonly property bool active: on || nightOn || GameMode.on || Hourglass.focus || Sharing.screen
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
    function toggle() { if (shown) end(); else set(true) }
    // Quiet off now, tonight's included (the bar's bell, the tile, "> quiet").
    function end() {
        if (night) nightEnded = true
        set(false)
    }
    function morning() {
        const d = new Date()
        if (d.getHours() >= 7) d.setDate(d.getDate() + 1)
        d.setHours(7, 0, 0, 0)
        return d.getTime()
    }
    // The night hours, looked at twice a minute and when the setting changes.
    function checkNight() {
        const h = new Date().getHours()
        const inside = Look.nights && (h >= 23 || h < 7)
        if (inside === night) return
        night = inside
        if (inside) { nightEnded = false; return }
        const wasHeld = held
        if (!on && !GameMode.on && !Hourglass.focus && !Sharing.screen) held = 0   // what came in stays in the list
        if (wasHeld > 0 && !nightEnded && !on)
            Quickshell.execDetached(["notify-send", "-a", "Reaper OS", h === 7 ? "Morning" : "Quiet night over",
                                     wasHeld + (wasHeld === 1 ? " notification" : " notifications") + " came in overnight. They're in the dashboard."])
        nightEnded = false
    }
    Connections {
        target: Look
        function onNightsChanged() { quiet.checkNight() }
    }
    Timer {
        interval: 30000; repeat: true; running: true; triggeredOnStart: true
        onTriggered: quiet.checkNight()
    }

    FileView {
        path: quiet.stateDir + "/quiet"
        printErrors: false
        onLoaded: quiet.parse(text())
    }
}
