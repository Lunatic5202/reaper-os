// The Trash, from the launcher. When something is in it, the launcher offers
// "Empty the trash" with how many things and how much room they take. Nothing
// is deleted on that press: a notification asks first, says they can't come
// back, and only its "Empty it" button empties it. Files moved to the Trash
// from the file manager land in ~/.local/share/Trash; gio empties that and the
// Trash on other drives the same way the file manager does.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: trash
    property int count: 0
    property real bytes: 0
    readonly property string dir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/Trash"

    // "N BYTES" from the count below; anything else reads as empty.
    function parse(t) {
        const m = String(t).trim().match(/^(\d+)\s+(\d+)$/)
        return m ? { count: +m[1], bytes: +m[2] } : { count: 0, bytes: 0 }
    }
    function size(b) {
        if (!(b > 0)) return "0 KB"
        const u = ["KB", "MB", "GB", "TB"]
        let v = b / 1024, i = 0
        while (v >= 1024 && i < u.length - 1) { v /= 1024; i++ }
        return (v < 10 && i > 0 ? v.toFixed(1).replace(/\.0$/, "") : Math.max(1, Math.round(v))) + " " + u[i]
    }
    function things(n) { return n === 1 ? "1 thing" : n + " things" }
    function hint(n, b) { return things(n) + ", " + size(b) + "; they can't come back" }

    // Looked at when the launcher opens, so the hint is never stale.
    function look() { if (!counter.running) counter.running = true }
    function empty() {
        if (count < 1 || ask.running) return
        ask.command = ["notify-send", "-a", "Reaper OS", "-i", "user-trash-full", "-t", "30000", "-A", "empty=Empty it",
                       "Empty the trash?", things(count) + ", " + size(bytes) + ". They can't come back."]
        ask.running = true
    }

    Process {
        id: counter
        command: ["sh", "-c", 'd="$1/files"; [ -d "$d" ] || { echo "0 0"; exit; }; n=$(find "$d" -mindepth 1 -maxdepth 1 2>/dev/null | wc -l); s=$(find "$d" -type f -printf "%s\\n" 2>/dev/null | awk "{ t += \\$1 } END { printf \\"%d\\", t }"); echo "$n ${s:-0}"', "sh", trash.dir]
        stdout: StdioCollector { onStreamFinished: { const r = trash.parse(text); trash.count = r.count; trash.bytes = r.bytes } }
    }
    Process {
        id: ask
        stdout: StdioCollector { id: answer }
        onExited: if (answer.text.trim() === "empty") { emptier.freed = trash.size(trash.bytes); emptier.running = true }
    }
    // gio when it's there (every Trash, as the file manager does), else the
    // one in your home.
    Process {
        id: emptier
        property string freed: ""
        command: ["sh", "-c", 'if command -v gio >/dev/null; then gio trash --empty; else rm -rf -- "$1/files" "$1/info" "$1/expunged" "$1/directorysizes"; mkdir -p "$1/files" "$1/info"; fi', "sh", trash.dir]
        onExited: {
            Quickshell.execDetached(["notify-send", "-a", "Reaper OS", "-i", "user-trash", "Trash emptied", emptier.freed + " is free again."])
            trash.look()
        }
    }
    Component.onCompleted: look()
}
