// A word before memory runs out. When a Linux desktop runs out of memory it
// doesn't stop an app: it slows to a crawl for minutes first, and nothing says
// why. This reads /proc/meminfo and memory pressure every 5 seconds (two small
// files, no process), and when memory is nearly gone it says which app holds
// the most, with a button that asks that app to close its windows, the way
// Super+Q does, so it can still ask about unsaved work. Nothing is closed
// without that press. Said again only once memory has come back and 10
// minutes have passed.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: mem
    property bool low: false
    property real warnedAt: 0
    property var heavy: null

    // kB values from /proc/meminfo.
    function parse(t) {
        const kv = {}
        for (const l of String(t).split("\n")) { const m = /^(\w+):\s+(\d+)/.exec(l); if (m) kv[m[1]] = Number(m[2]) }
        return kv
    }
    // "full avg10" from /proc/pressure/memory: the share of the last 10 s that
    // every task waited on memory. -1 when the kernel doesn't say.
    function pressure(t) {
        const m = /^full\s.*\bavg10=([0-9.]+)/m.exec(String(t))
        return m ? Number(m[1]) : -1
    }
    // What's left: free memory, and half of the free swap (it's compressed in
    // memory, so a page swapped out still costs some).
    function left(kv) {
        return (kv.MemAvailable !== undefined ? kv.MemAvailable : (kv.MemFree || 0)) + (kv.SwapTotal > 0 ? (kv.SwapFree || 0) / 2 : 0)
    }
    // Low under 7% left, or while everything waits on memory a fifth of the
    // time. Once low, it stays low until 15% is back and the waiting is over,
    // so it can't flicker at the edge.
    function judge(kv, full, was) {
        if (!(kv.MemTotal > 0)) return false
        const share = left(kv) / kv.MemTotal
        if (was) return !(share > 0.15 && full < 5)
        return share < 0.07 || full > 20
    }

    // `hyprctl -j clients`, a line "@@", then `ps -o pid=,ppid=,rss=,comm=`.
    // Each process counts toward the nearest one above it that has a window,
    // so a browser's tabs add up to the browser. The app with the most: name
    // from its window class, memory in kB, and its windows' addresses.
    function heaviest(t) {
        const at = String(t).indexOf("\n@@\n")
        if (at < 0) return null
        let wins = []
        try { wins = JSON.parse(String(t).slice(0, at)) } catch (e) { return null }
        if (!Array.isArray(wins)) return null
        const owner = {}
        for (const w of wins) {
            if (!w || !(w.pid > 1) || !/^0x[0-9a-f]{1,16}$/.test(String(w.address))) continue
            const o = owner[w.pid] || (owner[w.pid] = { cls: "", title: "", windows: [] })
            if (!o.cls) o.cls = String(w["class"] || w.initialClass || "")
            if (!o.title) o.title = String(w.title || "")
            o.windows.push(w.address)
        }
        const proc = {}
        for (const l of String(t).slice(at + 4).split("\n")) {
            const m = /^\s*(\d+)\s+(\d+)\s+(\d+)\s+(.+?)\s*$/.exec(l)
            if (m) proc[+m[1]] = { ppid: +m[2], rss: +m[3], comm: m[4] }
        }
        const sum = {}
        for (const k in proc) {
            let p = +k
            for (let hops = 0; p > 1 && proc[p] && !owner[p] && hops < 64; hops++) p = proc[p].ppid
            if (owner[p]) sum[p] = (sum[p] || 0) + proc[k].rss
        }
        let best = 0
        for (const p in sum) if (!best || sum[p] > sum[best]) best = p
        if (!best) return null
        const o = owner[best]
        return { pid: +best, cls: o.cls, name: o.cls || o.title || (proc[best] ? proc[best].comm : "An app"), kb: sum[best], windows: o.windows }
    }
    function size(kb) {
        const g = kb / 1048576
        return g >= 10 ? Math.round(g) + " GB" : g >= 1 ? g.toFixed(1).replace(/\.0$/, "") + " GB" : Math.max(1, Math.round(kb / 1024)) + " MB"
    }
    // The app's own name, from its desktop entry when there is one.
    function nice(h) {
        const e = h && h.cls ? DesktopEntries.heuristicLookup(h.cls) : null
        return e && e.name ? e.name : (h ? h.name : "")
    }

    function check() {
        if (!meminfo.loaded) return
        const kv = parse(meminfo.text())
        const full = pressure(psi.loaded ? psi.text() : "")
        const now = Date.now()
        const was = low
        low = judge(kv, full, was)
        if (low && !was && now - warnedAt > 10 * 60 * 1000 && !look.running && !ask.running) look.running = true
    }

    FileView { id: meminfo; path: "/proc/meminfo"; printErrors: false; blockLoading: false; onLoaded: mem.check() }
    FileView { id: psi; path: "/proc/pressure/memory"; printErrors: false; blockLoading: false }
    Timer {
        interval: 5000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: { psi.reload(); meminfo.reload() }
    }

    Process {
        id: look
        command: ["sh", "-c", 'hyprctl -j clients 2>/dev/null || echo "[]"; echo "@@"; ps -u "$(id -u)" -o pid=,ppid=,rss=,comm= 2>/dev/null']
        stdout: StdioCollector {
            onStreamFinished: {
                const h = mem.heaviest(text)
                mem.heavy = h
                mem.warnedAt = Date.now()
                const name = mem.nice(h)
                const cmd = ["notify-send", "-a", "Reaper OS", "-u", "critical", "-i", "dialog-warning"]
                if (h && h.windows.length > 0) cmd.push("-A", "close=Close " + name)
                cmd.push("-A", "busy=What's busy")
                cmd.push("Memory is nearly full", h
                    ? name + " is using " + mem.size(h.kb) + ". Things slow down from here, so it's a good moment to save your work."
                    : "Things slow down from here, so it's a good moment to save your work and close what you don't need.")
                ask.command = cmd
                ask.running = true
            }
        }
    }
    // Only the button closes anything: each of the app's windows is asked to
    // close, as Super+Q would.
    Process {
        id: ask
        stdout: StdioCollector { id: answer }
        onExited: {
            if (answer.text.trim() === "busy") {
                Quickshell.execDetached(["qs", "-p", "/usr/share/reaper-os/quickshell", "ipc", "call", "busy", "toggle"])
                return
            }
            if (answer.text.trim() !== "close" || !mem.heavy) return
            for (const a of mem.heavy.windows)
                if (/^0x[0-9a-f]{1,16}$/.test(a)) Hyprland.dispatch("hl.dsp.window.close({ window = 'address:" + a + "' })")
        }
    }
}
