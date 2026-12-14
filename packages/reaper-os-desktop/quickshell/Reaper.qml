// What the reaper on the hill is feeling, shared by the desktop. He looks up
// when a notification comes, startles at a critical one, worries when the
// battery runs low, perks up when you plug in, a new Reaper OS is out or you
// take a screenshot, gets to work while the screen is being recorded, dozes when you've been away
// for two minutes (hypridle tells the shell) and sleeps through the small
// hours, and while you play a game (GameMode.qml). When he has nothing else to
// feel, the weather reaches him: he hunches against the rain, his breath
// shows in the snow and he shakes it off now and then, and the first crack
// of a storm (and one a minute after that at most) makes him flinch.
// The strongest feeling wins:
//   alert > concerned > excited > working > curious > sleeping > rain/snow > idle
// Quiet hours keep him calm too: only critical notifications reach him.
// He gets to know you (Bond.qml): in the first week any notification makes
// him flinch for a moment; after a month he's glad to see you once a day,
// when you log in or unlock. After a week he knows your hours: up past your
// usual time at night, he lights a lantern and keeps you company instead of
// sleeping; in at an hour you hardly ever are, he's surprised to see you.
// On the day he met you, a year on and every year after, he's glad to see
// you whatever stage you're at, and the dashboard says so.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import "bond.js" as B

Singleton {
    id: reaper
    property bool startled: false      // a critical notification, for a few seconds
    property bool flinched: false      // still wary of you: a notification, for a moment
    property bool noticing: false      // any other notification, or a panel opening
    property bool cheered: false       // just plugged in
    property bool lowPower: false
    property bool away: false          // no input for a while
    property bool locked: false        // the lock screen is up (LockScreen.qml)
    property bool busy: false          // the screen is being recorded (Capture.qml)
    property int hour: new Date().getHours()
    // The graveyard's season follows the month (northern: spring from March,
    // summer from June, autumn from September, winter from December) unless
    // Settings > Look picks one. Snow falls on the hill all winter.
    property int month: new Date().getMonth()
    readonly property string season: Look.season !== "auto" ? Look.season
        : month < 2 || month === 11 ? "winter" : month < 5 ? "spring" : month < 8 ? "summer" : "autumn"
    readonly property bool winter: season === "winter"
    onHourChanged: month = new Date().getMonth()
    readonly property bool keepingWatch: Bond.ready && !away && !locked && B.late(Bond.data, hour)

    // The weather on the hill: Weather.qml once a town is named, the season's
    // snow otherwise (the same rule the wallpaper uses).
    readonly property bool rainy: Weather.sky === "rain" || Weather.sky === "storm"
    readonly property bool snowy: Weather.shown ? Weather.sky === "snow" : winter
    property bool thundered: false     // a lightning strike, for a moment
    // Music playing anywhere: he closes his eyes and nods along.
    readonly property bool music: (Mpris.players ? Mpris.players.values : []).some(p => p && p.isPlaying)
    readonly property string mood: (startled || flinched || thundered) ? "alert"
                                 : lowPower ? "concerned"
                                 : cheered ? "excited"
                                 : (busy || Hourglass.focus) ? "working"
                                 : noticing ? "curious"
                                 : GameMode.on ? "sleeping"
                                 : music && !locked ? "listening"
                                 : (away || (hour >= 1 && hour < 6 && !keepingWatch)) ? "sleeping"
                                 : rainy ? "rain"
                                 : snowy ? "snow"
                                 : "idle"

    function notice(urgency) {
        if (urgency >= 2) { startled = true; startledFor.restart() }
        else if (!Quiet.active) {
            noticing = true; noticingFor.restart()
            if (Bond.ready && Bond.stage === 0) { flinched = true; flinchedFor.restart() }
        }
    }
    // A panel opening is a glance, not a fright.
    function glance() { noticing = true; noticingFor.restart() }
    property bool wasCharging: false
    function setPower(battery, charging) {
        lowPower = battery >= 0 && battery < 20 && !charging
        if (charging && !wasCharging && battery >= 0) { cheered = true; cheeredFor.restart() }
        wasCharging = charging
    }
    // Good news for him too, like a new Reaper OS being out.
    function cheer() { cheered = true; cheeredFor.restart() }
    // Lightning over the hill (DayNight.qml). He jumps at the first strike of
    // a storm, then only once a minute: he gets used to it.
    property double lastThunder: 0
    function thunder() {
        if (away || locked || GameMode.on) return
        const now = Date.now()
        if (now - lastThunder < 60000) return
        lastThunder = now
        thundered = true; thunderedFor.restart()
    }
    // An old friend waves when you're back: once a day, at login or unlock.
    property string surprisedOn: ""
    function welcome() {
        if (locked) return
        const now = new Date()
        if (Bond.greet()) cheer()
        else if (Bond.ready && surprisedOn !== B.dayOf(now) && B.early(Bond.data, now.getHours())) {
            surprisedOn = B.dayOf(now)
            glance()
        }
    }
    onLockedChanged: welcome()
    Connections {
        target: Bond
        function onArrived() { reaper.welcome() }
    }
    function doze() { away = true }
    function wake() { away = false }

    Timer { id: startledFor; interval: 5000; onTriggered: reaper.startled = false }
    Timer { id: flinchedFor; interval: 1200; onTriggered: reaper.flinched = false }
    Timer { id: thunderedFor; interval: 900; onTriggered: reaper.thundered = false }
    Timer { id: noticingFor; interval: 4000; onTriggered: reaper.noticing = false }
    Timer { id: cheeredFor; interval: 3500; onTriggered: reaper.cheered = false }
    Timer {
        interval: 60000
        repeat: true
        running: true
        onTriggered: reaper.hour = new Date().getHours()
    }
}
