// USB drives and memory cards, safely removed from the launcher. Thunar opens
// a drive when it's plugged in (thunar-volman mounts it under /run/media);
// here the launcher offers "Safely remove NAME" for each one that's mounted.
// It unmounts every part of that drive, then powers it off, and a notice says
// when it can be pulled out, or what is still using it.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: drives
    // [{ drive: "/dev/sdb", name: "KINGSTON", parts: ["/dev/sdb1"] }]
    property var list: []
    readonly property string user: Quickshell.env("USER") || ""

    // From lsblk -J -l: mounted under /run/media/USER, grouped by the disk
    // they're on (a partition, or a locked volume inside one, walks up to it).
    function parse(t, user) {
        let rows = []
        try { rows = JSON.parse(String(t)).blockdevices || [] } catch (e) { return [] }
        const byName = {}
        for (const r of rows) if (r && r.path) byName[String(r.path).replace(/^\/dev\//, "")] = r
        const yes = v => v === true || v === "1" || v === 1
        function disk(r) {
            for (let i = 0; r && i < 8; i++) {
                if (r.type === "disk" || !r.pkname || !byName[r.pkname]) return r
                r = byName[r.pkname]
            }
            return r
        }
        const root = "/run/media/" + user + "/"
        const out = [], at = {}
        for (const r of rows) {
            const mp = r && typeof r.mountpoint === "string" ? r.mountpoint : ""
            if (!user || mp.indexOf(root) !== 0) continue
            const d = disk(r)
            if (!d || !(yes(d.hotplug) || yes(d.rm) || yes(r.hotplug) || yes(r.rm))) continue
            const name = (r.label && String(r.label).trim()) || mp.slice(root.length) || String(d.path)
            if (!(d.path in at)) { at[d.path] = out.length; out.push({ drive: String(d.path), name: name, parts: [] }) }
            const o = out[at[d.path]]
            if (o.parts.indexOf(String(r.path)) < 0) o.parts.push(String(r.path))
            if (o.parts.length > 1 && o.name.indexOf(name) < 0) o.name += " and " + name
        }
        return out
    }
    function safe(s) { return /^\/dev\/[A-Za-z0-9_.:-]{1,64}(\/[A-Za-z0-9_.:-]{1,64})?$/.test(s) && !/\/\.\.?(\/|$)/.test(s) }

    function look() { if (!lister.running) lister.running = true }
    function eject(drive) {
        const d = list.find(o => o.drive === drive)
        if (!d || remover.running || !safe(d.drive) || !d.parts.every(safe)) return
        remover.name = d.name
        remover.command = ["sh", "-c",
            'drive="$1"; shift; for p in "$@"; do udisksctl unmount -b "$p" --no-user-interaction >/dev/null 2>&1 || { echo busy; exit 1; }; done; '
            + 'udisksctl power-off -b "$drive" --no-user-interaction >/dev/null 2>&1 || echo nopower', "sh", d.drive].concat(d.parts)
        remover.running = true
    }

    Process {
        id: lister
        command: ["lsblk", "-J", "-l", "-o", "PATH,PKNAME,MOUNTPOINT,LABEL,HOTPLUG,RM,TYPE"]
        stdout: StdioCollector { onStreamFinished: drives.list = drives.parse(text, drives.user) }
    }
    Process {
        id: remover
        property string name: ""
        stdout: StdioCollector { id: said }
        onExited: {
            const busy = said.text.trim() === "busy"
            Quickshell.execDetached(busy
                ? ["notify-send", "-a", "Reaper OS", "-i", "drive-removable-media", remover.name + " is still in use",
                   "Close what's open on it (a file manager window, a terminal there, a file being copied) and try again."]
                : ["notify-send", "-a", "Reaper OS", "-i", "drive-removable-media", "You can unplug " + remover.name, "Everything on it is saved."])
            drives.look()
        }
    }
    Component.onCompleted: look()
}
