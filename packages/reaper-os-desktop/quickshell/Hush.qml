// Apps whose notifications you've hushed: theirs don't pop up, chime or stir
// the reaper, and still go to the dashboard's list so nothing is lost. "hush"
// on a card (it shows while you hover) hushes its app; "Let ... notify you
// again" in the launcher undoes it. Critical ones always come through, and
// Reaper OS's own can't be hushed. Kept one name a line in
// ~/.config/reaper-os/hushed.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: hush
    property var apps: []
    readonly property string file: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/reaper-os/hushed"

    function name(app) { return String(app || "").replace(/[\r\n]+/g, " ").trim() }
    function can(app) { const a = name(app); return a.length > 0 && a !== "Reaper OS" }
    function has(app) { return apps.indexOf(name(app)) >= 0 }
    // Whether a notification stays off the screen: hushed, and not critical.
    function holds(app, urgency) { return urgency < 2 && can(app) && has(app) }
    function parse(text) {
        const out = []
        for (const line of String(text).split("\n")) {
            const a = name(line)
            if (can(a) && out.indexOf(a) < 0) out.push(a)
        }
        return out
    }
    function set(app, on) {
        const a = name(app)
        if (!can(a) || has(a) === on) return
        apps = on ? apps.concat([a]).sort((x, y) => x.localeCompare(y)) : apps.filter(x => x !== a)
        Quickshell.execDetached(["sh", "-c", 'f=$1; shift; mkdir -p "${f%/*}" && { [ $# -eq 0 ] || printf "%s\\n" "$@"; } > "$f.new" && mv "$f.new" "$f"',
                                 "sh", file].concat(apps))
    }

    FileView {
        path: hush.file
        printErrors: false
        onLoaded: hush.apps = hush.parse(text())
    }
}
