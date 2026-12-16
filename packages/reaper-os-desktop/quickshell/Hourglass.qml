// The hourglass: a timer you start from the launcher ("timer 25", "timer
// 90s", "timer 1h"). The bar shows the sand running down and the time left;
// a click on it, or "> stop the hourglass", stops it. When it runs out you
// get a notification, with its chime, and a candle is lit on the hill
// (Bond.qml); at the third in a day, and every third after, the reaper
// cheers. Nothing ticks while it isn't running.
// Turned for focus ("focus", "focus 50", or Focus in the launcher), the bar
// shows a lantern burning down instead, notifications and desktop sounds wait
// (Quiet.active) and the reaper works beside you; when it runs out he tells
// you how many notifications came in meanwhile.
pragma Singleton
import QtQuick
import Quickshell
import "bond.js" as B

Singleton {
    id: hg
    property real endsAt: 0            // ms since the epoch, 0 when stopped
    property int total: 0              // seconds it was turned for
    property string label: ""          // "25 minutes"
    property bool focus: false         // turned for focus, not just a timer
    property int left: 0               // seconds still to run
    readonly property bool running: endsAt > 0
    readonly property real progress: total > 0 ? 1 - left / total : 0

    function words(s) {
        if (s % 3600 === 0) return (s / 3600) + (s === 3600 ? " hour" : " hours")
        if (s % 60 === 0) return (s / 60) + (s === 60 ? " minute" : " minutes")
        if (s < 60) return s + (s === 1 ? " second" : " seconds")
        return Math.floor(s / 60) + " min " + (s % 60) + " s"
    }
    function start(seconds, forFocus) {
        seconds = Math.max(1, Math.min(24 * 3600, Math.round(seconds)))
        total = seconds
        label = words(seconds)
        endsAt = Date.now() + seconds * 1000
        left = seconds
        focus = forFocus === true
    }
    function stop() {
        const was = focus
        endsAt = 0; left = 0; total = 0; focus = false
        if (was && !Quiet.on && !GameMode.on && !Sharing.screen) Quiet.held = 0   // what came in stays in the list
    }

    Timer {
        interval: 1000
        repeat: true
        running: hg.running
        onTriggered: {
            hg.left = Math.max(0, Math.ceil((hg.endsAt - Date.now()) / 1000))
            if (hg.left > 0) return
            const l = hg.label, wasFocus = hg.focus, held = Quiet.held
            hg.stop()
            const today = Bond.candle()
            if (B.streak(Bond.data)) Reaper.cheer()
            Quickshell.execDetached(["notify-send", "--app-name", "Reaper OS", "--icon", "reaper-os",
                                     "--category", "reaper.timer", wasFocus ? "Focus done" : "Time's up",
                                     (wasFocus ? l + " of focus. " + (held === 0 ? "Nothing came in meanwhile."
                                                                     : held + (held === 1 ? " notification" : " notifications") + " came in meanwhile, in the dashboard.")
                                               : "Your " + l + " timer has run out.")
                                     + (today >= 3 ? " That's " + today + " today." : "")])
        }
    }
}
