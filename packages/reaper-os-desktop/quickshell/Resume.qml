// Pick up where you left off. While you work, the shell keeps a short list
// of the apps you have open and the workspace each is on, in
// ~/.local/state/reaper-os/windows ("WORKSPACE APP-ID" a line). It's kept
// once a minute and again when you log out, restart or power off from the
// power menu. When a session starts with no windows open, a notification
// offers to open them again, each on its own workspace. Nothing opens unless
// you press it, and the file holds only app names, never what was in them.
// Settings > Power turns the offer off (Look.resume).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: resume
    readonly property bool enabled: Look.resume
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/reaper-os"
    // The last session's apps, as read at start: [{ app, ws }].
    property var saved: []
    // What was last written, so an unchanged list isn't written again.
    property string written: ""
    // Keeping starts once the last list has been read and offered back.
    property bool ready: false
    readonly property int most: 12

    // One app per workspace once: two Firefox windows on workspace 2 come
    // back as one Firefox there, which opens its own windows as it likes.
    function parse(t) {
        const out = [], seen = {}
        for (const line of String(t).split("\n")) {
            const m = line.trim().match(/^([1-9][0-9]?)\s+([A-Za-z0-9_.+-]{1,120})$/)
            if (!m || seen[m[1] + " " + m[2]]) continue
            seen[m[1] + " " + m[2]] = true
            out.push({ ws: +m[1], app: m[2] })
            if (out.length >= most) break
        }
        return out
    }
    function format(list) { return list.map(o => o.ws + " " + o.app).join("\n") + (list.length ? "\n" : "") }

    // The apps open now, by their desktop entry (what the launcher starts).
    function current() {
        const out = [], seen = {}
        for (const t of Hyprland.toplevels.values) {
            const o = t.lastIpcObject || {}
            const ws = t.workspace ? t.workspace.id : (o.workspace ? o.workspace.id : 0)
            if (!(ws > 0 && ws < 100)) continue          // special workspaces stay out
            const cls = (t.wayland && t.wayland.appId) || o["class"] || ""
            if (!cls) continue
            const e = DesktopEntries.heuristicLookup(cls)
            if (!e || e.noDisplay || !e.id || !/^[A-Za-z0-9_.+-]{1,120}$/.test(e.id)) continue
            if (seen[ws + " " + e.id]) continue
            seen[ws + " " + e.id] = true
            out.push({ ws: ws, app: e.id })
            if (out.length >= most) break
        }
        return out.sort((a, b) => a.ws - b.ws)
    }
    // An empty desktop is never written over the list: closing everything
    // before you log out still leaves the last apps to offer.
    function keep() {
        if (!ready || !enabled) return
        const now = format(current())
        if (!now || now === written) return
        written = now
        file.setText(now)
    }

    function entry(id) { return DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id) }
    function names(list) {
        const n = []
        for (const o of list) { const e = entry(o.app); if (e && n.indexOf(e.name) < 0) n.push(e.name) }
        return n
    }
    // As the launcher starts an app, but onto its workspace without going there.
    function start(e, ws) {
        const raw = e.execString ? e.execString.replace(/%[fFuUdDnNickvm]/g, "").trim() : ""
        if (!raw) { e.execute(); return }
        const q = s => "'" + String(s).replace(/'/g, "'\\''") + "'"
        const cmd = (e.workingDirectory ? "cd " + q(e.workingDirectory) + " && " : "")
            + (e.runInTerminal ? "reaper-terminal " : "") + raw
        const lua = s => '"' + String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n") + '"'
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.exec_cmd(" + lua(cmd) + ", { workspace = \"" + Number(ws) + " silent\" })"])
    }
    function openAll() {
        let first = 0
        for (const o of saved) {
            const e = entry(o.app)
            if (!e) continue
            start(e, o.ws)
            if (!first) first = o.ws
        }
        if (first) Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({ workspace = " + Number(first) + " })"])
    }
    function body(n) {
        const shown = n.slice(0, 3).join(", ")
        return n.length > 3 ? shown + " and " + (n.length - 3) + " more" : n.length > 1 ? n.slice(0, -1).join(", ") + " and " + n[n.length - 1] : shown
    }

    FileView {
        id: file
        path: resume.stateDir + "/windows"
        printErrors: false
        blockWrites: true
        onLoaded: { resume.saved = resume.parse(text()); resume.written = resume.format(resume.saved) }
        onLoadFailed: resume.saved = []
    }
    // A moment after the session starts: still nothing open, so offer them.
    Timer {
        interval: 10000; running: true
        onTriggered: {
            Hyprland.refreshToplevels()
            const n = resume.names(resume.saved)
            if (resume.enabled && n.length && !resume.current().length && !offer.running) {
                offer.command = ["notify-send", "-a", "Reaper OS", "-t", "60000", "-A", "open=Open them",
                                 "Pick up where you left off?", resume.body(n) + ", on the workspaces they were on."]
                offer.running = true
            }
            resume.ready = true
        }
    }
    Process {
        id: offer
        stdout: StdioCollector { id: answer }
        onExited: if (answer.text.trim() === "open") resume.openAll()
    }
    Timer {
        interval: 60000; repeat: true
        running: resume.ready && resume.enabled
        onTriggered: { Hyprland.refreshToplevels(); resume.keep() }
    }
}
