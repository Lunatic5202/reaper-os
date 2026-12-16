pragma Singleton
// Quickshell reads the pragma only above the first "{" in a file, comments
// included, so it stays on the first line.
// Reaper OS sound: short pixel sounds for panels, notifications, the lock and
// its unlock cut-ins,
// and a quiet graveyard ambience (wind and candle crackle by night, a soft
// breeze and the odd bird by day). Both are off until you turn them on: in the
// welcome, the Sounds and Ambience tiles in quick settings, or "> sound" and
// "> ambience" in the launcher. The choice lives in
// ~/.config/reaper-os/sound.json, as "ui", "ambience" and "volume" (0.35).
//
// Light on purpose: nothing is decoded or held in the shell. Each sound is a
// short pw-play of a small WAV, and the ambience is one pw-play that stops
// while the screen is locked, you're away, or quiet hours are on.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: snd
    property string dir: "/usr/share/reaper-os/sound"
    readonly property string file: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/reaper-os/sound.json"
    property bool ui: false
    property bool ambience: false
    property real volume: 0.35

    function parse(t) {
        try {
            const o = JSON.parse(t)
            ui = !!o.ui
            ambience = !!o.ambience
            if (o.volume !== undefined) volume = Math.max(0, Math.min(1, Number(o.volume) || 0))
        } catch (_) {}
    }
    function set(u, a) {
        ui = u; ambience = a
        const json = JSON.stringify({ ui: u, ambience: a, volume: Math.round(volume * 100) / 100 })
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1"', "sh", file, json])
    }
    // force: a critical notification still sounds during quiet hours.
    function play(name, force) {
        if (!ui || (Quiet.active && !force)) return
        Quickshell.execDetached(["pw-play", "--volume", String(volume), dir + "/" + name + ".wav"])
    }

    // An unlock cut-in's sound: one WAV timed to the scene's frames, stopped
    // when the scene is skipped.
    function scene(name) {
        cut.running = false
        if (!ui || Quiet.active) return
        cut.name = name
        cut.running = true
    }
    function stopScene() { cut.running = false }
    Process {
        id: cut
        property string name: ""
        command: ["pw-play", "--volume", String(snd.volume), snd.dir + "/cutin-" + name + ".wav"]
    }

    FileView {
        path: snd.file
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: snd.parse(text())
    }

    // -- ambience --
    readonly property bool wanted: ambience && !Reaper.locked && !Reaper.away && !Quiet.active
    readonly property string loop: dir + "/" + (Mode.day ? "ambience-day" : "ambience-night") + ".wav"
    onWantedChanged: player.running = wanted
    onLoopChanged: if (player.running) { player.running = false; again.restart() }
    Process {
        id: player
        command: ["pw-play", "--volume", String(snd.volume * 0.6), snd.loop]
        // The loop file ends where it begins, so starting it again is seamless enough.
        onExited: if (snd.wanted) again.restart()
    }
    Timer { id: again; interval: 30; onTriggered: player.running = snd.wanted }
}
