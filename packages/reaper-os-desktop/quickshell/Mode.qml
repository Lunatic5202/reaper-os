// Day or night, shared by the whole desktop. The setting (auto, day or night)
// lives in ~/.local/state/reaper-os/mode, which the reaper-mode command, the
// launcher and the bar all write. In auto, day runs from REAPER_DAY_START to
// REAPER_NIGHT_START (06:00 and 18:00 unless you set them), and the wallpaper
// passes through dawn and dusk for REAPER_TWILIGHT_MINUTES either side of
// each (45 unless you set it; 0 turns them off). `phase` is the scene to show:
// night, dawn, day or dusk.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: mode
    property string setting: "auto"            // auto | day | night
    readonly property bool day: setting === "day" || (setting === "auto" && clockSaysDay)
    readonly property string name: day ? "day" : "night"
    readonly property string phase: setting === "day" ? "day" : setting === "night" ? "night" : clockPhase

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/reaper-os"
    readonly property int dayStart: minutesOf(Quickshell.env("REAPER_DAY_START") || "06:00", 360)
    readonly property int nightStart: minutesOf(Quickshell.env("REAPER_NIGHT_START") || "18:00", 1080)
    readonly property int twilight: Math.max(0, Math.min(180, Number(Quickshell.env("REAPER_TWILIGHT_MINUTES") || 45) || 0))
    property bool clockSaysDay: isDayAt(new Date())
    property string clockPhase: phaseAt(new Date())

    function minutesOf(hhmm, fallback) {
        const m = /^(\d{1,2}):?(\d{2})$/.exec(String(hhmm).trim())
        return m ? Number(m[1]) * 60 + Number(m[2]) : fallback
    }
    function isDayAt(d) {
        const m = d.getHours() * 60 + d.getMinutes()
        return m >= dayStart && m < nightStart
    }
    // Minutes between two times of day, the short way round midnight.
    function apart(a, b) { const d = Math.abs(a - b) % 1440; return Math.min(d, 1440 - d) }
    function phaseAt(d) {
        const m = d.getHours() * 60 + d.getMinutes()
        if (twilight > 0 && apart(m, dayStart) < twilight) return "dawn"
        if (twilight > 0 && apart(m, nightStart) < twilight) return "dusk"
        return isDayAt(d) ? "day" : "night"
    }
    function set(value) {
        if (value !== "auto" && value !== "day" && value !== "night") return
        setting = value
        Quickshell.execDetached(["reaper-mode", value])
    }
    function cycle() { set(setting === "auto" ? "day" : setting === "day" ? "night" : "auto") }

    FileView {
        path: mode.stateDir + "/mode"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const v = text().trim()
            mode.setting = (v === "day" || v === "night") ? v : "auto"
        }
        onLoadFailed: mode.setting = "auto"
    }
    // The clock only matters once a minute.
    Timer {
        interval: 60000
        repeat: true
        running: true
        onTriggered: {
            const now = new Date()
            mode.clockSaysDay = mode.isDayAt(now)
            mode.clockPhase = mode.phaseAt(now)
        }
    }
}
