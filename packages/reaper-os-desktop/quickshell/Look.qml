// How the desktop reads, in one place, and how to change it. Settings > Look
// and Settings > Access write here; every panel takes its fonts and text
// sizes from it, so a change shows everywhere at once and stays after a
// restart. The choices live in ~/.config/reaper-os/look as plain lines,
// "key value", so a script or you can set them too.
//
//   font      pixel | blackletter | clear | reading | terminal
//   size      text size in percent, 80 to 160
//   titles    blackletter | plain       how panel titles are set
//   motion    full | reduced            reduced: animations finish at once
//   cursor    24 | 48 | 64 | 96         the pointer's size (whole-pixel steps of the Reaper pointers)
//   season    auto | spring | summer | autumn | winter   the graveyard's season (auto: by the month)
//   sync      on | off                  adaptive sync for fullscreen games and video
//   tearing   on | off                  game mode lets the game's window tear, for the lowest latency
//   clock     24 | 12                   the time as 21:30, or as 9:30 PM
//   nights    on | off                  quiet notifications every night, 23:00 to 07:00 (Quiet.qml)
//   resume    on | off                  offer last session's apps back at the start (Resume.qml)
//   screen NAME bar off                 no top bar on that screen (DP-1, HDMI-A-1...)
//   screen NAME reaper off              the reaper keeps off that screen's graveyard
//   screen NAME time night|dawn|day|dusk   that screen's graveyard keeps one hour
//   screen NAME season spring|summer|autumn|winter   and one season
//
// Whether GTK and Qt apps wear the graveyard palette is reaper-apptheme's to
// keep (on or off in ~/.config/reaper-os/apptheme.mode); "apps" here mirrors it.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: look

    property string font: "pixel"
    property int size: 100
    property string titles: "blackletter"
    property bool reduceMotion: false
    property int cursor: 24
    property bool apps: true
    property string season: "auto"
    // The weather outside in the graveyard, once a town is named on the dashboard.
    property bool weatherScene: true
    // Games: adaptive sync when a game or video fills the screen (Hyprland's
    // vrr 3), and, if asked, tearing for the lowest latency. reaper-game reads
    // "tearing" from the file itself when a game goes fullscreen.
    property bool sync: true
    property bool tearing: false
    // The time in the bar, the dashboard, notes and on the lock screen.
    property bool clock12: false
    readonly property string timeFormat: clock12 ? "h:mm AP" : "hh:mm"
    // Quiet notifications every night, 23:00 to 07:00.
    property bool nights: false
    // A new session offers to open the apps from the last one again.
    property bool resume: true
    readonly property var seasons: ["auto", "spring", "summer", "autumn", "winter"]
    // Each screen's own choices, by its name: { bar: false, time: "dusk", season: "winter" }.
    // Only what differs from the default is kept.
    property var screens: ({})
    readonly property var times: ["auto", "night", "dawn", "day", "dusk"]
    // A screen's name as Hyprland gives it (DP-1, HDMI-A-1, eDP-1). Names that
    // are also the built-in parts of a JavaScript object are refused, so a
    // stray line in the file can't change every screen at once.
    function screenName(name) {
        return /^[A-Za-z0-9_.-]{1,40}$/.test(name) && ["__proto__", "constructor", "prototype", "toString", "valueOf", "hasOwnProperty"].indexOf(name) < 0
    }
    function own(name) { return Object.prototype.hasOwnProperty.call(screens, name) ? screens[name] : null }
    function screenBar(name) { const o = own(name); return !o || o.bar !== false }
    // With two screens, the reaper can keep to one of them.
    function screenReaper(name) { const o = own(name); return !o || o.reaper !== false }
    function screenTime(name) { const o = own(name); return o && o.time ? o.time : "auto" }
    function screenSeason(name) { const o = own(name); return o && o.season ? o.season : "auto" }
    function setScreen(name, key, value) {
        if (!look.screenName(name)) return
        const all = Object.assign({}, screens)
        const o = Object.assign({}, own(name) || {})
        if (key === "bar") { if (value) delete o.bar; else o.bar = false }
        else if (key === "reaper") { if (value) delete o.reaper; else o.reaper = false }
        else if (key === "time") { if (times.indexOf(value) > 0) o.time = value; else delete o.time }
        else if (key === "season") { if (seasons.indexOf(value) > 0) o.season = value; else delete o.season }
        else return
        if (Object.keys(o).length) all[name] = o; else delete all[name]
        screens = all
        save()
    }

    // The fonts on offer, in the order Settings shows them: id, name, family,
    // how big it has to be set to match the old monospace at the same number
    // (pixel fonts are drawn small on their em, so they need more), and
    // whether it has a real bold (a made-up bold smears a pixel font).
    readonly property var fonts: [
        ["pixel", "Pixel", "Jersey 10", 1.45, false],
        ["blackletter", "Blackletter", "Jacquarda Bastarda 9", 1.5, false],
        ["clear", "Clear", "Atkinson Hyperlegible", 1.08, true],
        ["reading", "Easy reading", "Lexend", 1.0, true],
        ["terminal", "Terminal", "monospace", 1.0, true]
    ]
    readonly property var current: fonts.find(f => f[0] === font) || fonts[0]
    readonly property string family: current[2]
    readonly property bool bold: current[4]
    readonly property string titleFamily: titles === "blackletter" && font !== "terminal" ? "Jacquard 12" : family
    readonly property real scale: current[3] * size / 100
    // Jacquard 12 is drawn on a 21 pixel grid: titles stay sharp at 21 and 42
    // (the titles ask for 18).
    readonly property real titleScale: titleFamily === "Jacquard 12" ? (size >= 130 ? 42 : 21) / 18 : scale
    readonly property var sizes: [80, 90, 100, 115, 130, 150]
    readonly property var cursors: [24, 48, 64, 96]

    readonly property string confDir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/reaper-os"

    function set(key, value) {
        if (key === "font") font = value
        else if (key === "size") size = Math.max(80, Math.min(160, value))
        else if (key === "titles") titles = value
        else if (key === "season") season = seasons.indexOf(value) >= 0 ? value : "auto"
        else if (key === "weather") weatherScene = !!value
        else if (key === "sync") { sync = !!value; applySync() }
        else if (key === "tearing") tearing = !!value
        else if (key === "clock") clock12 = value === 12 || value === "12"
        else if (key === "nights") nights = !!value
        else if (key === "resume") resume = !!value
        else if (key === "screen") { setScreen(value[0], value[1], value[2]); return }
        else if (key === "motion") { reduceMotion = value === "reduced"; applyMotion() }
        else if (key === "cursor") { cursor = value; applyCursor() }
        else if (key === "apps") { apps = !!value; Quickshell.execDetached(["reaper-apptheme", apps ? "on" : "off"]); return }
        save()
    }
    // Windows open and move without Hyprland's animations too.
    function applyMotion() {
        Quickshell.execDetached(["hyprctl", "eval", "hl.config({ animations = { enabled = " + (reduceMotion ? "false" : "true") + " } })"])
    }
    function applySync() {
        Quickshell.execDetached(["hyprctl", "eval", "hl.config({ misc = { vrr = " + (sync ? 3 : 0) + " } })"])
    }
    // Hyprland starts the pointer at 24; a bigger one is put back each login.
    function applyCursor() {
        Quickshell.execDetached(["sh", "-c", 'hyprctl setcursor "${XCURSOR_THEME:-Reaper}" "$1" >/dev/null 2>&1; gsettings set org.gnome.desktop.interface cursor-size "$1" 2>/dev/null', "sh", String(cursor)])
    }
    function reset() {
        font = "pixel"; size = 100; titles = "blackletter"; season = "auto"; weatherScene = true; screens = ({})
        tearing = false; clock12 = false; nights = false; resume = true
        if (!sync) { sync = true; applySync() }
        if (reduceMotion) { reduceMotion = false; applyMotion() }
        set("cursor", 24)
        if (!apps) set("apps", true)
    }
    function save() {
        const out = ["font " + font, "size " + size, "titles " + titles,
                     "motion " + (reduceMotion ? "reduced" : "full"), "cursor " + cursor,
                     "season " + season, "weather " + (weatherScene ? "on" : "off"),
                     "sync " + (sync ? "on" : "off"), "tearing " + (tearing ? "on" : "off"),
                     "clock " + (clock12 ? "12" : "24"), "nights " + (nights ? "on" : "off"),
                     "resume " + (resume ? "on" : "off")]
        for (const n in screens) {
            const o = screens[n]
            if (o.bar === false) out.push("screen " + n + " bar off")
            if (o.reaper === false) out.push("screen " + n + " reaper off")
            if (o.time) out.push("screen " + n + " time " + o.time)
            if (o.season) out.push("screen " + n + " season " + o.season)
        }
        const lines = out.join("\n") + "\n"
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf "%s" "$2" > "$1/look"', "sh", confDir, lines])
    }

    // GTK apps take the pointer from gsettings: give them the Reaper one,
    // unless you've picked another yourself.
    Component.onCompleted: Quickshell.execDetached(["sh", "-c",
        "case \"$(gsettings get org.gnome.desktop.interface cursor-theme 2>/dev/null)\" in \"'Adwaita'\"|\"'default'\") gsettings set org.gnome.desktop.interface cursor-theme Reaper;; esac"])

    FileView {
        path: look.confDir + "/look"
        printErrors: false
        onLoaded: {
            const scr = {}
            for (const line of text().split("\n")) {
                const sm = line.trim().match(/^screen\s+([A-Za-z0-9_.-]{1,40})\s+(bar|reaper|time|season)\s+(\S+)$/)
                if (sm) {
                    if (!look.screenName(sm[1])) continue
                    const o = scr[sm[1]] || (scr[sm[1]] = {})
                    if (sm[2] === "bar" && sm[3] === "off") o.bar = false
                    else if (sm[2] === "reaper" && sm[3] === "off") o.reaper = false
                    else if (sm[2] === "time" && look.times.indexOf(sm[3]) > 0) o.time = sm[3]
                    else if (sm[2] === "season" && look.seasons.indexOf(sm[3]) > 0) o.season = sm[3]
                    continue
                }
                const m = line.trim().match(/^(\w+)\s+(\S+)$/)
                if (!m) continue
                const k = m[1], v = m[2]
                if (k === "font" && look.fonts.some(f => f[0] === v)) look.font = v
                else if (k === "size" && +v >= 80 && +v <= 160) look.size = +v
                else if (k === "titles" && (v === "blackletter" || v === "plain")) look.titles = v
                else if (k === "season" && look.seasons.indexOf(v) >= 0) look.season = v
                else if (k === "weather") look.weatherScene = v !== "off"
                else if (k === "sync") look.sync = v !== "off"
                else if (k === "tearing") look.tearing = v === "on"
                else if (k === "clock") look.clock12 = v === "12"
                else if (k === "nights") look.nights = v === "on"
                else if (k === "resume") look.resume = v !== "off"
                else if (k === "motion") look.reduceMotion = v === "reduced"
                else if (k === "cursor" && look.cursors.indexOf(+v) >= 0) look.cursor = +v
            }
            for (const n in scr) if (!Object.keys(scr[n]).length) delete scr[n]
            look.screens = scr
            if (look.cursor !== 24) look.applyCursor()
            if (look.reduceMotion) look.applyMotion()
            if (!look.sync) look.applySync()
        }
    }

    FileView {
        path: look.confDir + "/apptheme.mode"
        printErrors: false
        onLoaded: look.apps = text().trim() !== "off"
    }
}
