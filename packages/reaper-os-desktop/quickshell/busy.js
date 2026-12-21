// What's busy (Ctrl+Shift+Esc): the plain logic, kept apart so it can be
// tested without a desktop. Busy.qml reads one snapshot every two seconds
// while the panel is open:
//
//     hyprctl -j clients
//     @@
//     /proc/PID/stat of each of your own processes, a line each
//     @@
//     the first line of /proc/stat, then MemTotal and MemAvailable
//
// and two snapshots in a row make the list: every process counted toward the
// app it belongs to (the nearest one above it with a window, so a browser's
// tabs add up to the browser), and each app's share of the whole computer's
// time and the memory it holds.
.pragma library

// Never offered to end: the desktop itself, and what sound and the session
// stand on. Ending one would take the screen or the sound with it.
const keep = ["Hyprland", "start-hyprland", "reaper-session", "reaper-desktop", "qs", "quickshell",
              "systemd", "(sd-pam)", "dbus-daemon", "dbus-broker", "dbus-broker-lau", "pipewire",
              "pipewire-pulse", "wireplumber", "gnome-keyring-d", "xdg-desktop-por", "xdg-document-p",
              "xdg-permission-", "Xwayland", "hypridle", "reaper-idle", "reaper-overlay"]
// Above an app, not part of it: where apps are started from.
const starters = ["Hyprland", "start-hyprland", "reaper-session", "systemd", "(sd-pam)"]
// Names for the desktop's own parts.
const named = { "reaper-desktop": "Reaper OS desktop", "Hyprland": "Hyprland", "Xwayland": "Apps for X (Xwayland)",
                "pipewire": "Sound (PipeWire)", "pipewire-pulse": "Sound for older apps", "wireplumber": "Sound devices" }

function parse(text) {
    // Each @@ on a line of its own, even after a file that ended without one.
    const parts = ("\n" + String(text || "") + "\n").split(/\n@@\n/)
    const snap = { wins: {}, procs: {}, cpu: 0, idle: 0, memTotal: 0, memAvail: 0 }
    if (parts.length < 3) return snap
    let clients = []
    try { clients = JSON.parse(parts[0]) } catch (e) { clients = [] }
    if (Array.isArray(clients))
        for (const c of clients) {
            if (!c || !(c.pid > 1)) continue
            const w = snap.wins[c.pid] || (snap.wins[c.pid] = { cls: "", title: "", addrs: [] })
            if (!w.cls) w.cls = String(c["class"] || c.initialClass || "")
            if (!w.title) w.title = String(c.title || "")
            if (/^0x[0-9a-f]{1,16}$/.test(String(c.address))) w.addrs.push(String(c.address))
        }
    for (const l of parts[1].split("\n")) {
        // pid (comm) state ppid ... with utime and stime the 14th and 15th
        // fields and rss (pages) the 24th; comm may hold spaces and brackets.
        const open = l.indexOf(" ("), close = l.lastIndexOf(") ")
        if (open < 0 || close < open) continue
        const pid = Number(l.slice(0, open))
        const f = l.slice(close + 2).split(" ")
        if (!(pid > 0) || f.length < 22) continue
        snap.procs[pid] = { ppid: Number(f[1]), comm: l.slice(open + 2, close),
                            ticks: Number(f[11]) + Number(f[12]), rss: Number(f[21]) }
    }
    for (const l of parts.slice(2).join("\n").split("\n")) {
        const c = /^cpu\s+(.*)$/.exec(l)
        if (c) {
            // user nice system idle iowait irq softirq steal, in ticks
            const n = c[1].trim().split(/\s+/).slice(0, 8).map(Number)
            snap.cpu = n.reduce((a, b) => a + (b || 0), 0)
            snap.idle = (n[3] || 0) + (n[4] || 0)
        }
        const m = /^(MemTotal|MemAvailable):\s+(\d+)/.exec(l)
        if (m) { if (m[1] === "MemTotal") snap.memTotal = Number(m[2]); else snap.memAvail = Number(m[2]) }
    }
    return snap
}

// The app a process belongs to: itself if it has a window, else the nearest
// one above it that does, else the highest one above it that's still yours
// and not where apps are started from.
function rootOf(snap, pid) {
    let p = pid
    for (let hops = 0; hops < 64; hops++) {
        if (snap.wins[p]) return p
        const me = snap.procs[p]
        const up = me ? snap.procs[me.ppid] : null
        if (!up || starters.indexOf(up.comm) >= 0) break
        p = me.ppid
    }
    // Nothing above has a window: the highest one that was found.
    return p
}

function pretty(cls) {
    // "org.gnome.Nautilus" reads as Nautilus, "firefox" as Firefox.
    const last = String(cls).split(".").filter(s => s.length).pop() || String(cls)
    return last.charAt(0).toUpperCase() + last.slice(1)
}

// The list: { pid, name, title, cpu (% of the whole computer, -1 before a
// second snapshot), mem (kB), endable, pids, windows }, busiest first by
// sortBy "cpu" or "mem". pageKB is the size of a memory page.
function rows(prev, cur, sortBy, pageKB) {
    const page = pageKB > 0 ? pageKB : 4
    const span = prev && cur.cpu > prev.cpu ? cur.cpu - prev.cpu : 0
    const groups = {}
    for (const k in cur.procs) {
        const pid = Number(k), me = cur.procs[k]
        if (starters.indexOf(me.comm) >= 0 && me.comm !== "Hyprland") continue
        const r = rootOf(cur, pid)
        const g = groups[r] || (groups[r] = { pid: r, ticks: 0, rss: 0, pids: [] })
        g.rss += me.rss
        g.pids.push(pid)
        // Started since the last look (or a new process on an old number):
        // all its time is since then.
        const was = prev && prev.procs[k]
        g.ticks += was && was.comm === me.comm && me.ticks >= was.ticks ? me.ticks - was.ticks : me.ticks
    }
    const out = []
    for (const k in groups) {
        const g = groups[k], top = cur.procs[g.pid] || { comm: "?" }, w = cur.wins[g.pid]
        const name = w && w.cls ? pretty(w.cls) : (named[top.comm] || top.comm)
        out.push({
            pid: g.pid, name: name, cls: w ? w.cls : "", title: w ? w.title : "",
            cpu: span > 0 ? Math.min(100, 100 * g.ticks / span) : -1,
            mem: g.rss * page,
            endable: keep.indexOf(top.comm) < 0,
            pids: g.pids.sort((a, b) => a - b),
            windows: w ? w.addrs.slice() : []
        })
    }
    const by = sortBy === "mem" ? (a, b) => b.mem - a.mem || b.cpu - a.cpu
                                : (a, b) => b.cpu - a.cpu || b.mem - a.mem
    out.sort((a, b) => by(a, b) || a.name.localeCompare(b.name))
    return out
}

// The whole computer: the share of its time in use (-1 before a second
// snapshot), and memory in use and in all, in kB.
function whole(prev, cur) {
    const span = prev && cur.cpu > prev.cpu ? cur.cpu - prev.cpu : 0
    return { cpu: span > 0 ? Math.max(0, Math.min(100, 100 * (1 - (cur.idle - prev.idle) / span))) : -1,
             mem: Math.max(0, cur.memTotal - cur.memAvail), memTotal: cur.memTotal }
}

function size(kB) {
    if (!(kB >= 0)) return ""
    if (kB < 1024) return Math.round(kB) + " KB"
    if (kB < 1024 * 1024) return Math.round(kB / 1024) + " MB"
    return (kB / 1024 / 1024).toFixed(1) + " GB"
}

function percent(p) {
    if (!(p >= 0)) return ".."
    if (p > 0 && p < 1) return "<1%"
    return Math.round(p) + "%"
}
