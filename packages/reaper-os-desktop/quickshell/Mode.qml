// Day or night, shared by the whole desktop. The setting (auto, day or night)
// lives in ~/.local/state/reaper-os/mode, which the reaper-mode command, the
// launcher and the bar all write. In auto, day runs from REAPER_DAY_START to
// REAPER_NIGHT_START (06:00 and 18:00 unless you set them).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: mode
    property string setting: "auto"            // auto | day | night
    readonly property bool day: setting === "day" || (setting === "auto" && clockSaysDay)
    readonly property string name: day ? "day" : "night"

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/reaper-os"
    readonly property int dayStart: minutesOf(Quickshell.env("REAPER_DAY_START") || "06:00", 360)
    readonly property int nightStart: minutesOf(Quickshell.env("REAPER_NIGHT_START") || "18:00", 1080)
    property bool clockSaysDay: isDayAt(new Date())

    function minutesOf(hhmm, fallback) {
        const m = /^(\d{1,2}):?(\d{2})$/.exec(String(hhmm).trim())
        return m ? Number(m[1]) * 60 + Number(m[2]) : fallback
    }
    function isDayAt(d) {
        const m = d.getHours() * 60 + d.getMinutes()
        return m >= dayStart && m < nightStart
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
        onTriggered: mode.clockSaysDay = mode.isDayAt(new Date())
    }
}
